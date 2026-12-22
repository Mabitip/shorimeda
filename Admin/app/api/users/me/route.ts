import { NextRequest, NextResponse } from "next/server";
import { dbQuery } from "@/lib/db/pool";
import {
  type DbMarketplaceUserRow,
  fetchUserWithStatsById,
  getBearerTokenFromRequest,
  normalizeEthiopianPhone,
  serializeMarketplaceUser,
  verifyUserToken,
} from "@/lib/auth/user-token";

async function authenticateUser(req: NextRequest) {
  const token = getBearerTokenFromRequest(req);
  if (!token) return null;
  const payload = verifyUserToken(token, "user_access");
  if (!payload) return null;
  const user = await fetchUserWithStatsById(payload.sub);
  if (!user || user.status === "suspended") return null;
  return user;
}

export async function GET(req: NextRequest) {
  const user = await authenticateUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  return NextResponse.json({ data: { user: serializeMarketplaceUser(user) } });
}

export async function PATCH(req: NextRequest) {
  const user = await authenticateUser(req);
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
  const phone = normalizeEthiopianPhone(String(body.phone ?? user.phone));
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
