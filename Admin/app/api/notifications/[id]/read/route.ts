import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { markNotificationOpened } from "@/lib/notifications/notification-service";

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
  await markNotificationOpened(id, user.id);
  return NextResponse.json({ data: { id, isRead: true } });
}

export const PATCH = handleMarkRead;
export const POST = handleMarkRead;
