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
    const placement = sp.get("placement") || undefined;
    const audience = sp.get("audience") || undefined;
    const location = sp.get("location") || undefined;
    const category = sp.get("category") || undefined;
    const limit = sp.get("limit") ? Number(sp.get("limit")) : undefined;

    const result = await queryActiveAdvertisements({
      placement,
      audience,
      location,
      category,
      isGuest: !decoded?.sub,
      limit,
    });

    const res = NextResponse.json({ success: true, data: result });
    res.headers.set("Cache-Control", "public, max-age=15, stale-while-revalidate=60");
    return withCors(req, res);
  } catch (err) {
    console.error("[GET /api/advertisements]", err);
    return withCors(
      req,
      NextResponse.json(
        { success: false, message: "Failed to load advertisements" },
        { status: 500 }
      )
    );
  }
}
