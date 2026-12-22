import { NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";

export async function GET() {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const res = await dbQuery(
    `SELECT id, name, level, parent_id AS "parentId"
     FROM locations
     WHERE is_active = TRUE
     ORDER BY level ASC, name ASC`
  );
  return NextResponse.json({ regions: res.rows, items: res.rows });
}
