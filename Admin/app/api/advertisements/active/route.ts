import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getBearerTokenFromRequest, verifyUserToken } from "@/lib/auth/user-token";
import { queryActiveAdvertisements } from "@/lib/advertisements/ad-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  try {
    const sp = req.nextUrl.searchParams;
    const token = getBearerTokenFromRequest(req);
    const decoded = token ? verifyUserToken(token, "user_access") : null;

    const result = await queryActiveAdvertisements({
      placement: sp.get("placement") || undefined,
      audience: sp.get("audience") || undefined,
      location: sp.get("location") || undefined,
      category: sp.get("category") || undefined,
      isGuest: !decoded?.sub,
      limit: sp.get("limit") ? Number(sp.get("limit")) : undefined,
    });

    const res = NextResponse.json({ success: true, data: result });
    res.headers.set("Cache-Control", "public, max-age=15, stale-while-revalidate=60");
    return withCors(req, res);
  } catch (err) {
    console.error("[GET /api/advertisements/active]", err);
    return withCors(
      req,
      NextResponse.json(
        { success: false, message: "Failed to fetch active advertisements" },
        { status: 500 }
      )
    );
  }
}
