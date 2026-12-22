import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const q = (req.nextUrl.searchParams.get("q") || "").trim();
  if (!q) {
    return NextResponse.json({ suggestions: [] });
  }
  const res = await dbQuery<{ title: string }>(
    `SELECT DISTINCT title FROM products
     WHERE status = 'active' AND title ILIKE $1
     ORDER BY title ASC
     LIMIT 8`,
    [`%${q}%`]
  );
  return NextResponse.json({ suggestions: res.rows.map((r) => r.title) });
}
