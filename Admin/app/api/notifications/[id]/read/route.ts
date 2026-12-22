import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

async function handleMarkRead(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const { id } = await context.params;
  await dbQuery(
    `UPDATE user_notifications
     SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
     WHERE id = $1 AND user_id = $2`,
    [id, user.id]
  );
  return NextResponse.json({ data: { id, isRead: true } });
}

export const PATCH = handleMarkRead;
export const POST = handleMarkRead;
