import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { PRODUCT_PUBLIC_SELECT } from "@/lib/db/product-sql";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Authentication required." }, { status: 401 });
  }
  const { id } = await context.params;

  const upd = await dbQuery<{ id: string; title: string }>(
    `UPDATE products
     SET status = 'sold', availability_status = 'unavailable', updated_at = NOW()
     WHERE id = $1 AND seller_id = $2
     RETURNING id, title`,
    [id, user.id]
  );
  if (!upd.rows[0]) {
    return NextResponse.json({ error: "Product not found or forbidden." }, { status: 404 });
  }

  const fresh = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [id]
  );

  void dispatchUserNotification({
    userId: user.id,
    type: "product_sold",
    category: "products",
    title: "Product marked as Sold Out",
    body: `"${upd.rows[0].title}" has been marked as Sold Out.`,
    targetType: "product",
    targetId: id,
    deepLink: "/my-products",
  });

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: fresh.rows[0] }));
}
