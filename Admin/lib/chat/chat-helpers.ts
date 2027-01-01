import type { NextRequest } from "next/server";
import { dbQuery } from "@/lib/db/pool";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";
import {
  type DbMarketplaceUserRow,
  fetchUserWithStatsById,
  getBearerTokenFromRequest,
  verifyUserToken,
} from "@/lib/auth/user-token";

interface RateBucket {
  count: number;
  resetAt: number;
}

const messageRateBuckets = new Map<string, RateBucket>();

export function checkMessageRateLimit(userId: string): {
  allowed: boolean;
  retryAfterSeconds: number;
} {
  const now = Date.now();
  const cur = messageRateBuckets.get(userId);
  if (!cur || cur.resetAt <= now) {
    messageRateBuckets.set(userId, { count: 1, resetAt: now + 60_000 });
    return { allowed: true, retryAfterSeconds: 0 };
  }
  if (cur.count >= 25) {
    return {
      allowed: false,
      retryAfterSeconds: Math.max(1, Math.ceil((cur.resetAt - now) / 1000)),
    };
  }
  cur.count += 1;
  return { allowed: true, retryAfterSeconds: 0 };
}

export function sanitizeMessageText(raw: string): string {
  return raw
    .replace(/\u0000/g, "")
    .replace(/<[^>]*>/g, "")
    .trim()
    .slice(0, 2000);
}

/** Authenticates user strictly from Bearer token and refreshes database presence timestamp. */
export async function requireMarketplaceUser(
  req: NextRequest
): Promise<DbMarketplaceUserRow | null> {
  const token = getBearerTokenFromRequest(req);
  if (!token) return null;
  const payload = verifyUserToken(token, "user_access");
  if (!payload) return null;

  const user = await fetchUserWithStatsById(payload.sub);
  if (!user || user.status === "suspended") return null;

  await dbQuery(`UPDATE users SET last_active_at = NOW() WHERE id = $1`, [
    user.id,
  ]);
  return user;
}

export async function isBlockedBetween(
  userA: string,
  userB: string
): Promise<{ blocked: boolean; blockedByMe: boolean }> {
  const res = await dbQuery<{ blocker_id: string }>(
    `SELECT blocker_id FROM user_blocks
     WHERE (blocker_id = $1 AND blocked_id = $2)
        OR (blocker_id = $2 AND blocked_id = $1)`,
    [userA, userB]
  );
  if (res.rows.length === 0) return { blocked: false, blockedByMe: false };
  return {
    blocked: true,
    blockedByMe: res.rows.some((r) => r.blocker_id === userA),
  };
}

export interface ConversationRow {
  id: string;
  buyer_id: string;
  vendor_id: string;
  product_id: string | null;
}

export async function requireConversationParticipant(
  conversationId: string,
  userId: string
): Promise<ConversationRow | null> {
  const res = await dbQuery<ConversationRow>(
    `SELECT id, buyer_id, vendor_id, product_id
     FROM conversations
     WHERE id = $1 AND (buyer_id = $2 OR vendor_id = $2)
     LIMIT 1`,
    [conversationId, userId]
  );
  return res.rows[0] ?? null;
}

/** Sends in-app + FCM message notification respecting mute & privacy, deduplicated per message ID. */
export async function notifyRecipientPush(params: {
  recipientId: string;
  senderId?: string;
  senderName: string;
  senderAvatarUrl?: string | null;
  productTitle?: string | null;
  conversationId: string;
  messageId?: string;
  previewText: string;
  isMuted: boolean;
}): Promise<void> {
  const title = `New message from ${params.senderName}`;
  const body = params.productTitle
    ? `${params.productTitle}: ${params.previewText}`
    : params.previewText;

  await dispatchUserNotification({
    userId: params.recipientId,
    senderId: params.senderId ?? null,
    type: "new_message",
    category: "messages",
    priority: "high",
    title,
    body: body.slice(0, 140),
    targetType: "conversation",
    targetId: params.conversationId,
    deepLink: `/messages/${params.conversationId}`,
    imageUrl: params.senderAvatarUrl ?? null,
    eventKey: params.messageId ? `chat_msg_${params.messageId}` : null,
    skipPush: params.isMuted,
  });
}

export function buildMessageSelectSql(viewerUserIdParamIndex: number): string {
  return `
    SELECT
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
      COALESCE(m.is_pinned, FALSE) AS "isPinned",
      m.forwarded_from_id AS "forwardedFromId",
      m.edited_at AS "editedAt",
      m.created_at AS "createdAt",
      COALESCE(
        (
          SELECT json_agg(
            json_build_object(
              'reaction', r.reaction,
              'count', r.cnt,
              'reactedByMe', r.reacted_by_me
            )
            ORDER BY r.cnt DESC, r.reaction ASC
          )
          FROM (
            SELECT
              mr.reaction,
              COUNT(*)::int AS cnt,
              BOOL_OR(mr.user_id = $${viewerUserIdParamIndex}) AS reacted_by_me
            FROM message_reactions mr
            WHERE mr.message_id = m.id
            GROUP BY mr.reaction
          ) r
        ),
        '[]'::json
      ) AS reactions
    FROM messages m
    LEFT JOIN messages rm ON rm.id = m.reply_to_message_id
  `;
}

export async function fetchConversationSummaryForUser(
  conversationId: string,
  userId: string
) {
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
         WHERE (ub.blocker_id = $2 AND ub.blocked_id = other.id)
            OR (ub.blocker_id = other.id AND ub.blocked_id = $2)
       ) AS blocked,
       EXISTS (
         SELECT 1 FROM user_blocks ub
         WHERE ub.blocker_id = $2 AND ub.blocked_id = other.id
       ) AS "blockedByMe",
       GREATEST(
         CASE WHEN COALESCE(me.marked_unread, FALSE) THEN 1 ELSE 0 END,
         (
           SELECT COUNT(*)::int FROM messages m
           WHERE m.conversation_id = c.id
             AND m.sender_id <> $2
             AND m.deleted_at IS NULL
             AND NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $2)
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
       ) ELSE NULL END AS product
     FROM conversations c
     LEFT JOIN conversation_participants me
       ON me.conversation_id = c.id AND me.user_id = $2
     JOIN users other
       ON other.id = CASE WHEN c.buyer_id = $2 THEN c.vendor_id ELSE c.buyer_id END
     LEFT JOIN products p ON p.id = c.product_id
     WHERE c.id = $1
     LIMIT 1`,
    [conversationId, userId]
  );
  return res.rows[0] ?? null;
}
