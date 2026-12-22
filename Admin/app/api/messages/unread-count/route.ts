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
    `SELECT COUNT(*)::int AS total
     FROM messages m
     JOIN conversations c ON c.id = m.conversation_id
     LEFT JOIN conversation_participants cp
       ON cp.conversation_id = c.id AND cp.user_id = $1
     WHERE (c.buyer_id = $1 OR c.vendor_id = $1)
       AND COALESCE(cp.archived, FALSE) = FALSE
       AND m.sender_id <> $1
       AND m.deleted_at IS NULL
       AND (cp.last_read_at IS NULL OR m.created_at > cp.last_read_at)`,
    [user.id]
  );

  return NextResponse.json({ data: { unreadCount: res.rows[0]?.total ?? 0 } });
}
