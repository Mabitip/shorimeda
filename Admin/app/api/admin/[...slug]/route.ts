import { NextRequest, NextResponse } from "next/server";
import {
  getClientIp,
  requireAdminSession,
  verifyCsrfOrigin,
} from "@/lib/auth/session";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { handleDatabaseAdminRequest } from "@/lib/db/admin-handlers";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";
import type { AdminPermission } from "@/types/admin";

const RESOURCE_READ_PERMISSIONS: Record<string, AdminPermission> = {
  users: "users:read",
  products: "products:read",
  approvals: "products:approve",
  categories: "categories:read",
  orders: "orders:read",
  wallets: "wallets:read",
  payments: "payments:read",
  "posting-fees": "posting_fees:read",
  locations: "locations:read",
  reports: "reports:read",
  messaging: "reports:read",
  notifications: "notifications:read",
  content: "content:read",
  advertisements: "content:read",
  administrators: "admins:read",
  "audit-logs": "audit_logs:read",
  settings: "settings:read",
  uploads: "products:write",
};

const RESOURCE_WRITE_PERMISSIONS: Record<string, AdminPermission> = {
  users: "users:write",
  products: "products:write",
  approvals: "products:approve",
  categories: "categories:write",
  orders: "orders:write",
  wallets: "wallets:adjust",
  payments: "payments:investigate",
  "posting-fees": "posting_fees:write",
  locations: "locations:write",
  reports: "reports:moderate",
  messaging: "reports:moderate",
  notifications: "notifications:send",
  content: "content:write",
  advertisements: "content:write",
  administrators: "admins:write",
  settings: "settings:write",
  uploads: "products:write",
};

function resolvePermission(
  resource: string,
  method: string,
  slug: string[]
): AdminPermission | null {
  if (method === "GET" || method === "HEAD") {
    return RESOURCE_READ_PERMISSIONS[resource] ?? null;
  }
  if (method === "DELETE" && resource === "users") {
    return "users:delete";
  }
  if (method === "DELETE" && resource === "products") {
    return "products:delete";
  }
  if (resource === "wallets" && slug.includes("adjust")) {
    return "wallets:adjust";
  }
  return RESOURCE_WRITE_PERMISSIONS[resource] ?? null;
}

function mapBackendPath(slug: string[]): string {
  if (slug[0] === "uploads") {
    return `/api/${slug.join("/")}`;
  }
  return `/api/admin/${slug.join("/")}`;
}

async function handleProxy(
  req: NextRequest,
  context: { params: Promise<{ slug: string[] }> }
) {
  const method = req.method.toUpperCase();
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }

  const { slug } = await context.params;
  if (!slug || slug.length === 0) {
    return NextResponse.json({ error: "Missing resource path." }, { status: 400 });
  }

  const resource = slug[0];
  const requiredPermission = resolvePermission(resource, method, slug);
  if (!requiredPermission) {
    return NextResponse.json(
      { error: `Resource '${resource}' is not permitted.` },
      { status: 403 }
    );
  }

  const { session, errorStatus, errorMessage } =
    await requireAdminSession(requiredPermission);
  if (!session) {
    return NextResponse.json(
      { error: errorMessage },
      { status: errorStatus ?? 401 }
    );
  }

  const contentType = req.headers.get("content-type") ?? "";
  let body: Record<string, unknown> | undefined;
  let formData: FormData | undefined;
  let isFormData = false;

  if (method !== "GET" && method !== "HEAD") {
    if (contentType.includes("multipart/form-data")) {
      isFormData = true;
      formData = await req.formData();
    } else if (contentType.includes("application/json")) {
      body = (await req.json().catch(() => undefined)) as
        | Record<string, unknown>
        | undefined;
    }
  }

  if (isDatabaseConfigured()) {
    try {
      const result = await handleDatabaseAdminRequest({
        slug,
        method,
        searchParams: req.nextUrl.searchParams,
        body,
        formData,
        admin: session.user,
        ipAddress: getClientIp(req),
      });
      if (result.status >= 400) {
        return NextResponse.json(
          { error: result.error ?? "Database request failed." },
          { status: result.status }
        );
      }
      if (
        method !== "GET" &&
        method !== "HEAD" &&
        ["products", "approvals", "categories", "advertisements", "content"].includes(resource)
      ) {
        invalidateAllPublicMarketplaceCache();
      }
      return NextResponse.json({ data: result.data }, { status: result.status });
    } catch (err) {
      return NextResponse.json(
        {
          error:
            err instanceof Error ? err.message : "Database operation failed.",
        },
        { status: 500 }
      );
    }
  }

  const backendPath = mapBackendPath(slug);
  const res = await proxyBackendRequest(backendPath, {
    method,
    token: session.token,
    body,
    isFormData,
    formData,
    searchParams: req.nextUrl.searchParams,
  });

  if (!res.ok) {
    return NextResponse.json(
      {
        error: res.error,
        endpointMissing: res.endpointMissing,
      },
      { status: res.status }
    );
  }

  return NextResponse.json({ data: res.data });
}

export const GET = handleProxy;
export const POST = handleProxy;
export const PATCH = handleProxy;
export const PUT = handleProxy;
export const DELETE = handleProxy;
