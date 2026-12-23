import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const res = await dbQuery<{ total: number }>(
    `SELECT COALESCE(SUM(conv_unread), 0)::int AS total
     FROM (
       SELECT
         GREATEST(
           CASE WHEN COALESCE(cp.marked_unread, FALSE) THEN 1 ELSE 0 END,
           (
             SELECT COUNT(*)::int FROM messages m
             WHERE m.conversation_id = c.id
               AND m.sender_id <> $1
               AND m.deleted_at IS NULL
               AND NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $1)
               AND (cp.last_read_at IS NULL OR m.created_at > cp.last_read_at)
           )
         ) AS conv_unread
       FROM conversations c
       LEFT JOIN conversation_participants cp
         ON cp.conversation_id = c.id AND cp.user_id = $1
       WHERE (c.buyer_id = $1 OR c.vendor_id = $1)
         AND COALESCE(cp.archived, FALSE) = FALSE
         AND (cp.deleted_at IS NULL OR c.last_message_at > cp.deleted_at)
     ) sub`,
    [user.id]
  );

  return NextResponse.json({ data: { unreadCount: res.rows[0]?.total ?? 0 } });
}
