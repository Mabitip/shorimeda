import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { registerUserDevice } from "@/lib/notifications/notification-service";

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  const token = String(body?.token ?? body?.fcmToken ?? "").trim();
  if (!token) {
    return NextResponse.json({ error: "FCM token is required." }, { status: 400 });
  }

  await registerUserDevice({
    userId: user.id,
    fcmToken: token,
    platform: body?.platform ? String(body.platform) : "android",
    deviceName: body?.deviceName ? String(body.deviceName) : undefined,
  });

  return NextResponse.json({ data: { registered: true } });
}
