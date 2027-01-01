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

  const res = await dbQuery(
    `SELECT ${PRODUCT_CARD_SELECT}
     FROM user_recently_viewed rv
     JOIN products p ON p.id = rv.product_id
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE rv.user_id = $1 AND p.status = 'active'
     ORDER BY rv.viewed_at DESC
     LIMIT 30`,
    [user.id]
  );

  return withCors(req, NextResponse.json({ items: res.rows }));
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const productId = String(body?.productId ?? "").trim();
  if (!productId) {
    return NextResponse.json({ error: "productId is required." }, { status: 400 });
  }

  await dbQuery(
    `INSERT INTO user_recently_viewed (user_id, product_id, viewed_at)
     VALUES ($1, $2, NOW())
     ON CONFLICT (user_id, product_id) DO UPDATE SET viewed_at = NOW()`,
    [user.id, productId]
  );

  return withCors(req, NextResponse.json({ data: { recorded: true } }));
}
