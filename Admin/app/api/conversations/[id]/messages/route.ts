import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import {
  buildMessageSelectSql,
  checkMessageRateLimit,
  isBlockedBetween,
  notifyRecipientPush,
  requireConversationParticipant,
  requireMarketplaceUser,
  sanitizeMessageText,
} from "@/lib/chat/chat-helpers";

/** Paginated message history, search (?q=), and incremental sync (?after=ISO). */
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
  const q = (sp.get("q") || "").trim();
  const limit = Math.min(60, Math.max(1, Number(sp.get("limit") || 30)));
  const otherId = conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;

  await dbQuery(
    `UPDATE messages
     SET delivery_status = 'delivered'
     WHERE conversation_id = $1 AND sender_id <> $2 AND delivery_status = 'sent'`,
    [id, user.id]
  );

  const conds = [
    `m.conversation_id = $1`,
    `NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $2)`,
  ];
  const vals: unknown[] = [id, user.id];

  if (after) {
    vals.push(after);
    conds.push(`GREATEST(m.created_at, m.updated_at) > $${vals.length}::timestamptz`);
  }
  if (before) {
    vals.push(before);
    conds.push(`m.created_at < $${vals.length}::timestamptz`);
  }
  if (q) {
    vals.push(`%${q}%`);
    conds.push(`m.deleted_at IS NULL AND m.message_text ILIKE $${vals.length}`);
  }

  const selectSql = buildMessageSelectSql(2);
  const msgRes = await dbQuery(
    `${selectSql}
     WHERE ${conds.join(" AND ")}
     ORDER BY m.created_at DESC
     LIMIT $${vals.length + 1}`,
    [...vals, limit]
  );

  const otherPartRes = await dbQuery<{
    typing_at: string | null;
    last_read_at: string | null;
    read_receipts_enabled: boolean;
  }>(
    `SELECT
       cp.typing_at,
       cp.last_read_at,
       COALESCE(u.read_receipts_enabled, TRUE) AS read_receipts_enabled
     FROM conversation_participants cp
     JOIN users u ON u.id = cp.user_id
     WHERE cp.conversation_id = $1 AND cp.user_id = $2
     LIMIT 1`,
    [id, otherId]
  );

  const row = otherPartRes.rows[0];
  const typingAt = row?.typing_at;
  const otherTyping =
    Boolean(typingAt) && Date.now() - new Date(typingAt!).getTime() < 6000;

  return NextResponse.json({
    items: msgRes.rows.reverse(),
    otherTyping,
    otherLastReadAt:
      row?.read_receipts_enabled !== false ? (row?.last_read_at ?? null) : null,
    hasMore: msgRes.rows.length === limit,
  });
}

/** Sends a new chat message (text, image, multi_image, video, voice, file, product, system). */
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
  const allowedTypes = new Set([
    "text",
    "image",
    "multi_image",
    "video",
    "voice",
    "file",
    "product",
    "system",
  ]);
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
      const selectSql = buildMessageSelectSql(4);
      const dup = await client.query(
        `${selectSql}
         WHERE m.conversation_id = $1 AND m.sender_id = $2 AND m.client_message_id = $3
         LIMIT 1`,
        [id, user.id, clientMessageId, user.id]
      );
      if (dup.rows[0]) return dup.rows[0];
    }

    const msgId = `msg-${crypto.randomUUID().slice(0, 12)}`;
    await client.query(
      `INSERT INTO messages (
         id, conversation_id, sender_id, message_type, message_text,
         attachment_metadata, reply_to_message_id, client_message_id, delivery_status
       ) VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7, $8, 'sent')`,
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
        const a = att as {
          fileUrl?: string;
          fileType?: string;
          fileSize?: number;
          thumbnailUrl?: string;
          durationSeconds?: number;
        };
        if (a.fileUrl) {
          await client.query(
            `INSERT INTO message_attachments (
               id, message_id, file_url, file_type, file_size, thumbnail_url, duration_seconds
             )
             VALUES ($1, $2, $3, $4, $5, $6, $7)`,
            [
              `att-${crypto.randomUUID().slice(0, 10)}`,
              msgId,
              String(a.fileUrl),
              String(a.fileType || "image/jpeg"),
              Number(a.fileSize || 0),
              a.thumbnailUrl ? String(a.thumbnailUrl) : null,
              typeof a.durationSeconds === "number" ? Math.round(a.durationSeconds) : null,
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

    await client.query(
      `UPDATE conversation_participants
       SET typing_at = CASE WHEN user_id = $2 THEN NULL ELSE typing_at END,
           archived = FALSE,
           deleted_at = NULL,
           marked_unread = FALSE
       WHERE conversation_id = $1`,
      [id, user.id]
    );

    const selectSql = buildMessageSelectSql(2);
    const full = await client.query(
      `${selectSql} WHERE m.id = $1 LIMIT 1`,
      [msgId, user.id]
    );
    return full.rows[0];
  });

  const meta = await dbQuery<{ muted: boolean; product_title: string | null }>(
    `SELECT COALESCE(cp.muted, FALSE) AS muted, p.title AS product_title
     FROM conversations c
     LEFT JOIN conversation_participants cp
       ON cp.conversation_id = c.id AND cp.user_id = $2
     LEFT JOIN products p ON p.id = c.product_id
     WHERE c.id = $1 LIMIT 1`,
    [id, recipientId]
  );

  const fallbackLabel =
    messageType === "voice"
      ? "Sent a voice message"
      : messageType === "video"
        ? "Sent a video"
        : messageType === "file"
          ? "Sent an attachment"
          : "Sent an image";

  void notifyRecipientPush({
    recipientId,
    senderId: user.id,
    senderName: user.full_name,
    senderAvatarUrl: user.avatar_url,
    productTitle: meta.rows[0]?.product_title,
    conversationId: id,
    messageId: String(created.id),
    previewText: sanitizedText || fallbackLabel,
    isMuted: meta.rows[0]?.muted ?? false,
  });

  return NextResponse.json({ data: created }, { status: 201 });
}
