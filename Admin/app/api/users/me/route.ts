import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import {
  authenticateMarketplaceUser,
  clearUserSessionCookie,
  type DbMarketplaceUserRow,
  normalizeEthiopianPhone,
  serializeMarketplaceUser,
} from "@/lib/auth/user-token";
import { detectUploadedImageMime, saveUploadedMedia } from "@/lib/media/media-store";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  return withCors(req, NextResponse.json({ data: { user: serializeMarketplaceUser(user) } }));
}

async function handleProfileUpdate(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const contentType = req.headers.get("content-type") ?? "";
  let fullName = user.full_name;
  let phone = user.phone;
  let email = user.email;
  let location = user.location ?? "Addis Ababa, Ethiopia";
  let username = user.username;
  let bio = user.bio ?? null;
  let avatarUrl = user.avatar_url;

  if (contentType.includes("multipart/form-data")) {
    const form = await req.formData().catch(() => null);
    if (!form) {
      return NextResponse.json({ error: "Invalid multipart form." }, { status: 400 });
    }
    fullName = String(form.get("fullName") ?? fullName).trim() || user.full_name;
    const rawPhone = form.get("phone")?.toString().trim();
    if (rawPhone) phone = normalizeEthiopianPhone(rawPhone);
    const rawEmail = form.get("email")?.toString().trim().toLowerCase();
    if (rawEmail) email = rawEmail;
    location = String(form.get("location") ?? location).trim();
    if (form.has("username")) {
      username = String(form.get("username") ?? "").trim() || null;
    }
    if (form.has("bio")) {
      bio = String(form.get("bio") ?? "").trim() || null;
    }
    const img = form.get("profileImage");
    if (img instanceof File && img.size > 0 && img.size <= 6 * 1024 * 1024) {
      const buf = Buffer.from(await img.arrayBuffer());
      const detected = detectUploadedImageMime(buf, img.name);
      if (detected) {
        const stored = await saveUploadedMedia({
          ownerId: user.id,
          scope: "avatar",
          mimeType: detected.mime,
          fileName: img.name || `avatar${detected.ext}`,
          buffer: buf,
        });
        avatarUrl = stored.url;
      }
    }
  } else {
    const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
    if (!body) {
      return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
    }
    fullName = String(body.fullName ?? user.full_name).trim() || user.full_name;
    const rawPhone =
      body.phone !== undefined ? String(body.phone).trim() : (user.phone ?? "");
    phone = rawPhone ? normalizeEthiopianPhone(rawPhone) : null;
    if (body.email !== undefined && String(body.email).trim()) {
      email = String(body.email).trim().toLowerCase();
    }
    location = String(body.location ?? user.location ?? "").trim();
    if (body.username !== undefined) {
      username = String(body.username).trim() || null;
    }
    if (body.bio !== undefined) {
      bio = String(body.bio).trim() || null;
    }
  }

  // Prevent email/phone collisions with another account
  const conflict = await dbQuery<{ id: string }>(
    `SELECT id FROM users
     WHERE id <> $1
       AND (LOWER(email) = LOWER($2) OR ($3::text IS NOT NULL AND phone = $3))
     LIMIT 1`,
    [user.id, email, phone]
  );
  if (conflict.rows[0]) {
    return NextResponse.json(
      { error: "That email or phone number is already used by another account." },
      { status: 409 }
    );
  }

  const updated = await dbQuery<DbMarketplaceUserRow>(
    `UPDATE users
     SET full_name = $2, phone = $3, email = $4, location = $5, username = $6, bio = $7, avatar_url = $8
     WHERE id = $1
     RETURNING id, full_name, username, email, phone, password_hash, avatar_url, location, bio, status, is_verified, wallet_balance_etb, created_at`,
    [user.id, fullName, phone, email, location, username, bio, avatarUrl]
  );

  return withCors(
    req,
    NextResponse.json({
      data: {
        user: serializeMarketplaceUser(updated.rows[0]),
        message: "Profile updated successfully.",
      },
    })
  );
}

export const PATCH = handleProfileUpdate;
export const POST = handleProfileUpdate;

export async function DELETE(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const password = String(body?.password ?? "");
  if (user.password_hash && password) {
    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) {
      return NextResponse.json(
        { error: "Current password is incorrect." },
        { status: 400 }
      );
    }
  } else if (user.password_hash && (user.auth_provider ?? "local") === "local") {
    return NextResponse.json(
      { error: "Password confirmation is required to delete your account." },
      { status: 400 }
    );
  }

  const anonSuffix = crypto.randomUUID().slice(0, 8);
  await dbQuery(
    `UPDATE users
     SET status = 'deleted',
         full_name = 'Deleted User',
         email = $2,
         phone = $3,
         password_hash = NULL,
         avatar_url = NULL
     WHERE id = $1`,
    [user.id, `deleted_${anonSuffix}@shiromeda.invalid`, `del_${anonSuffix}`]
  );
  await dbQuery(
    `UPDATE products SET status = 'expired', availability_status = 'unavailable' WHERE seller_id = $1`,
    [user.id]
  );

  const res = NextResponse.json({
    data: { message: "Your Shiromeda account has been deactivated." },
  });
  return withCors(req, clearUserSessionCookie(res));
}
