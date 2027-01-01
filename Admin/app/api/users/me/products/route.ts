import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { PRODUCT_PUBLIC_SELECT } from "@/lib/db/product-sql";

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
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Authentication required." }, { status: 401 })
    );
  }

  const sp = req.nextUrl.searchParams;
  const page = Math.max(1, Number(sp.get("page") || 1));
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 14)));
  const offset = (page - 1) * limit;
  const status = (sp.get("status") || "").trim().toLowerCase();

  const conds: string[] = [`p.seller_id = $1`];
  const vals: unknown[] = [user.id];
  if (status && status !== "all") {
    vals.push(status);
    conds.push(`LOWER(p.status) = $${vals.length}`);
  }
  const where = `WHERE ${conds.join(" AND ")}`;

  const listRes = await dbQuery<Record<string, unknown> & { _totalCount: number }>(
    `SELECT ${PRODUCT_PUBLIC_SELECT}, COUNT(*) OVER()::int AS "_totalCount"
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     ${where}
     ORDER BY p.created_at DESC
     LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
    [...vals, limit, offset]
  );

  const total = listRes.rows[0] ? Number(listRes.rows[0]._totalCount ?? listRes.rows.length) : 0;
  const items = listRes.rows.map(({ _totalCount, ...rest }) => rest);

  return withCors(
    req,
    NextResponse.json({
      items,
      page,
      limit,
      total,
      hasMore: page * limit < total,
    })
  );
}
