import { NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";

export async function GET() {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const res = await dbQuery(`
    SELECT
      u.id,
      u.full_name AS "fullName",
      u.username,
      u.location,
      u.is_verified AS "isVerified",
      COALESCE(AVG(p.rating), 4.8)::float AS rating,
      COUNT(p.id)::int AS "productCount"
    FROM users u
    JOIN products p ON p.seller_id = u.id AND p.status = 'active'
    WHERE u.status = 'active'
    GROUP BY u.id
    ORDER BY "productCount" DESC, rating DESC
    LIMIT 10
  `);
  return NextResponse.json({ creators: res.rows, items: res.rows });
}
