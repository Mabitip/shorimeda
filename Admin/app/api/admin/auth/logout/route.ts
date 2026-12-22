import { NextRequest, NextResponse } from "next/server";
import {
  clearAdminSessionCookies,
  getAdminSession,
  verifyCsrfOrigin,
} from "@/lib/auth/session";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";

export async function POST(req: NextRequest) {
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }

  const session = await getAdminSession();
  if (session?.token) {
    await proxyBackendRequest("/api/admin/auth/logout", {
      method: "POST",
      token: session.token,
    });
  }

  await clearAdminSessionCookies();
  return NextResponse.json({ data: { success: true } });
}
