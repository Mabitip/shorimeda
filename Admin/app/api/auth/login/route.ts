import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  type DbMarketplaceUserRow,
  issueUserTokens,
  normalizeEthiopianPhone,
  serializeMarketplaceUser,
  setUserSessionCookie,
} from "@/lib/auth/user-token";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      { error: "Database not configured." },
      { status: 503 }
    );
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
  }

  const rawIdentifier = String(
    body.identifier ?? body.email ?? body.phone ?? ""
  ).trim();
  const password = String(body.password ?? "");

  if (!rawIdentifier || !password) {
    return NextResponse.json(
      { error: "Email/phone and password are required." },
      { status: 400 }
    );
  }

  const isEmail = rawIdentifier.includes("@");
  const normalizedPhone = isEmail
    ? rawIdentifier
    : normalizeEthiopianPhone(rawIdentifier);

  const res = await dbQuery<DbMarketplaceUserRow & { last_login_ua?: string | null }>(
    `SELECT
       u.id, u.full_name, u.username, u.email, u.phone, u.password_hash,
       u.avatar_url, u.location, u.status, u.is_verified,
       u.wallet_balance_etb, u.created_at, u.last_login_ua,
       (SELECT COUNT(*)::int FROM products p WHERE p.seller_id = u.id) AS listings_count,
       (SELECT COUNT(*)::int FROM orders o WHERE o.seller_id = u.id OR o.customer_id = u.id) AS sales_and_rentals_count
     FROM users u
     WHERE LOWER(u.email) = LOWER($1) OR u.phone = $2 OR u.phone = $1
     LIMIT 1`,
    [rawIdentifier, normalizedPhone]
  );

  const user = res.rows[0];
  if (!user || !user.password_hash) {
    return NextResponse.json(
      { error: "Invalid email/phone or password." },
      { status: 401 }
    );
  }

  if (user.status === "suspended") {
    return NextResponse.json(
      { error: "Your account is currently suspended." },
      { status: 403 }
    );
  }

  const valid = await bcrypt.compare(password, user.password_hash);
  if (!valid) {
    return NextResponse.json(
      { error: "Invalid email/phone or password." },
      { status: 401 }
    );
  }

  const tokens = issueUserTokens({ id: user.id, email: user.email });
  const userAgent = (req.headers.get("user-agent") || "Unknown device").slice(0, 120);
  const ip = (req.headers.get("x-forwarded-for") || "").split(",")[0]?.trim() || "";
  const isNewDevice = !user.last_login_ua || user.last_login_ua !== userAgent;

  await dbQuery(
    `UPDATE users SET last_login_at = NOW(), last_login_ua = $2, last_login_ip = $3 WHERE id = $1`,
    [user.id, userAgent, ip || null]
  ).catch(() => {});

  const hourBucket = Math.floor(Date.now() / (1000 * 60 * 60));
  if (isNewDevice) {
    void dispatchUserNotification({
      userId: user.id,
      type: "account_login",
      category: "system",
      priority: "high",
      title: "Login from New Device Detected",
      body: `Signed in from ${userAgent.split("(")[0]?.trim() || "a new device"}. Review Account Security if this wasn't you.`,
      deepLink: "/settings/security",
      eventKey: `login_${user.id}_${hourBucket}`,
    });
  }
  const response = NextResponse.json({
    data: {
      ...tokens,
      user: serializeMarketplaceUser(user),
    },
  });
  return setUserSessionCookie(response, tokens.accessToken);
}
