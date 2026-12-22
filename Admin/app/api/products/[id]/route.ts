import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getOrLoadCached, invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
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
  const { value: product, hit } = await getOrLoadCached(`product:${id}`, 20_000, async () => {
    const res = await dbQuery(
      `SELECT ${PRODUCT_PUBLIC_SELECT}
       FROM products p
       JOIN categories c ON c.id = p.category_id
       JOIN users u ON u.id = p.seller_id
       WHERE p.id = $1
       LIMIT 1`,
      [id]
    );
    return res.rows[0] ?? null;
  });

  if (!product) {
    return withCors(
      req,
      NextResponse.json({ error: "Product not found." }, { status: 404 })
    );
  }
  const res = NextResponse.json({ data: product });
  res.headers.set("Cache-Control", "public, max-age=15, stale-while-revalidate=60");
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
  const { id } = await context.params;
  const raw = await req.json().catch(() => null);
  const validated = validateProductMutation({
    ...(raw && typeof raw === "object" ? raw : {}),
    price: raw?.price ?? raw?.priceEtb,
  });

  if (!validated.ok) {
    return NextResponse.json({ error: validated.error }, { status: 400 });
  }

  const d = validated.data;
  const upd = await dbQuery(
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
       condition = $15,
       quantity = $16,
       sizes = $17::jsonb,
       colors = $18::jsonb,
       images = CASE WHEN jsonb_array_length($19::jsonb) > 0 THEN $19::jsonb ELSE images END,
       thumbnail_url = COALESCE($20, thumbnail_url),
       updated_at = NOW()
     WHERE id = $21
     RETURNING id`,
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
      d.condition,
      d.quantity,
      JSON.stringify(d.sizes),
      JSON.stringify(d.colors),
      JSON.stringify(d.images),
      d.images[0] ?? null,
      id,
    ]
  );

  if (!upd.rows[0]) {
    return NextResponse.json({ error: "Product not found." }, { status: 404 });
  }

  const fresh = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [id]
  );
  invalidateAllPublicMarketplaceCache();
  return NextResponse.json({ data: fresh.rows[0] });
}

export async function DELETE(
  _req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const { id } = await context.params;
  await dbQuery(`DELETE FROM products WHERE id = $1`, [id]);
  invalidateAllPublicMarketplaceCache();
  return NextResponse.json({ data: { deleted: true } });
}
