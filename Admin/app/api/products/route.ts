import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getOrLoadCached, invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";
import {
  normalizeListingTypeParam,
  PRODUCT_CARD_SELECT,
  PRODUCT_PUBLIC_SELECT,
  validateProductMutation,
} from "@/lib/db/product-sql";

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

  const sp = req.nextUrl.searchParams;
  const page = Math.max(1, Number(sp.get("page") || 1));
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 14)));
  const offset = (page - 1) * limit;
  const category = sp.get("category") || "";
  const occasion = sp.get("occasion") || "";
  const region = sp.get("region") || "";
  const location = (sp.get("location") || "").trim();
  const listingType = normalizeListingTypeParam(sp.get("listingType"));
  const availability = (sp.get("availability") || sp.get("availabilityStatus") || "").trim();
  const q = (sp.get("q") || sp.get("query") || sp.get("search") || "").trim();
  const minPrice = sp.get("minPrice");
  const maxPrice = sp.get("maxPrice");
  const sort = sp.get("sort") || "newest";

  const conds: string[] = [`p.status = 'active'`];
  const vals: unknown[] = [];

  if (listingType) {
    vals.push(listingType);
    conds.push(`LOWER(p.listing_type) = $${vals.length}`);
  }
  if (availability) {
    vals.push(availability.toLowerCase());
    conds.push(`LOWER(p.availability_status) = $${vals.length}`);
  }
  if (category) {
    vals.push(category);
    conds.push(`(p.category_id = $${vals.length} OR LOWER(c.name) = LOWER($${vals.length}))`);
  }
  if (occasion && occasion !== "All") {
    vals.push(occasion);
    conds.push(`p.occasion = $${vals.length}`);
  }
  if (region) {
    vals.push(region);
    conds.push(`p.region = $${vals.length}`);
  }
  if (location && location.toLowerCase() !== "all") {
    vals.push(`%${location}%`);
    conds.push(`(p.location ILIKE $${vals.length} OR COALESCE(p.city, '') ILIKE $${vals.length} OR COALESCE(p.region, '') ILIKE $${vals.length})`);
  }
  if (minPrice) {
    vals.push(Number(minPrice));
    conds.push(`p.price_etb >= $${vals.length}`);
  }
  if (maxPrice) {
    vals.push(Number(maxPrice));
    conds.push(`p.price_etb <= $${vals.length}`);
  }
  if (q) {
    vals.push(`%${q}%`);
    conds.push(
      `(p.title ILIKE $${vals.length} OR c.name ILIKE $${vals.length} OR p.location ILIKE $${vals.length} OR u.full_name ILIKE $${vals.length})`
    );
  }

  const orderBy =
    sort === "price_asc"
      ? "p.price_etb ASC"
      : sort === "price_desc"
        ? "p.price_etb DESC"
        : sort === "popular"
          ? "p.review_count DESC"
          : "p.created_at DESC";

  const where = `WHERE ${conds.join(" AND ")}`;
  const cacheKey = `products:${sp.toString()}`;

  const { value, hit } = await getOrLoadCached(cacheKey, 20_000, async () => {
    const listRes = await dbQuery<Record<string, unknown> & { _totalCount: number }>(
      `SELECT ${PRODUCT_CARD_SELECT}, COUNT(*) OVER()::int AS "_totalCount"
       FROM products p
       JOIN categories c ON c.id = p.category_id
       JOIN users u ON u.id = p.seller_id
       ${where}
       ORDER BY ${orderBy}
       LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
      [...vals, limit, offset]
    );

    const total =
      listRes.rows.length > 0
        ? Number(listRes.rows[0]._totalCount ?? listRes.rows.length)
        : 0;
    const items = listRes.rows.map(({ _totalCount, ...rest }) => rest);
    return {
      items,
      page,
      limit,
      total,
      hasMore: page * limit < total,
    };
  });

  const res = NextResponse.json(value);
  res.headers.set("Cache-Control", "public, max-age=15, stale-while-revalidate=60");
  res.headers.set("X-Cache", hit ? "HIT" : "MISS");
  return withCors(req, res);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const raw = await req.json().catch(() => null);
  const validated = validateProductMutation({
    ...(raw && typeof raw === "object" ? raw : {}),
    price: raw?.price ?? raw?.priceEtb,
    location:
      raw?.location ??
      raw?.locationDetails?.displayLocation ??
      raw?.locationDetails?.city,
  });

  if (!validated.ok) {
    return NextResponse.json({ error: validated.error }, { status: 400 });
  }

  const d = validated.data;
  const sellerRes = await dbQuery<{ id: string }>(
    `SELECT id FROM users WHERE status = 'active' ORDER BY created_at ASC LIMIT 1`
  );
  const sellerId = String(raw?.sellerId || raw?.userId || sellerRes.rows[0]?.id || "");
  if (!sellerId) {
    return NextResponse.json(
      { error: "Seller account is required to publish products." },
      { status: 400 }
    );
  }

  // Respect system approval policy when creating new user listings
  const settingsRes = await dbQuery<{ marketplace: { requireProductApproval?: boolean } }>(
    `SELECT marketplace FROM system_settings WHERE id = 'default' LIMIT 1`
  );
  const requiresApproval = settingsRes.rows[0]?.marketplace?.requireProductApproval ?? true;
  const initialStatus = requiresApproval ? "pending" : "active";

  const id = `prd-${crypto.randomUUID().slice(0, 8)}`;
  await dbQuery(
    `INSERT INTO products (
       id, title, description, price_etb, currency, listing_type, rent_period,
       security_deposit, minimum_rental_duration, maximum_rental_duration, rental_terms,
       delivery_options, availability_status, category_id, seller_id,
       location, region, city, sub_city, condition, quantity, sizes, colors,
       images, thumbnail_url, status
     ) VALUES (
       $1, $2, $3, $4, $5, $6, $7,
       $8, $9, $10, $11,
       $12, $13, $14, $15,
       $16, $17, $18, $19, $20, $21, $22::jsonb, $23::jsonb,
       $24::jsonb, $25, $26
     )`,
    [
      id,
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
      sellerId,
      d.location,
      d.region,
      d.city,
      d.subCity,
      d.condition,
      d.quantity,
      JSON.stringify(d.sizes),
      JSON.stringify(d.colors),
      JSON.stringify(d.images),
      d.images[0] ?? null,
      initialStatus,
    ]
  );

  const created = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [id]
  );

  void dispatchUserNotification({
    userId: sellerId,
    type: initialStatus === "active" ? "product_published" : "product_submitted",
    category: "products",
    title:
      initialStatus === "active"
        ? "Listing published on Shiromeda"
        : "Listing submitted for review",
    body:
      initialStatus === "active"
        ? `"${d.title}" is now live in the marketplace.`
        : `"${d.title}" was submitted and is awaiting moderation approval.`,
    targetType: "product",
    targetId: id,
    deepLink: "/my-products",
    eventKey: `prod_create_${id}`,
  });

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: created.rows[0] }, { status: 201 }));
}
