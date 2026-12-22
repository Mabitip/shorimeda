import { NextRequest, NextResponse } from "next/server";
import bcrypt from "bcryptjs";
import { adminLoginSchema } from "@/lib/validation/schemas";
import {
  checkLoginRateLimit,
  getClientIp,
  resetLoginRateLimit,
  setAdminSessionCookies,
  verifyCsrfOrigin,
} from "@/lib/auth/session";
import { signAdminToken } from "@/lib/auth/token";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { recordAdminAuditLog } from "@/lib/db/audit";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";
import { ROLE_DEFAULT_PERMISSIONS } from "@/lib/permissions/rbac";
import type { AdminPermission, AdminRole, AdminUser } from "@/types/admin";

interface DbAdminRow {
  id: string;
  full_name: string;
  email: string;
  password_hash: string;
  role: AdminRole;
  permissions: AdminPermission[];
  status: "active" | "suspended";
  avatar_url: string | null;
  last_login_at: string | null;
  created_at: string;
}

interface BackendLoginPayload {
  token?: string;
  accessToken?: string;
  admin?: Partial<AdminUser> & { id?: string; email?: string; role?: string };
  user?: Partial<AdminUser> & { id?: string; email?: string; role?: string };
}

const VALID_ROLES = new Set<AdminRole>([
  "super_admin",
  "administrator",
  "product_manager",
  "customer_support",
  "finance_manager",
  "content_manager",
]);

export async function POST(req: NextRequest) {
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }

  const clientIp = getClientIp(req);
  const body = await req.json().catch(() => null);
  const parsed = adminLoginSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { error: parsed.error.issues[0]?.message ?? "Invalid login payload." },
      { status: 400 }
    );
  }

  const rateKey = `${clientIp}:${parsed.data.email.toLowerCase()}`;
  const limit = checkLoginRateLimit(rateKey);
  if (!limit.allowed) {
    return NextResponse.json(
      {
        error: `Too many failed login attempts. Try again in ${limit.retryAfterSeconds} seconds.`,
      },
      { status: 429 }
    );
  }

  // Primary: Authenticate directly against Neon PostgreSQL when DATABASE_URL is configured.
  if (isDatabaseConfigured()) {
    const res = await dbQuery<DbAdminRow>(
      `SELECT id, full_name, email, password_hash, role, permissions, status, avatar_url, last_login_at, created_at
       FROM admin_users
       WHERE LOWER(email) = LOWER($1)
       LIMIT 1`,
      [parsed.data.email]
    );

    const row = res.rows[0];
    if (!row) {
      return NextResponse.json(
        { error: "Invalid administrator email or password." },
        { status: 401 }
      );
    }
    if (row.status === "suspended") {
      return NextResponse.json(
        { error: "This administrator account has been suspended." },
        { status: 403 }
      );
    }

    const passwordOk = await bcrypt.compare(
      parsed.data.password,
      row.password_hash
    );
    if (!passwordOk) {
      return NextResponse.json(
        { error: "Invalid administrator email or password." },
        { status: 401 }
      );
    }

    if (!VALID_ROLES.has(row.role)) {
      return NextResponse.json(
        { error: "Account does not hold an authorized Shiromeda admin role." },
        { status: 403 }
      );
    }

    await dbQuery(`UPDATE admin_users SET last_login_at = NOW() WHERE id = $1`, [
      row.id,
    ]);

    const adminUser: AdminUser = {
      id: row.id,
      fullName: row.full_name,
      email: row.email,
      role: row.role,
      permissions:
        Array.isArray(row.permissions) && row.permissions.length > 0
          ? row.permissions
          : ROLE_DEFAULT_PERMISSIONS[row.role],
      status: row.status,
      avatarUrl: row.avatar_url ?? undefined,
      lastLoginAt: new Date().toISOString(),
      createdAt: row.created_at,
    };

    const ttl = parsed.data.rememberSession ? 60 * 60 * 24 * 7 : 60 * 60 * 8;
    const token = signAdminToken(
      { sub: adminUser.id, email: adminUser.email, role: adminUser.role },
      ttl
    );

    resetLoginRateLimit(rateKey);
    await setAdminSessionCookies(token, adminUser, parsed.data.rememberSession);
    await recordAdminAuditLog({
      admin: adminUser,
      action: "admin.login",
      targetType: "admin_user",
      targetId: adminUser.id,
      ipAddress: clientIp,
    });

    return NextResponse.json({ data: { user: adminUser } });
  }

  // Fallback: External Next.js REST API if configured without local DB.
  const backendRes = await proxyBackendRequest<BackendLoginPayload>(
    "/api/admin/auth/login",
    {
      method: "POST",
      body: {
        email: parsed.data.email,
        password: parsed.data.password,
      },
    }
  );

  if (!backendRes.ok || !backendRes.data) {
    return NextResponse.json(
      {
        error:
          backendRes.error ??
          "Invalid admin credentials or backend admin auth endpoint unavailable.",
        endpointMissing: backendRes.endpointMissing,
      },
      { status: backendRes.status === 404 ? 501 : backendRes.status }
    );
  }

  const token = backendRes.data.token || backendRes.data.accessToken;
  const rawAdmin = backendRes.data.admin || backendRes.data.user;
  if (!token || !rawAdmin?.id || !rawAdmin?.email) {
    return NextResponse.json(
      { error: "Backend returned an incomplete admin authentication response." },
      { status: 502 }
    );
  }

  const roleCandidate = String(rawAdmin.role ?? "").toLowerCase() as AdminRole;
  if (!VALID_ROLES.has(roleCandidate)) {
    return NextResponse.json(
      { error: "Account does not hold an authorized Shiromeda admin role." },
      { status: 403 }
    );
  }

  const adminUser: AdminUser = {
    id: String(rawAdmin.id),
    fullName: rawAdmin.fullName || rawAdmin.email,
    email: rawAdmin.email,
    role: roleCandidate,
    permissions:
      Array.isArray(rawAdmin.permissions) && rawAdmin.permissions.length > 0
        ? rawAdmin.permissions
        : ROLE_DEFAULT_PERMISSIONS[roleCandidate],
    status: rawAdmin.status ?? "active",
    avatarUrl: rawAdmin.avatarUrl,
    lastLoginAt: rawAdmin.lastLoginAt,
    createdAt: rawAdmin.createdAt,
  };

  resetLoginRateLimit(rateKey);
  await setAdminSessionCookies(token, adminUser, parsed.data.rememberSession);

  return NextResponse.json({ data: { user: adminUser } });
}
