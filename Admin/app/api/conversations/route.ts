import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import {
  fetchConversationSummaryForUser,
  isBlockedBetween,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

/** Create or reuse a product-scoped buyer-to-vendor conversation. */
export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  const productId = String(body?.productId ?? "").trim();
  if (!productId) {
    return NextResponse.json(
      { error: "productId is required to start a conversation." },
      { status: 400 }
    );
  }

  const prodRes = await dbQuery<{
    id: string;
    seller_id: string;
    title: string;
    status: string;
  }>(
    `SELECT id, seller_id, title, status FROM products WHERE id = $1 LIMIT 1`,
    [productId]
  );
  const product = prodRes.rows[0];
  if (!product) {
    return NextResponse.json({ error: "Product not found." }, { status: 404 });
  }
  if (product.seller_id === user.id) {
    return NextResponse.json(
      { error: "You cannot start a customer chat on your own product." },
      { status: 400 }
    );
  }

  const blockCheck = await isBlockedBetween(user.id, product.seller_id);
  if (blockCheck.blocked) {
    return NextResponse.json(
      { error: "Messaging is unavailable because one participant blocked the other." },
      { status: 403 }
    );
  }

  const vendorPrivacy = await dbQuery<{ allow_messages_from: string }>(
    `SELECT COALESCE(allow_messages_from, 'everyone') AS allow_messages_from
     FROM users WHERE id = $1 LIMIT 1`,
    [product.seller_id]
  );
  if (vendorPrivacy.rows[0]?.allow_messages_from === "nobody") {
    return NextResponse.json(
      { error: "This seller has temporarily disabled new inquiries." },
      { status: 403 }
    );
  }

  let createdNew = false;
  const convId = await withDbTransaction(async (client) => {
    const existing = await client.query<{ id: string }>(
      `SELECT id FROM conversations
       WHERE buyer_id = $1 AND vendor_id = $2 AND product_id = $3
       LIMIT 1`,
      [user.id, product.seller_id, product.id]
    );
    if (existing.rows[0]) {
      await client.query(
        `UPDATE conversation_participants SET deleted_at = NULL
         WHERE conversation_id = $1 AND user_id = $2`,
        [existing.rows[0].id, user.id]
      );
      return existing.rows[0].id;
    }

    createdNew = true;
    const newId = `conv-${crypto.randomUUID().slice(0, 12)}`;
    await client.query(
      `INSERT INTO conversations (id, buyer_id, vendor_id, product_id)
       VALUES ($1, $2, $3, $4)`,
      [newId, user.id, product.seller_id, product.id]
    );
    await client.query(
      `INSERT INTO conversation_participants (id, conversation_id, user_id)
       VALUES ($1, $2, $3), ($4, $2, $5)`,
      [
        `cp-${crypto.randomUUID().slice(0, 10)}`,
        newId,
        user.id,
        `cp-${crypto.randomUUID().slice(0, 10)}`,
        product.seller_id,
      ]
    );
    return newId;
  });

  const detail = await fetchConversationSummaryForUser(convId, user.id);
  if (createdNew) {
    void dispatchUserNotification({
      userId: product.seller_id,
      senderId: user.id,
      type: "new_inquiry",
      category: "messages",
      priority: "high",
      title: `New inquiry from ${user.full_name}`,
      body: `${user.full_name} started a conversation about your listing.`,
      targetType: "conversation",
      targetId: convId,
      deepLink: `/messages/${convId}`,
      imageUrl: user.avatar_url ?? null,
      eventKey: `new_conv_${convId}`,
    });
  }
  return NextResponse.json({ data: detail }, { status: 201 });
}

/** Lists buyer & vendor conversations sorted by latest activity with search and unread/archived filters. */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const sp = req.nextUrl.searchParams;
  const filter = (sp.get("filter") || "all").toLowerCase();
  const search = (sp.get("search") || "").trim();
  const page = Math.max(1, Number(sp.get("page") || 1));
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 20)));
  const offset = (page - 1) * limit;

  const conds: string[] = [
    `(c.buyer_id = $1 OR c.vendor_id = $1)`,
    `(me.deleted_at IS NULL OR c.last_message_at > me.deleted_at)`,
  ];
  const vals: unknown[] = [user.id];

  if (filter === "archived") {
    conds.push(`COALESCE(me.archived, FALSE) = TRUE`);
  } else {
    conds.push(`COALESCE(me.archived, FALSE) = FALSE`);
  }

  if (filter === "rent") {
    conds.push(`LOWER(COALESCE(p.listing_type, '')) = 'rent'`);
  } else if (filter === "buy") {
    conds.push(`LOWER(COALESCE(p.listing_type, '')) IN ('buy', 'sale')`);
  }

  if (search) {
    vals.push(`%${search}%`);
    conds.push(
      `(other.full_name ILIKE $${vals.length} OR COALESCE(p.title, '') ILIKE $${vals.length} OR COALESCE(lm.message_text, '') ILIKE $${vals.length})`
    );
  }

  const unreadHaving =
    filter === "unread"
      ? `AND (
           COALESCE(me.marked_unread, FALSE) = TRUE
           OR (
             SELECT COUNT(*) FROM messages m
             WHERE m.conversation_id = c.id
               AND m.sender_id <> $1
               AND m.deleted_at IS NULL
               AND NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $1)
               AND (me.last_read_at IS NULL OR m.created_at > me.last_read_at)
           ) > 0
         )`
      : "";

  const res = await dbQuery(
    `SELECT
       c.id,
       c.buyer_id AS "buyerId",
       c.vendor_id AS "vendorId",
       c.product_id AS "productId",
       c.last_message_at AS "lastMessageAt",
       COALESCE(me.muted, FALSE) AS muted,
       COALESCE(me.archived, FALSE) AS archived,
       COALESCE(me.is_pinned, FALSE) AS "isPinned",
       COALESCE(me.marked_unread, FALSE) AS "markedUnread",
       EXISTS (
         SELECT 1 FROM user_blocks ub
         WHERE (ub.blocker_id = $1 AND ub.blocked_id = other.id)
            OR (ub.blocker_id = other.id AND ub.blocked_id = $1)
       ) AS blocked,
       GREATEST(
         CASE WHEN COALESCE(me.marked_unread, FALSE) THEN 1 ELSE 0 END,
         (
           SELECT COUNT(*)::int FROM messages m
           WHERE m.conversation_id = c.id
             AND m.sender_id <> $1
             AND m.deleted_at IS NULL
             AND NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $1)
             AND (me.last_read_at IS NULL OR m.created_at > me.last_read_at)
         )
       ) AS "unreadCount",
       json_build_object(
         'id', other.id,
         'fullName', other.full_name,
         'avatarUrl', other.avatar_url,
         'isVerified', other.is_verified,
         'isOnline', (COALESCE(other.show_online_status, TRUE) AND other.last_active_at > NOW() - INTERVAL '2 minutes'),
         'lastSeenAt', CASE WHEN COALESCE(other.show_last_seen, TRUE) AND COALESCE(other.show_online_status, TRUE) THEN other.last_active_at ELSE NULL END
       ) AS "otherParticipant",
       CASE WHEN p.id IS NOT NULL THEN json_build_object(
         'id', p.id,
         'title', p.title,
         'price', p.price_etb::float,
         'listingType', p.listing_type,
         'rentPeriod', p.rent_period,
         'thumbnailUrl', p.thumbnail_url,
         'status', p.status,
         'availabilityStatus', p.availability_status
       ) ELSE NULL END AS product,
       CASE WHEN lm.id IS NOT NULL THEN json_build_object(
         'id', lm.id,
         'senderId', lm.sender_id,
         'messageType', lm.message_type,
         'messageText', CASE WHEN lm.deleted_at IS NOT NULL THEN 'Message deleted' ELSE lm.message_text END,
         'createdAt', lm.created_at
       ) ELSE NULL END AS "lastMessage"
     FROM conversations c
     LEFT JOIN conversation_participants me
       ON me.conversation_id = c.id AND me.user_id = $1
     JOIN users other
       ON other.id = CASE WHEN c.buyer_id = $1 THEN c.vendor_id ELSE c.buyer_id END
     LEFT JOIN products p ON p.id = c.product_id
     LEFT JOIN messages lm ON lm.id = c.last_message_id
     WHERE ${conds.join(" AND ")} ${unreadHaving}
     ORDER BY COALESCE(me.is_pinned, FALSE) DESC, c.last_message_at DESC
     LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
    [...vals, limit, offset]
  );

  return NextResponse.json({
    items: res.rows,
    page,
    limit,
    hasMore: res.rows.length === limit,
  });
}
