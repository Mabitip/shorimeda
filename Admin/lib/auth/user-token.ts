import crypto from "node:crypto";
import { NextResponse, type NextRequest } from "next/server";
import { dbQuery } from "@/lib/db/pool";

export const USER_SESSION_COOKIE = "shiromeda_user_token";

export interface UserTokenPayload {
  sub: string;
  email: string;
  kind: "user_access" | "user_refresh";
  exp: number;
}

export interface DbMarketplaceUserRow {
  id: string;
  full_name: string;
  username: string | null;
  email: string;
  phone: string | null;
  password_hash: string | null;
  avatar_url: string | null;
  location: string | null;
  bio?: string | null;
  status: string;
  is_verified: boolean;
  email_verified?: boolean;
  phone_verified?: boolean;
  auth_provider?: string;
  wallet_balance_etb: string | number;
  created_at: string;
  listings_count?: number;
  sales_and_rentals_count?: number;
}

function getSecret(): string {
  return (
    process.env.USER_SESSION_SECRET ||
    process.env.ADMIN_SESSION_SECRET ||
    process.env.DATABASE_URL ||
    "shiromeda-dev-ephemeral-secret"
  );
}

export function signUserToken(
  payload: Omit<UserTokenPayload, "exp">,
  ttlSeconds: number
): string {
  const fullPayload: UserTokenPayload = {
    ...payload,
    exp: Math.floor(Date.now() / 1000) + ttlSeconds,
  };
  const body = Buffer.from(JSON.stringify(fullPayload)).toString("base64url");
  const sig = crypto
    .createHmac("sha256", getSecret())
    .update(body)
    .digest("base64url");
  return `${body}.${sig}`;
}

export function issueUserTokens(user: { id: string; email: string }) {
  return {
    accessToken: signUserToken(
      { sub: user.id, email: user.email, kind: "user_access" },
      60 * 60 * 24 * 7
    ),
    refreshToken: signUserToken(
      { sub: user.id, email: user.email, kind: "user_refresh" },
      60 * 60 * 24 * 30
    ),
  };
}

export function verifyUserToken(
  token: string,
  expectedKind: "user_access" | "user_refresh" = "user_access"
): UserTokenPayload | null {
  const parts = token.split(".");
  if (parts.length !== 2) return null;
  const [body, sig] = parts;
  const expectedSig = crypto
    .createHmac("sha256", getSecret())
    .update(body)
    .digest("base64url");

  const sigBuf = Buffer.from(sig);
  const expBuf = Buffer.from(expectedSig);
  if (sigBuf.length !== expBuf.length) return null;
  if (!crypto.timingSafeEqual(sigBuf, expBuf)) return null;

  try {
    const decoded = JSON.parse(
      Buffer.from(body, "base64url").toString("utf8")
    ) as UserTokenPayload;
    if (
      !decoded.sub ||
      decoded.kind !== expectedKind ||
      !decoded.exp ||
      decoded.exp < Math.floor(Date.now() / 1000)
    ) {
      return null;
    }
    return decoded;
  } catch {
    return null;
  }
}

export function getBearerTokenFromRequest(req: NextRequest): string | null {
  const auth = req.headers.get("authorization");
  if (auth?.toLowerCase().startsWith("bearer ")) {
    const token = auth.slice(7).trim();
    if (token) return token;
  }
  const cookieToken = req.cookies.get(USER_SESSION_COOKIE)?.value?.trim();
  return cookieToken || null;
}

export function setUserSessionCookie(
  res: NextResponse,
  accessToken: string
): NextResponse {
  res.cookies.set(USER_SESSION_COOKIE, accessToken, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: 60 * 60 * 24 * 7,
  });
  return res;
}

export function clearUserSessionCookie(res: NextResponse): NextResponse {
  res.cookies.set(USER_SESSION_COOKIE, "", {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: 0,
  });
  return res;
}

export function normalizeEthiopianPhone(raw: string): string {
  const cleaned = raw.replace(/[\s\-()]/g, "");
  if (cleaned.startsWith("+251")) return cleaned;
  if (cleaned.startsWith("251") && cleaned.length === 12) return `+${cleaned}`;
  if (cleaned.startsWith("0") && cleaned.length === 10) {
    return `+251${cleaned.slice(1)}`;
  }
  return cleaned;
}

export function serializeMarketplaceUser(row: DbMarketplaceUserRow) {
  const hasPhone = Boolean(row.phone && row.phone.trim().length > 0);
  return {
    id: row.id,
    fullName: row.full_name,
    username: row.username,
    email: row.email,
    phone: row.phone ?? "",
    avatarUrl: row.avatar_url,
    location: row.location ?? "Addis Ababa, Ethiopia",
    bio: row.bio ?? null,
    isVerified: row.is_verified,
    emailVerified: Boolean(row.email_verified ?? row.is_verified),
    phoneVerified: Boolean(row.phone_verified ?? (hasPhone && row.is_verified)),
    authProvider: row.auth_provider ?? "local",
    rating: 4.9,
    listingsCount: Number(row.listings_count ?? 0),
    salesAndRentalsCount: Number(row.sales_and_rentals_count ?? 0),
    walletBalance: Number(row.wallet_balance_etb ?? 0),
    createdAt: row.created_at,
  };
}

export async function fetchUserWithStatsById(userId: string) {
  const res = await dbQuery<DbMarketplaceUserRow>(
    `SELECT
       u.id, u.full_name, u.username, u.email, u.phone, u.password_hash,
       u.avatar_url, u.location, u.bio, u.status, u.is_verified,
       COALESCE(u.email_verified, u.is_verified) AS email_verified,
       COALESCE(u.phone_verified, FALSE) AS phone_verified,
       COALESCE(u.auth_provider, 'local') AS auth_provider,
       u.wallet_balance_etb, u.created_at,
       (SELECT COUNT(*)::int FROM products p WHERE p.seller_id = u.id) AS listings_count,
       (SELECT COUNT(*)::int FROM orders o WHERE o.seller_id = u.id OR o.customer_id = u.id) AS sales_and_rentals_count
     FROM users u
     WHERE u.id = $1
     LIMIT 1`,
    [userId]
  );
  return res.rows[0] ?? null;
}

export async function authenticateMarketplaceUser(req: NextRequest) {
  const token = getBearerTokenFromRequest(req);
  if (!token) return null;
  const payload = verifyUserToken(token, "user_access");
  if (!payload) return null;
  const user = await fetchUserWithStatsById(payload.sub);
  if (!user || user.status === "suspended") return null;
  return user;
}
