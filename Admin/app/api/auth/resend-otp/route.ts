import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const identifier = String(body?.identifier ?? "").trim().toLowerCase();
  const otpReference = String(body?.otpReference ?? "").trim();
  const purpose = String(body?.purpose ?? "password_reset").trim();

  if (!identifier && !otpReference) {
    return NextResponse.json(
      { error: "Identifier or OTP reference is required." },
      { status: 400 }
    );
  }

  const existing = await dbQuery<{ user_id: string | null; identifier: string }>(
    `SELECT user_id, identifier FROM auth_otps
     WHERE ($1 <> '' AND id = $1) OR ($2 <> '' AND identifier = $2)
     ORDER BY created_at DESC LIMIT 1`,
    [otpReference, identifier]
  );

  const code = String(crypto.randomInt(100000, 999999));
  const codeHash = crypto.createHash("sha256").update(code).digest("hex");
  const newRef = `otp-${crypto.randomUUID().slice(0, 12)}`;

  await dbQuery(
    `INSERT INTO auth_otps (id, user_id, identifier, purpose, code_hash, expires_at)
     VALUES ($1, $2, $3, $4, $5, NOW() + INTERVAL '10 minutes')`,
    [
      newRef,
      existing.rows[0]?.user_id ?? null,
      existing.rows[0]?.identifier ?? identifier,
      purpose,
      codeHash,
    ]
  );

  return withCors(
    req,
    NextResponse.json({
      data: {
        otpReference: newRef,
        message: "A fresh verification code has been issued.",
      },
    })
  );
}
