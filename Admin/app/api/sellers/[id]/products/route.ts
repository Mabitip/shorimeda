import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { normalizeListingTypeParam, PRODUCT_PUBLIC_SELECT } from "@/lib/db/product-sql";

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const { id } = await context.params;
  const sp = req.nextUrl.searchParams;
  const page = Math.max(1, Number(sp.get("page") || 1));
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 14)));
  const offset = (page - 1) * limit;
  const lt = normalizeListingTypeParam(sp.get("listingType"));

  const conds = [`p.seller_id = $1`, `p.status = 'active'`];
  const vals: unknown[] = [id];
  if (lt) {
    vals.push(lt);
    conds.push(`LOWER(p.listing_type) = $${vals.length}`);
  }
  const where = `WHERE ${conds.join(" AND ")}`;

  const countRes = await dbQuery<{ total: number }>(
    `SELECT COUNT(*)::int AS total FROM products p ${where}`,
    vals
  );

  const listRes = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     ${where}
     ORDER BY p.created_at DESC
     LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
    [...vals, limit, offset]
  );

  const total = countRes.rows[0]?.total ?? 0;
  return NextResponse.json({
    items: listRes.rows,
    page,
    limit,
    total,
    hasMore: page * limit < total,
  });
}
