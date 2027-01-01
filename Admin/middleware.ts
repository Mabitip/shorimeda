import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";

/**
 * Enables CORS for Flutter Web (Chrome) and mobile API clients while keeping
 * `/api/admin/*` protected against untrusted cross-origin browser calls.
 */
export function middleware(req: NextRequest) {
  const { pathname } = req.nextUrl;

  if (pathname.startsWith("/api/admin/")) {
    return NextResponse.next();
  }

  if (req.method === "OPTIONS") {
    return corsPreflight(req);
  }

  return withCors(req, NextResponse.next());
}

export const config = {
  matcher: [
    "/api/:path*",
    "/uploads/:path*",
    "/images/:path*",
    "/assets/:path*",
    "/logos/:path*",
  ],
};
