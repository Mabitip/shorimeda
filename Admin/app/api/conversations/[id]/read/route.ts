import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import {
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

export async function PATCH(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  await withDbTransaction(async (client) => {
    const latest = await client.query<{ id: string }>(
      `SELECT id FROM messages
       WHERE conversation_id = $1 AND sender_id <> $2
       ORDER BY created_at DESC LIMIT 1`,
      [id, user.id]
    );

    const privacy = await client.query<{ read_receipts_enabled: boolean }>(
      `SELECT COALESCE(read_receipts_enabled, TRUE) AS read_receipts_enabled
       FROM users WHERE id = $1 LIMIT 1`,
      [user.id]
    );
    if (privacy.rows[0]?.read_receipts_enabled !== false) {
      await client.query(
        `UPDATE messages
         SET delivery_status = 'read'
         WHERE conversation_id = $1 AND sender_id <> $2 AND delivery_status <> 'read'`,
        [id, user.id]
      );
    }

    await client.query(
      `UPDATE conversation_participants
       SET last_read_message_id = COALESCE($1, last_read_message_id),
           last_read_at = NOW(),
           marked_unread = FALSE
       WHERE conversation_id = $2 AND user_id = $3`,
      [latest.rows[0]?.id ?? null, id, user.id]
    );
  });

  return NextResponse.json({ data: { ok: true } });
}

export const POST = PATCH;
