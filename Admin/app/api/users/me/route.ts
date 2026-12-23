import { NextRequest, NextResponse } from "next/server";
import { dbQuery } from "@/lib/db/pool";
import {
  authenticateMarketplaceUser,
  type DbMarketplaceUserRow,
  normalizeEthiopianPhone,
  serializeMarketplaceUser,
} from "@/lib/auth/user-token";

export async function GET(req: NextRequest) {
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  return NextResponse.json({ data: { user: serializeMarketplaceUser(user) } });
}

export async function PATCH(req: NextRequest) {
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
  }

  const fullName = String(body.fullName ?? user.full_name).trim();
  const rawPhone =
    body.phone !== undefined ? String(body.phone).trim() : (user.phone ?? "");
  const phone = rawPhone ? normalizeEthiopianPhone(rawPhone) : null;
  const location = String(body.location ?? user.location ?? "").trim();
  const username =
    body.username !== undefined
      ? String(body.username).trim() || null
      : user.username;

  const updated = await dbQuery<DbMarketplaceUserRow>(
    `UPDATE users
     SET full_name = $2, phone = $3, location = $4, username = $5
     WHERE id = $1
     RETURNING id, full_name, username, email, phone, password_hash, avatar_url, location, status, is_verified, wallet_balance_etb, created_at`,
    [user.id, fullName, phone, location, username]
  );

  return NextResponse.json({
    data: { user: serializeMarketplaceUser(updated.rows[0]) },
  });
}
