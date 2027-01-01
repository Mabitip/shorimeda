import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import {
  type DbMarketplaceUserRow,
  issueUserTokens,
  normalizeEthiopianPhone,
  serializeMarketplaceUser,
} from "@/lib/auth/user-token";
import { detectUploadedImageMime, saveUploadedMedia } from "@/lib/media/media-store";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      { error: "Database not configured." },
      { status: 503 }
    );
  }

  const contentType = req.headers.get("content-type") ?? "";
  let fullName = "";
  let phone = "";
  let email = "";
  let password = "";
  let avatarFile: File | null = null;

  if (contentType.includes("multipart/form-data")) {
    const form = await req.formData().catch(() => null);
    if (!form) {
      return NextResponse.json({ error: "Invalid form data." }, { status: 400 });
    }
    fullName = String(form.get("fullName") ?? "").trim();
    phone = String(form.get("phone") ?? "").trim();
    email = String(form.get("email") ?? "").trim().toLowerCase();
    password = String(form.get("password") ?? "");
    const img = form.get("profileImage");
    if (img instanceof File && img.size > 0) {
      avatarFile = img;
    }
  } else {
    const body = (await req.json().catch(() => null)) as Record<
      string,
      unknown
    > | null;
    if (!body) {
      return NextResponse.json({ error: "Invalid JSON body." }, { status: 400 });
    }
    fullName = String(body.fullName ?? "").trim();
    phone = String(body.phone ?? "").trim();
    email = String(body.email ?? "").trim().toLowerCase();
    password = String(body.password ?? "");
  }

  if (!fullName || !phone || !email || password.length < 8) {
    return NextResponse.json(
      {
        error:
          "Full name, phone, email, and a password of at least 8 characters are required.",
      },
      { status: 400 }
    );
  }

  const normalizedPhone = normalizeEthiopianPhone(phone);
  const existing = await dbQuery<{ id: string }>(
    `SELECT id FROM users WHERE LOWER(email) = LOWER($1) OR phone = $2 LIMIT 1`,
    [email, normalizedPhone]
  );
  if (existing.rows.length > 0) {
    return NextResponse.json(
      { error: "An account with this email or phone already exists." },
      { status: 409 }
    );
  }

  const id = `usr-${crypto.randomUUID().slice(0, 8)}`;
  const usernameBase = fullName
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "_")
    .replace(/^_|_$/g, "");
  const username = `${usernameBase || "member"}_${id.slice(-4)}`;
  const passwordHash = await bcrypt.hash(password, 10);

  let avatarUrl: string | null = null;
  if (avatarFile && avatarFile.size <= 6 * 1024 * 1024) {
    const buf = Buffer.from(await avatarFile.arrayBuffer());
    const detected = detectUploadedImageMime(buf, avatarFile.name);
    if (detected) {
      const saved = await saveUploadedMedia({
        ownerId: id,
        scope: "avatar",
        mimeType: detected.mime,
        fileName: avatarFile.name || `avatar${detected.ext}`,
        buffer: buf,
      });
      avatarUrl = saved.url;
    }
  }

  const inserted = await dbQuery<DbMarketplaceUserRow>(
    `INSERT INTO users (id, full_name, username, email, phone, password_hash, avatar_url, location, status, is_verified, wallet_balance_etb)
     VALUES ($1, $2, $3, $4, $5, $6, $7, 'Addis Ababa, Ethiopia', 'active', FALSE, 0)
     RETURNING id, full_name, username, email, phone, password_hash, avatar_url, location, bio, status, is_verified, wallet_balance_etb, created_at`,
    [id, fullName, username, email, normalizedPhone, passwordHash, avatarUrl]
  );

  const user = inserted.rows[0];
  void dispatchUserNotification({
    userId: user.id,
    type: "account_created",
    category: "system",
    title: "Welcome to Shiromeda",
    body: "Your Shiromeda marketplace account has been created. Complete your profile or top up your wallet anytime.",
    deepLink: "/settings/security",
    eventKey: `welcome_${user.id}`,
  });
  const tokens = issueUserTokens({ id: user.id, email: user.email });
  return withCors(
    req,
    NextResponse.json(
      {
        data: {
          ...tokens,
          user: serializeMarketplaceUser(user),
        },
      },
      { status: 201 }
    )
  );
}
