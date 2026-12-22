import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import {
  checkMessageRateLimit,
  isBlockedBetween,
  notifyRecipientPush,
  requireConversationParticipant,
  requireMarketplaceUser,
  sanitizeMessageText,
} from "@/lib/chat/chat-helpers";

/** Paginated message history + real-time incremental polling (`?after=ISO`). */
export async function GET(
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
  if (!conv) {
    return NextResponse.json({ error: "Forbidden." }, { status: 403 });
  }

  const sp = req.nextUrl.searchParams;
  const after = sp.get("after");
  const before = sp.get("before");
  const limit = Math.min(60, Math.max(1, Number(sp.get("limit") || 30)));
  const otherId = conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;

  // Mark incoming sent messages as delivered upon fetch
  await dbQuery(
    `UPDATE messages
     SET delivery_status = 'delivered'
     WHERE conversation_id = $1 AND sender_id <> $2 AND delivery_status = 'sent'`,
    [id, user.id]
  );

  const conds = [`m.conversation_id = $1`];
  const vals: unknown[] = [id];
  if (after) {
    vals.push(after);
    conds.push(`m.created_at > $${vals.length}::timestamptz`);
  }
  if (before) {
    vals.push(before);
    conds.push(`m.created_at < $${vals.length}::timestamptz`);
  }

  const msgRes = await dbQuery(
    `SELECT
       m.id,
       m.conversation_id AS "conversationId",
       m.sender_id AS "senderId",
       m.message_type AS "messageType",
       CASE WHEN m.deleted_at IS NOT NULL THEN 'This message was deleted' ELSE m.message_text END AS "messageText",
       CASE WHEN m.deleted_at IS NOT NULL THEN '[]'::jsonb ELSE m.attachment_metadata END AS attachments,
       m.reply_to_message_id AS "replyToMessageId",
       CASE WHEN rm.id IS NOT NULL THEN json_build_object(
         'id', rm.id,
         'senderId', rm.sender_id,
         'messageText', CASE WHEN rm.deleted_at IS NOT NULL THEN 'Message deleted' ELSE rm.message_text END
       ) ELSE NULL END AS "replyTo",
       m.client_message_id AS "clientMessageId",
       m.delivery_status AS "deliveryStatus",
       (m.deleted_at IS NOT NULL) AS "isDeleted",
       m.created_at AS "createdAt"
     FROM messages m
     LEFT JOIN messages rm ON rm.id = m.reply_to_message_id
     WHERE ${conds.join(" AND ")}
     ORDER BY m.created_at DESC
     LIMIT $${vals.length + 1}`,
    [...vals, limit]
  );

  const otherPartRes = await dbQuery<{
    typing_at: string | null;
    last_read_at: string | null;
  }>(
    `SELECT typing_at, last_read_at
     FROM conversation_participants
     WHERE conversation_id = $1 AND user_id = $2
     LIMIT 1`,
    [id, otherId]
  );

  const typingAt = otherPartRes.rows[0]?.typing_at;
  const otherTyping =
    Boolean(typingAt) && Date.now() - new Date(typingAt!).getTime() < 6000;

  return NextResponse.json({
    items: msgRes.rows.reverse(),
    otherTyping,
    otherLastReadAt: otherPartRes.rows[0]?.last_read_at ?? null,
    hasMore: msgRes.rows.length === limit,
  });
}

/** Sends a new chat message (text, image, multi-image, product share) derived strictly from auth user. */
export async function POST(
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
  if (!conv) {
    return NextResponse.json({ error: "Forbidden." }, { status: 403 });
  }

  const rate = checkMessageRateLimit(user.id);
  if (!rate.allowed) {
    return NextResponse.json(
      { error: `Sending too quickly. Please wait ${rate.retryAfterSeconds}s.` },
      { status: 429 }
    );
  }

  const recipientId = conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;
  const blockCheck = await isBlockedBetween(user.id, recipientId);
  if (blockCheck.blocked) {
    return NextResponse.json(
      { error: "Cannot send message: conversation is blocked." },
      { status: 403 }
    );
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
  }

  const messageType = String(body.messageType || "text").toLowerCase();
  const allowedTypes = new Set(["text", "image", "multi_image", "product", "system"]);
  if (!allowedTypes.has(messageType)) {
    return NextResponse.json({ error: "Unsupported message type." }, { status: 400 });
  }

  const sanitizedText = sanitizeMessageText(String(body.messageText ?? ""));
  const attachments = Array.isArray(body.attachments) ? body.attachments : [];
  if (!sanitizedText && attachments.length === 0) {
    return NextResponse.json(
      { error: "Message text or attachment is required." },
      { status: 400 }
    );
  }

  const clientMessageId = body.clientMessageId
    ? String(body.clientMessageId).slice(0, 64)
    : null;
  const replyToMessageId = body.replyToMessageId
    ? String(body.replyToMessageId)
    : null;

  const created = await withDbTransaction(async (client) => {
    if (clientMessageId) {
      const dup = await client.query(
        `SELECT id, conversation_id AS "conversationId", sender_id AS "senderId",
                message_type AS "messageType", message_text AS "messageText",
                attachment_metadata AS attachments, reply_to_message_id AS "replyToMessageId",
                client_message_id AS "clientMessageId", delivery_status AS "deliveryStatus",
                FALSE AS "isDeleted", created_at AS "createdAt"
         FROM messages
         WHERE conversation_id = $1 AND sender_id = $2 AND client_message_id = $3
         LIMIT 1`,
        [id, user.id, clientMessageId]
      );
      if (dup.rows[0]) return dup.rows[0];
    }

    const msgId = `msg-${crypto.randomUUID().slice(0, 12)}`;
    const inserted = await client.query(
      `INSERT INTO messages (
         id, conversation_id, sender_id, message_type, message_text,
         attachment_metadata, reply_to_message_id, client_message_id, delivery_status
       ) VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7, $8, 'sent')
       RETURNING
         id, conversation_id AS "conversationId", sender_id AS "senderId",
         message_type AS "messageType", message_text AS "messageText",
         attachment_metadata AS attachments, reply_to_message_id AS "replyToMessageId",
         client_message_id AS "clientMessageId", delivery_status AS "deliveryStatus",
         FALSE AS "isDeleted", created_at AS "createdAt"`,
      [
        msgId,
        id,
        user.id,
        messageType,
        sanitizedText,
        JSON.stringify(attachments),
        replyToMessageId,
        clientMessageId,
      ]
    );

    for (const att of attachments) {
      if (att && typeof att === "object" && "fileUrl" in att) {
        const a = att as { fileUrl?: string; fileType?: string; fileSize?: number };
        if (a.fileUrl) {
          await client.query(
            `INSERT INTO message_attachments (id, message_id, file_url, file_type, file_size)
             VALUES ($1, $2, $3, $4, $5)`,
            [
              `att-${crypto.randomUUID().slice(0, 10)}`,
              msgId,
              String(a.fileUrl),
              String(a.fileType || "image/jpeg"),
              Number(a.fileSize || 0),
            ]
          );
        }
      }
    }

    await client.query(
      `UPDATE conversations
       SET last_message_id = $1, last_message_at = NOW(), updated_at = NOW()
       WHERE id = $2`,
      [msgId, id]
    );

    // Clear sender typing indicator & restore archived inbox when new message sent
    await client.query(
      `UPDATE conversation_participants SET typing_at = NULL, archived = FALSE
       WHERE conversation_id = $1 AND user_id = $2`,
      [id, user.id]
    );

    return inserted.rows[0];
  });

  // Fetch mute flag + product title for safe non-blocking FCM notification
  const meta = await dbQuery<{ muted: boolean; product_title: string | null }>(
    `SELECT COALESCE(cp.muted, FALSE) AS muted, p.title AS product_title
     FROM conversations c
     LEFT JOIN conversation_participants cp
       ON cp.conversation_id = c.id AND cp.user_id = $2
     LEFT JOIN products p ON p.id = c.product_id
     WHERE c.id = $1 LIMIT 1`,
    [id, recipientId]
  );

  void notifyRecipientPush({
    recipientId,
    senderName: user.full_name,
    productTitle: meta.rows[0]?.product_title,
    conversationId: id,
    messageId: String(created.id),
    previewText: sanitizedText || "Sent an attachment",
    isMuted: meta.rows[0]?.muted ?? false,
  });

  return NextResponse.json({ data: created }, { status: 201 });
}
