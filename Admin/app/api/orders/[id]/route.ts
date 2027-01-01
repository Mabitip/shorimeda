import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const { id } = await context.params;

  const res = await dbQuery(
    `SELECT
       o.id,
       o.order_number AS "orderNumber",
       o.product_id AS "productId",
       o.product_title AS "productTitle",
       p.thumbnail_url AS "productImage",
       o.quantity,
       o.total_price_etb::float AS "totalAmount",
       o.order_status AS status,
       s.full_name AS "sellerName",
       o.shipping_address AS "shippingAddress",
       o.payment_method AS "paymentMethod",
       o.history AS "trackingSteps",
       o.created_at AS "createdAt"
     FROM orders o
     LEFT JOIN products p ON p.id = o.product_id
     LEFT JOIN users s ON s.id = o.seller_id
     WHERE o.id = $1 AND (o.customer_id = $2 OR o.seller_id = $2)
     LIMIT 1`,
    [id, user.id]
  );

  if (!res.rows[0]) {
    return NextResponse.json({ error: "Order not found." }, { status: 404 });
  }
  return withCors(req, NextResponse.json({ data: res.rows[0] }));
}
