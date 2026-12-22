import { cookies, headers } from "next/headers";
import type { NextRequest } from "next/server";
import { hasPermission } from "@/lib/permissions/rbac";
import type { AdminPermission, AdminUser } from "@/types/admin";

export const ADMIN_TOKEN_COOKIE = "shiromeda_admin_token";
export const ADMIN_USER_COOKIE = "shiromeda_admin_user";

interface LoginAttemptRecord {
  count: number;
  resetAt: number;
}

const loginAttempts = new Map<string, LoginAttemptRecord>();
const MAX_LOGIN_ATTEMPTS = 8;
const WINDOW_MS = 15 * 60 * 1000;

/** Simple sliding-window in-memory rate limiter for admin login endpoints. */
export function checkLoginRateLimit(key: string): {
  allowed: boolean;
  retryAfterSeconds: number;
} {
  const now = Date.now();
  const current = loginAttempts.get(key);
  if (!current || current.resetAt <= now) {
    loginAttempts.set(key, { count: 1, resetAt: now + WINDOW_MS });
    return { allowed: true, retryAfterSeconds: 0 };
  }
  if (current.count >= MAX_LOGIN_ATTEMPTS) {
    return {
      allowed: false,
      retryAfterSeconds: Math.max(1, Math.ceil((current.resetAt - now) / 1000)),
    };
  }
  current.count += 1;
  loginAttempts.set(key, current);
  return { allowed: true, retryAfterSeconds: 0 };
}

export function resetLoginRateLimit(key: string): void {
  loginAttempts.delete(key);
}

/** Extracts client IP safely from proxy headers. */
export function getClientIp(req: NextRequest): string {
  const fwd = req.headers.get("x-forwarded-for");
  if (fwd) {
    return fwd.split(",")[0]?.trim() || "unknown";
  }
  return req.headers.get("x-real-ip") ?? "unknown";
}

/** Validates same-origin / CSRF requirements for state-changing BFF requests. */
export function verifyCsrfOrigin(req: NextRequest): boolean {
  const method = req.method.toUpperCase();
  if (method === "GET" || method === "HEAD" || method === "OPTIONS") {
    return true;
  }

  const host = req.headers.get("host");
  const origin = req.headers.get("origin");
  const referer = req.headers.get("referer");

  if (origin) {
    try {
      const originHost = new URL(origin).host;
      if (host && originHost !== host) {
        return false;
      }
    } catch {
      return false;
    }
  } else if (referer) {
    try {
      const refHost = new URL(referer).host;
      if (host && refHost !== host) {
        return false;
      }
    } catch {
      return false;
    }
  }

  // Also check custom CSRF header sent by our browser client when present.
  const csrfHeader = req.headers.get("x-shiromeda-csrf");
  if (csrfHeader && csrfHeader !== "1") {
    return false;
  }
  return true;
}

export interface AdminSessionContext {
  token: string;
  user: AdminUser;
}

/** Reads the current authenticated admin session from HTTP-only cookies. */
export async function getAdminSession(): Promise<AdminSessionContext | null> {
  const cookieStore = await cookies();
  const token = cookieStore.get(ADMIN_TOKEN_COOKIE)?.value;
  const rawUser = cookieStore.get(ADMIN_USER_COOKIE)?.value;
  if (!token || !rawUser) {
    return null;
  }
  try {
    const user = JSON.parse(rawUser) as AdminUser;
    if (!user?.id || !user?.role) {
      return null;
    }
    return { token, user };
  } catch {
    return null;
  }
}

export async function setAdminSessionCookies(
  token: string,
  user: AdminUser,
  rememberMe = true
): Promise<void> {
  const cookieStore = await cookies();
  const hdrs = await headers();
  const proto = hdrs.get("x-forwarded-proto") ?? "http";
  const isSecure = process.env.NODE_ENV === "production" && proto === "https";
  const maxAge = rememberMe ? 60 * 60 * 24 * 7 : 60 * 60 * 8;

  cookieStore.set(ADMIN_TOKEN_COOKIE, token, {
    httpOnly: true,
    sameSite: "lax",
    secure: isSecure,
    path: "/",
    maxAge,
  });

  cookieStore.set(ADMIN_USER_COOKIE, JSON.stringify(user), {
    httpOnly: true,
    sameSite: "lax",
    secure: isSecure,
    path: "/",
    maxAge,
  });
}

export async function clearAdminSessionCookies(): Promise<void> {
  const cookieStore = await cookies();
  cookieStore.delete(ADMIN_TOKEN_COOKIE);
  cookieStore.delete(ADMIN_USER_COOKIE);
}

/** Server-side RBAC check for API routes and Server Components. */
export async function requireAdminSession(
  requiredPermission?: AdminPermission
): Promise<{
  session: AdminSessionContext | null;
  errorStatus?: number;
  errorMessage?: string;
}> {
  const session = await getAdminSession();
  if (!session) {
    return {
      session: null,
      errorStatus: 401,
      errorMessage: "Admin authentication required.",
    };
  }
  if (
    requiredPermission &&
    !hasPermission(session.user.role, session.user.permissions, requiredPermission)
  ) {
    return {
      session: null,
      errorStatus: 403,
      errorMessage: `Insufficient permission (${requiredPermission} required).`,
    };
  }
  return { session };
}
