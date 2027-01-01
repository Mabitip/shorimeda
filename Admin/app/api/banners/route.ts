import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }
  try {
    const res = await dbQuery<{ banners: unknown[] }>(
      `SELECT banners FROM cms_content WHERE id = 'default' LIMIT 1`
    );
    return withCors(
      req,
      NextResponse.json({ banners: res.rows[0]?.banners ?? [] })
    );
  } catch (err) {
    console.error("[GET /api/banners]", err);
    return withCors(
      req,
      NextResponse.json({ code: "SERVER_ERROR", error: "Failed to load banners." }, { status: 500 })
    );
  }
}
