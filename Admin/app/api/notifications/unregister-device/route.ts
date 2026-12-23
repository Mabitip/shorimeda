import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { deactivateUserDevice } from "@/lib/notifications/notification-service";

async function handleUnregister(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const deviceIdOrToken = String(
    body?.fcmToken ?? body?.token ?? body?.deviceId ?? req.nextUrl.searchParams.get("token") ?? ""
  ).trim();
  if (!deviceIdOrToken) {
    return NextResponse.json({ error: "Device ID or FCM token is required." }, { status: 400 });
  }
  await deactivateUserDevice({ userId: user.id, deviceIdOrToken });
  return NextResponse.json({ data: { unregistered: true } });
}

export const DELETE = handleUnregister;
export const POST = handleUnregister;
