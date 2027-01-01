import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const newPassword = String(body?.newPassword ?? body?.password ?? "");
  const resetToken = String(body?.resetToken ?? "").trim();
  const otpReference = String(body?.otpReference ?? "").trim();
  const code = String(body?.code ?? "").trim();

  if (newPassword.length < 8) {
    return NextResponse.json(
      { error: "Password must be at least 8 characters long." },
      { status: 400 }
    );
  }

  const otpRes = await dbQuery<{
    id: string;
    user_id: string | null;
    code_hash: string;
    reset_token: string | null;
    expires_at: string;
  }>(
    `SELECT id, user_id, code_hash, reset_token, expires_at
     FROM auth_otps
     WHERE ($1 <> '' AND reset_token = $1) OR ($2 <> '' AND id = $2)
     ORDER BY created_at DESC LIMIT 1`,
    [resetToken, otpReference]
  );

  const row = otpRes.rows[0];
  if (!row || !row.user_id || new Date(row.expires_at).getTime() < Date.now()) {
    return NextResponse.json(
      { error: "Invalid or expired password reset session." },
      { status: 400 }
    );
  }

  const tokenOk = resetToken && row.reset_token && resetToken === row.reset_token;
  const codeOk =
    code &&
    crypto.createHash("sha256").update(code).digest("hex") === row.code_hash;

  if (!tokenOk && !codeOk) {
    return NextResponse.json(
      { error: "OTP verification required before resetting password." },
      { status: 400 }
    );
  }

  const passwordHash = await bcrypt.hash(newPassword, 10);
  await dbQuery(`UPDATE users SET password_hash = $2 WHERE id = $1`, [
    row.user_id,
    passwordHash,
  ]);
  await dbQuery(`DELETE FROM auth_otps WHERE id = $1`, [row.id]);

  void dispatchUserNotification({
    userId: row.user_id,
    type: "security_alert",
    category: "system",
    priority: "high",
    title: "Password Reset Completed",
    body: "Your Shiromeda password was reset successfully. Contact Support if you did not authorize this.",
    deepLink: "/settings/security",
    eventKey: `pw_reset_${row.id}`,
  });

  return withCors(
    req,
    NextResponse.json({
      data: { message: "Your password has been reset. Please sign in." },
    })
  );
}
