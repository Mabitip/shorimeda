import { NextResponse } from "next/server";
import {
  clearAdminSessionCookies,
  getAdminSession,
  setAdminSessionCookies,
} from "@/lib/auth/session";
import { verifyAdminToken } from "@/lib/auth/token";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";
import { ROLE_DEFAULT_PERMISSIONS } from "@/lib/permissions/rbac";
import type { AdminPermission, AdminRole, AdminUser } from "@/types/admin";

interface DbAdminRow {
  id: string;
  full_name: string;
  email: string;
  role: AdminRole;
  permissions: AdminPermission[];
  status: "active" | "suspended";
  avatar_url: string | null;
  last_login_at: string | null;
  created_at: string;
}

export async function GET() {
  const session = await getAdminSession();
  if (!session) {
    return NextResponse.json({ error: "Not authenticated." }, { status: 401 });
  }

  if (isDatabaseConfigured()) {
    const verified = verifyAdminToken(session.token);
    if (!verified) {
      await clearAdminSessionCookies();
      return NextResponse.json(
        { error: "Admin session expired or invalid." },
        { status: 401 }
      );
    }

    const res = await dbQuery<DbAdminRow>(
      `SELECT id, full_name, email, role, permissions, status, avatar_url, last_login_at, created_at
       FROM admin_users WHERE id = $1 LIMIT 1`,
      [verified.sub]
    );
    const row = res.rows[0];
    if (!row || row.status !== "active") {
      await clearAdminSessionCookies();
      return NextResponse.json(
        { error: "Admin account disabled or removed." },
        { status: 401 }
      );
    }

    const freshUser: AdminUser = {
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
      lastLoginAt: row.last_login_at ?? undefined,
      createdAt: row.created_at,
    };
    await setAdminSessionCookies(session.token, freshUser, true);
    return NextResponse.json({ data: { user: freshUser } });
  }

  const backendCheck = await proxyBackendRequest<{ user?: AdminUser } | AdminUser>(
    "/api/admin/auth/me",
    { method: "GET", token: session.token }
  );

  if (backendCheck.ok && backendCheck.data) {
    const freshUser =
      "user" in backendCheck.data && backendCheck.data.user
        ? backendCheck.data.user
        : (backendCheck.data as AdminUser);
    if (freshUser?.id && freshUser?.role) {
      await setAdminSessionCookies(session.token, freshUser, true);
      return NextResponse.json({ data: { user: freshUser } });
    }
  }

  if (backendCheck.status === 401 || backendCheck.status === 403) {
    return NextResponse.json(
      { error: "Admin session expired or revoked." },
      { status: 401 }
    );
  }

  return NextResponse.json({ data: { user: session.user } });
}
