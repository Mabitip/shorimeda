import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { markAllNotificationsOpened } from "@/lib/notifications/notification-service";

async function handleMarkAllRead(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  await markAllNotificationsOpened(user.id);
  return NextResponse.json({ data: { updated: true } });
}

export const POST = handleMarkAllRead;
export const PATCH = handleMarkAllRead;
