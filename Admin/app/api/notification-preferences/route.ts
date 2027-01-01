import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import {
  getUserNotificationPreferences,
  updateUserNotificationPreferences,
} from "@/lib/notifications/notification-service";

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  try {
    const prefs = await getUserNotificationPreferences(user.id);
    return NextResponse.json({ data: prefs });
  } catch (err) {
    console.error("[GET /api/notification-preferences]", err);
    return NextResponse.json(
      { code: "SERVER_ERROR", error: "Failed to load notification preferences." },
      { status: 500 }
    );
  }
}

async function handleUpdate(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid JSON body." }, { status: 400 });
  }
  try {
    const updated = await updateUserNotificationPreferences(user.id, {
    pushEnabled:
      typeof body.pushEnabled === "boolean" ? body.pushEnabled : undefined,
    inAppEnabled:
      typeof body.inAppEnabled === "boolean"
        ? body.inAppEnabled
        : typeof body.inAppNotifications === "boolean"
          ? body.inAppNotifications
          : undefined,
    emailEnabled:
      typeof body.emailEnabled === "boolean"
        ? body.emailEnabled
        : typeof body.emailNotifications === "boolean"
          ? body.emailNotifications
          : undefined,
    messageEnabled:
      typeof body.messageEnabled === "boolean" ? body.messageEnabled : undefined,
    walletEnabled:
      typeof body.walletEnabled === "boolean" ? body.walletEnabled : undefined,
    orderEnabled:
      typeof body.orderEnabled === "boolean" ? body.orderEnabled : undefined,
    rentalEnabled:
      typeof body.rentalEnabled === "boolean" ? body.rentalEnabled : undefined,
    productEnabled:
      typeof body.productEnabled === "boolean" ? body.productEnabled : undefined,
    promotionEnabled:
      typeof body.promotionEnabled === "boolean" ? body.promotionEnabled : undefined,
    systemEnabled:
      typeof body.systemEnabled === "boolean" ? body.systemEnabled : undefined,
    soundEnabled:
      typeof body.soundEnabled === "boolean" ? body.soundEnabled : undefined,
    vibrationEnabled:
      typeof body.vibrationEnabled === "boolean"
        ? body.vibrationEnabled
        : undefined,
    hideMessagePreviews:
      typeof body.hideMessagePreviews === "boolean"
        ? body.hideMessagePreviews
        : typeof body.notificationPrivacy === "boolean"
          ? body.notificationPrivacy
          : undefined,
    quietHoursEnabled:
      typeof body.quietHoursEnabled === "boolean"
        ? body.quietHoursEnabled
        : undefined,
    quietHoursStart:
      typeof body.quietHoursStart === "string"
        ? body.quietHoursStart.slice(0, 5)
        : undefined,
    quietHoursEnd:
      typeof body.quietHoursEnd === "string"
        ? body.quietHoursEnd.slice(0, 5)
        : undefined,
  });
    return NextResponse.json({ data: updated });
  } catch (err) {
    console.error("[PATCH /api/notification-preferences]", err);
    return NextResponse.json(
      { code: "SERVER_ERROR", error: "Failed to update notification preferences." },
      { status: 500 }
    );
  }
}

export const PATCH = handleUpdate;
export const PUT = handleUpdate;
