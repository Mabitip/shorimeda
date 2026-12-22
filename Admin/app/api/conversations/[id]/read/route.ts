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

    await client.query(
      `UPDATE messages
       SET delivery_status = 'read'
       WHERE conversation_id = $1 AND sender_id <> $2 AND delivery_status <> 'read'`,
      [id, user.id]
    );

    await client.query(
      `UPDATE conversation_participants
       SET last_read_message_id = COALESCE($1, last_read_message_id),
           last_read_at = NOW()
       WHERE conversation_id = $2 AND user_id = $3`,
      [latest.rows[0]?.id ?? null, id, user.id]
    );
  });

  const unreadRes = await dbQuery<{ total: number }>(
    `SELECT COUNT(*)::int AS total
     FROM messages m
     JOIN conversations c ON c.id = m.conversation_id
     LEFT JOIN conversation_participants cp ON cp.conversation_id = c.id AND cp.user_id = $1
     WHERE (c.buyer_id = $1 OR c.vendor_id = $1)
       AND COALESCE(cp.archived, FALSE) = FALSE
       AND m.sender_id <> $1
       AND m.deleted_at IS NULL
       AND (cp.last_read_at IS NULL OR m.created_at > cp.last_read_at)`,
    [user.id]
  );

  return NextResponse.json({
    data: { read: true, unreadTotal: unreadRes.rows[0]?.total ?? 0 },
  });
}
