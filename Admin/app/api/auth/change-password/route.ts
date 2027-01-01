import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser, issueUserTokens } from "@/lib/auth/user-token";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Authentication required." }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const currentPassword = String(body?.currentPassword ?? "");
  const newPassword = String(body?.newPassword ?? "");

  if (newPassword.length < 8) {
    return NextResponse.json(
      { error: "New password must be at least 8 characters." },
      { status: 400 }
    );
  }

  if (user.password_hash) {
    const valid = await bcrypt.compare(currentPassword, user.password_hash);
    if (!valid) {
      return NextResponse.json(
        { error: "Current password is incorrect." },
        { status: 400 }
      );
    }
  }

  const newHash = await bcrypt.hash(newPassword, 10);
  await dbQuery(`UPDATE users SET password_hash = $2 WHERE id = $1`, [user.id, newHash]);

  void dispatchUserNotification({
    userId: user.id,
    type: "password_changed",
    category: "system",
    priority: "high",
    title: "Password Changed",
    body: "Your Shiromeda account password was updated. Contact support immediately if this wasn't you.",
    deepLink: "/settings/security",
  });

  const tokens = issueUserTokens({ id: user.id, email: user.email });
  return withCors(
    req,
    NextResponse.json({
      data: {
        ...tokens,
        message: "Password updated successfully.",
      },
    })
  );
}
