import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { PRODUCT_CARD_SELECT } from "@/lib/db/product-sql";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  try {
    const page = Math.max(1, Number(req.nextUrl.searchParams.get("page") || 1));
    const limit = Math.min(50, Math.max(1, Number(req.nextUrl.searchParams.get("limit") || 14)));
    const offset = (page - 1) * limit;

    const listRes = await dbQuery<Record<string, unknown> & { _totalCount: number }>(
      `SELECT ${PRODUCT_CARD_SELECT}, COUNT(*) OVER()::int AS "_totalCount"
       FROM user_wishlists w
       JOIN products p ON p.id = w.product_id
       JOIN categories c ON c.id = p.category_id
       JOIN users u ON u.id = p.seller_id
       WHERE w.user_id = $1
       ORDER BY w.created_at DESC
       LIMIT $2 OFFSET $3`,
      [user.id, limit, offset]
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
  } catch (err) {
    console.error("[GET /api/wishlist]", err);
    return withCors(
      req,
      NextResponse.json({ code: "SERVER_ERROR", error: "Failed to load wishlist." }, { status: 500 })
    );
  }
}
