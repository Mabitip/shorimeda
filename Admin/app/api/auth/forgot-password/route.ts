import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { normalizeEthiopianPhone } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const rawIdentifier = String(
    body?.identifier ?? body?.email ?? body?.phone ?? ""
  ).trim();
  if (!rawIdentifier) {
    return NextResponse.json(
      { error: "Email or phone number is required." },
      { status: 400 }
    );
  }

  const normalizedPhone = rawIdentifier.includes("@")
    ? rawIdentifier
    : normalizeEthiopianPhone(rawIdentifier);

  // Rate limit per identifier: max 5 reset requests per 15 minutes
  const recentRes = await dbQuery<{ cnt: number }>(
    `SELECT COUNT(*)::int AS cnt
     FROM auth_otps
     WHERE identifier = $1 AND purpose = 'password_reset'
       AND created_at >= NOW() - INTERVAL '15 minutes'`,
    [rawIdentifier.toLowerCase()]
  );
  if ((recentRes.rows[0]?.cnt ?? 0) >= 5) {
    return NextResponse.json(
      { error: "Too many verification requests. Please try again in 15 minutes." },
      { status: 429 }
    );
  }

  const userRes = await dbQuery<{ id: string }>(
    `SELECT id FROM users
     WHERE (LOWER(email) = LOWER($1) OR phone = $2 OR phone = $1)
       AND status = 'active'
     LIMIT 1`,
    [rawIdentifier, normalizedPhone]
  );

  const otpReference = `otp-${crypto.randomUUID().slice(0, 12)}`;
  const code = String(crypto.randomInt(100000, 999999));
  const codeHash = crypto.createHash("sha256").update(code).digest("hex");

  await dbQuery(
    `INSERT INTO auth_otps (id, user_id, identifier, purpose, code_hash, expires_at)
     VALUES ($1, $2, $3, 'password_reset', $4, NOW() + INTERVAL '10 minutes')`,
    [
      otpReference,
      userRes.rows[0]?.id ?? null,
      rawIdentifier.toLowerCase(),
      codeHash,
    ]
  );

  // Never expose whether the email/phone exists in the response body.
  if (userRes.rows[0]?.id) {
    console.info(`[Shiromeda OTP] password_reset ref=${otpReference}`);
  }

  return withCors(
    req,
    NextResponse.json({
      data: {
        otpReference,
        message: "If an account exists, a 6-digit verification code has been sent.",
      },
    })
  );
}
