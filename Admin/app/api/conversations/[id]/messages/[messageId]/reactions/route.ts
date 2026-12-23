import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  buildMessageSelectSql,
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

/** Toggles an emoji reaction on a message inside an authorized conversation. */
export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string; messageId: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id, messageId } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const reaction = String(body?.reaction ?? "").trim();
  if (!reaction || reaction.length > 12) {
    return NextResponse.json({ error: "Valid reaction emoji is required." }, { status: 400 });
  }

  const msgExists = await dbQuery<{ id: string }>(
    `SELECT id FROM messages WHERE id = $1 AND conversation_id = $2 AND deleted_at IS NULL LIMIT 1`,
    [messageId, id]
  );
  if (!msgExists.rows[0]) {
    return NextResponse.json({ error: "Message not found." }, { status: 404 });
  }

  const existing = await dbQuery<{ id: string }>(
    `SELECT id FROM message_reactions
     WHERE message_id = $1 AND user_id = $2 AND reaction = $3
     LIMIT 1`,
    [messageId, user.id, reaction]
  );

  if (existing.rows[0]) {
    await dbQuery(`DELETE FROM message_reactions WHERE id = $1`, [existing.rows[0].id]);
  } else {
    await dbQuery(
      `INSERT INTO message_reactions (id, message_id, user_id, reaction)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (message_id, user_id, reaction) DO NOTHING`,
      [`rxn-${crypto.randomUUID().slice(0, 10)}`, messageId, user.id, reaction]
    );
  }

  await dbQuery(`UPDATE messages SET updated_at = NOW() WHERE id = $1`, [messageId]);

  const selectSql = buildMessageSelectSql(2);
  const fresh = await dbQuery(
    `${selectSql} WHERE m.id = $1 LIMIT 1`,
    [messageId, user.id]
  );

  return NextResponse.json({ data: fresh.rows[0] });
}
