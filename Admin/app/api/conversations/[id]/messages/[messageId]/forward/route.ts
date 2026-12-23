import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import {
  buildMessageSelectSql,
  isBlockedBetween,
  notifyRecipientPush,
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

/** Forwards a non-deleted message to another conversation the user belongs to. */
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
  const sourceConv = await requireConversationParticipant(id, user.id);
  if (!sourceConv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const targetConversationId = String(body?.targetConversationId ?? "").trim();
  if (!targetConversationId) {
    return NextResponse.json(
      { error: "targetConversationId is required." },
      { status: 400 }
    );
  }

  const targetConv = await requireConversationParticipant(
    targetConversationId,
    user.id
  );
  if (!targetConv) {
    return NextResponse.json(
      { error: "You do not have access to the destination conversation." },
      { status: 403 }
    );
  }

  const targetRecipientId =
    targetConv.buyer_id === user.id ? targetConv.vendor_id : targetConv.buyer_id;
  const blocked = await isBlockedBetween(user.id, targetRecipientId);
  if (blocked.blocked) {
    return NextResponse.json(
      { error: "Cannot forward: destination conversation is blocked." },
      { status: 403 }
    );
  }

  const srcRes = await dbQuery<{
    id: string;
    message_type: string;
    message_text: string;
    attachment_metadata: unknown;
  }>(
    `SELECT id, message_type, message_text, attachment_metadata
     FROM messages
     WHERE id = $1 AND conversation_id = $2 AND deleted_at IS NULL
       AND NOT (COALESCE(deleted_for_user_ids, '[]'::jsonb) ? $3)
     LIMIT 1`,
    [messageId, id, user.id]
  );
  const src = srcRes.rows[0];
  if (!src) {
    return NextResponse.json({ error: "Message not found." }, { status: 404 });
  }

  const newMsgId = `msg-${crypto.randomUUID().slice(0, 12)}`;
  const created = await withDbTransaction(async (client) => {
    await client.query(
      `INSERT INTO messages (
         id, conversation_id, sender_id, message_type, message_text,
         attachment_metadata, forwarded_from_id, delivery_status
       ) VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7, 'sent')`,
      [
        newMsgId,
        targetConversationId,
        user.id,
        src.message_type,
        src.message_text,
        JSON.stringify(src.attachment_metadata ?? []),
        src.id,
      ]
    );
    await client.query(
      `UPDATE conversations
       SET last_message_id = $1, last_message_at = NOW(), updated_at = NOW()
       WHERE id = $2`,
      [newMsgId, targetConversationId]
    );
    await client.query(
      `UPDATE conversation_participants
       SET archived = FALSE, deleted_at = NULL, marked_unread = FALSE
       WHERE conversation_id = $1`,
      [targetConversationId]
    );
    const selectSql = buildMessageSelectSql(2);
    const res = await client.query(`${selectSql} WHERE m.id = $1 LIMIT 1`, [
      newMsgId,
      user.id,
    ]);
    return res.rows[0];
  });

  void notifyRecipientPush({
    recipientId: targetRecipientId,
    senderName: user.full_name,
    conversationId: targetConversationId,
    messageId: newMsgId,
    previewText: src.message_text || "Forwarded a message",
    isMuted: false,
  });

  return NextResponse.json({ data: created }, { status: 201 });
}
