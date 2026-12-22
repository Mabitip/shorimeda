import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { PRODUCT_PUBLIC_SELECT } from "@/lib/db/product-sql";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function PATCH(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const { id } = await context.params;
  const body = await req.json().catch(() => ({}));
  const status = body?.status ? String(body.status) : null;
  const availability = body?.availabilityStatus ? String(body.availabilityStatus) : null;

  await dbQuery(
    `UPDATE products SET
       status = COALESCE($1, status),
       availability_status = COALESCE($2, availability_status),
       updated_at = NOW()
     WHERE id = $3`,
    [status, availability, id]
  );

  const fresh = await dbQuery<Record<string, unknown>>(
    `SELECT ${PRODUCT_PUBLIC_SELECT}, p.seller_id AS "sellerId"
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [id]
  );

  const item = fresh.rows[0];
  if (!item) {
    return NextResponse.json({ error: "Product not found." }, { status: 404 });
  }

  if (item.sellerId && (status || availability)) {
    const titleStr = String(item.title ?? "Your product");
    const isSold = status === "sold";
    const isRestored = status === "active" || availability === "available";
    void dispatchUserNotification({
      userId: String(item.sellerId),
      type: isSold
        ? "product_sold"
        : isRestored
          ? "product_restored"
          : "product_status",
      category: "products",
      title: isSold
        ? "Product marked as Sold Out"
        : isRestored
          ? "Product availability restored"
          : "Listing status updated",
      body: isSold
        ? `"${titleStr}" has been marked as Sold Out.`
        : `"${titleStr}" status updated (${status ?? availability}).`,
      targetType: "product",
      targetId: id,
      deepLink: "/my-products",
    });
  }

  invalidateAllPublicMarketplaceCache();
  return NextResponse.json({ data: item });
}
