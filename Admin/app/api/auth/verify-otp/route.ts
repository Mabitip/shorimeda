import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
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
  const code = String(body?.code ?? "").trim();
  const otpReference = String(body?.otpReference ?? "").trim();
  const identifier = String(body?.identifier ?? "").trim().toLowerCase();
  const purpose = String(body?.purpose ?? "password_reset").trim();

  if (!/^\d{6}$/.test(code)) {
    return NextResponse.json(
      { code: "INVALID_OTP", error: "Please enter a valid 6-digit OTP code." },
      { status: 400 }
    );
  }

  const res = await dbQuery<{
    id: string;
    user_id: string | null;
    code_hash: string;
    attempts: number;
    max_attempts: number;
    expires_at: string;
    verified_at: string | null;
  }>(
    `SELECT id, user_id, code_hash, attempts, max_attempts, expires_at, verified_at
     FROM auth_otps
     WHERE ($1 <> '' AND id = $1) OR ($2 <> '' AND identifier = $2 AND purpose = $3)
     ORDER BY created_at DESC
     LIMIT 1`,
    [otpReference, identifier, purpose]
  );

  const row = res.rows[0];
  if (!row || !row.user_id) {
    return NextResponse.json(
      { code: "INVALID_OTP", error: "Invalid verification code." },
      { status: 400 }
    );
  }

  if (new Date(row.expires_at).getTime() < Date.now()) {
    return NextResponse.json(
      { code: "OTP_EXPIRED", error: "Verification code has expired. Request a new code." },
      { status: 400 }
    );
  }

  if (row.attempts >= row.max_attempts) {
    return NextResponse.json(
      { code: "MAX_ATTEMPTS", error: "Maximum OTP attempts exceeded. Please resend a new code." },
      { status: 429 }
    );
  }

  const providedHash = crypto.createHash("sha256").update(code).digest("hex");
  if (providedHash !== row.code_hash) {
    await dbQuery(`UPDATE auth_otps SET attempts = attempts + 1 WHERE id = $1`, [row.id]);
    return NextResponse.json(
      { code: "INVALID_OTP", error: "Incorrect verification code." },
      { status: 400 }
    );
  }

  const resetToken = crypto.randomBytes(24).toString("hex");
  await dbQuery(
    `UPDATE auth_otps SET verified_at = NOW(), reset_token = $2 WHERE id = $1`,
    [row.id, resetToken]
  );

  if (purpose === "register" || purpose === "verify_account" || purpose === "email_verify" || purpose === "phone_verify") {
    await dbQuery(
      `UPDATE users
       SET is_verified = TRUE,
           email_verified = CASE WHEN $2 LIKE '%@%' THEN TRUE ELSE email_verified END,
           phone_verified = CASE WHEN $2 NOT LIKE '%@%' THEN TRUE ELSE phone_verified END
       WHERE id = $1`,
      [row.user_id, identifier]
    ).catch(() => {});
    void dispatchUserNotification({
      userId: row.user_id,
      type: "account_verified",
      category: "system",
      priority: "normal",
      title: "Account Verified",
      body: "Your Shiromeda account verification is complete.",
      deepLink: "/settings/security",
      eventKey: `verified_${row.id}`,
    });
  }

  return withCors(
    req,
    NextResponse.json({
      data: {
        verified: true,
        otpReference: row.id,
        resetToken,
      },
    })
  );
}
