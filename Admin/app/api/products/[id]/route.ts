import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { getOrLoadCached, invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";
import {
  PRODUCT_PUBLIC_SELECT,
  validateProductMutation,
} from "@/lib/db/product-sql";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }
  const { id } = await context.params;
  const requester = await authenticateMarketplaceUser(req).catch(() => null);

  const fetchProduct = async () => {
    const res = await dbQuery<Record<string, unknown> & { seller_id?: string; status?: string }>(
      `SELECT ${PRODUCT_PUBLIC_SELECT}, p.seller_id
       FROM products p
       JOIN categories c ON c.id = p.category_id
       JOIN users u ON u.id = p.seller_id
       WHERE p.id = $1
       LIMIT 1`,
      [id]
    );
    return res.rows[0] ?? null;
  };

  const { value: product, hit } = requester
    ? { value: await fetchProduct(), hit: false }
    : await getOrLoadCached(`product:${id}`, 20_000, fetchProduct);

  if (!product) {
    return withCors(
      req,
      NextResponse.json({ error: "Product not found." }, { status: 404 })
    );
  }

  const isOwner = requester && product.seller_id === requester.id;
  if (product.status !== "active" && !isOwner) {
    // Allow buyers who already started a chat or ordered this item to see basic details unless deleted
    if (product.status === "draft") {
      return withCors(
        req,
        NextResponse.json({ error: "Product not found." }, { status: 404 })
      );
    }
  }

  // Strip internal seller_id alias cleanly
  const { seller_id: _sellerCol, ...cleanProduct } = product;
  const res = NextResponse.json({ data: cleanProduct });
  res.headers.set("Cache-Control", requester ? "no-store" : "public, max-age=15, stale-while-revalidate=60");
  res.headers.set("X-Cache", hit ? "HIT" : "MISS");
  return withCors(req, res);
}

export async function PATCH(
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
  const existing = await dbQuery<{ seller_id: string; location: string; title: string; description: string; price_etb: number; category_id: string; listing_type: string; rent_period: string | null; minimum_rental_duration: string | null }>(
    `SELECT seller_id, location, title, description, price_etb, category_id, listing_type, rent_period, minimum_rental_duration
     FROM products WHERE id = $1 LIMIT 1`,
    [id]
  );
  const current = existing.rows[0];
  if (!current) {
    return NextResponse.json({ error: "Product not found." }, { status: 404 });
  }
  if (current.seller_id !== user.id) {
    return NextResponse.json({ error: "You can only edit your own products." }, { status: 403 });
  }

  const raw = await req.json().catch(() => null);
  const mergedInput = {
    title: raw?.title ?? current.title,
    description: raw?.description ?? current.description,
    categoryId: raw?.categoryId ?? current.category_id,
    listingType: raw?.listingType ?? current.listing_type,
    rentPeriod: raw?.rentPeriod ?? current.rent_period,
    minimumRentalDuration: raw?.minimumRentalDuration ?? current.minimum_rental_duration,
    ...(raw && typeof raw === "object" ? raw : {}),
    price: raw?.price ?? raw?.priceEtb ?? current.price_etb,
    location:
      raw?.location ??
      raw?.locationDetails?.displayLocation ??
      raw?.locationDetails?.city ??
      current.location,
  };

  const validated = validateProductMutation(mergedInput);
  if (!validated.ok) {
    return NextResponse.json({ error: validated.error }, { status: 400 });
  }

  const d = validated.data;
  await dbQuery(
    `UPDATE products SET
       title = $1,
       description = $2,
       price_etb = $3,
       currency = $4,
       listing_type = $5,
       rent_period = $6,
       security_deposit = $7,
       minimum_rental_duration = $8,
       maximum_rental_duration = $9,
       rental_terms = $10,
       delivery_options = $11,
       availability_status = $12,
       category_id = $13,
       location = $14,
       region = COALESCE($15, region),
       city = COALESCE($16, city),
       sub_city = COALESCE($17, sub_city),
       condition = $18,
       quantity = $19,
       sizes = $20::jsonb,
       colors = $21::jsonb,
       brand = COALESCE($22, brand),
       material = COALESCE($23, material),
       images = CASE WHEN jsonb_array_length($24::jsonb) > 0 THEN $24::jsonb ELSE images END,
       thumbnail_url = COALESCE($25, thumbnail_url),
       updated_at = NOW()
     WHERE id = $26 AND seller_id = $27`,
    [
      d.title,
      d.description,
      d.price,
      d.currency,
      d.listingType,
      d.rentPeriod,
      d.securityDeposit,
      d.minimumRentalDuration,
      d.maximumRentalDuration,
      d.rentalTerms,
      d.deliveryOptions,
      d.availabilityStatus,
      d.categoryId,
      d.location,
      raw?.region ?? raw?.locationDetails?.region ?? null,
      raw?.city ?? raw?.locationDetails?.city ?? null,
      raw?.subCity ?? raw?.locationDetails?.subCity ?? null,
      d.condition,
      d.quantity,
      JSON.stringify(d.sizes),
      JSON.stringify(d.colors),
      d.brand,
      d.material,
      JSON.stringify(d.images),
      d.images[0] ?? null,
      id,
      user.id,
    ]
  );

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
    type: "product_updated",
    category: "products",
    title: "Listing updated successfully",
    body: `"${d.title}" changes have been saved.`,
    targetType: "product",
    targetId: id,
    deepLink: `/product/${id}`,
    imageUrl: d.images[0] ?? null,
  });

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: fresh.rows[0] }));
}

export async function DELETE(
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
  const del = await dbQuery<{ id: string; title: string }>(
    `DELETE FROM products WHERE id = $1 AND seller_id = $2 RETURNING id, title`,
    [id, user.id]
  );
  if (!del.rows[0]) {
    return NextResponse.json({ error: "Product not found or forbidden." }, { status: 404 });
  }

  void dispatchUserNotification({
    userId: user.id,
    type: "product_removed",
    category: "products",
    title: "Listing removed",
    body: `"${del.rows[0].title}" has been deleted from your Shiromeda listings.`,
    targetType: "product",
    targetId: id,
    deepLink: "/my-products",
    eventKey: `prod_del_${id}`,
  });

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: { deleted: true } }));
}
