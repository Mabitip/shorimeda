import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, getPool, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { getOrLoadCached, invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { getUserPostingAllowance } from "@/lib/listings/posting-policy";
import {
  dispatchUserNotification,
  notifyInterestedUsersForProduct,
} from "@/lib/notifications/notification-service";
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
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }

  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json(
        { code: "UNAUTHORIZED", error: "Authentication required to post products." },
        { status: 401 }
      )
    );
  }

  const raw = await req.json().catch(() => null);
  const validated = validateProductMutation({
    ...(raw && typeof raw === "object" ? raw : {}),
    price: raw?.price ?? raw?.priceEtb,
    region: raw?.region ?? raw?.locationDetails?.region ?? null,
    city: raw?.city ?? raw?.locationDetails?.city ?? null,
    subCity: raw?.subCity ?? raw?.locationDetails?.subCity ?? null,
    location:
      raw?.location ??
      raw?.locationDetails?.displayLocation ??
      raw?.locationDetails?.city,
  });

  if (!validated.ok) {
    return withCors(req, NextResponse.json({ error: validated.error }, { status: 400 }));
  }

  const d = validated.data;
  const sellerId = user.id;
  const idempotencyKey =
    req.headers.get("idempotency-key")?.trim() ||
    (typeof raw?.idempotencyKey === "string" ? raw.idempotencyKey.trim() : "") ||
    null;
  const confirmWalletDeduction = Boolean(raw?.confirmWalletDeduction);
  const requestedStatus = raw?.status === "draft" ? "draft" : null;

  // Resolve valid category ID (matches canonical categories or falls back safely)
  const catRes = await dbQuery<{ id: string }>(
    `SELECT id FROM categories
     WHERE id = $1 OR LOWER(slug) = LOWER($1) OR LOWER(name) = LOWER($1)
     LIMIT 1`,
    [d.categoryId]
  );
  let resolvedCategoryId = catRes.rows[0]?.id;
  if (!resolvedCategoryId) {
    const fallbackCat = await dbQuery<{ id: string }>(
      `SELECT id FROM categories WHERE is_active = TRUE ORDER BY sort_order ASC LIMIT 1`
    );
    resolvedCategoryId = fallbackCat.rows[0]?.id;
  }
  if (!resolvedCategoryId) {
    return withCors(
      req,
      NextResponse.json({ error: "No active category configured." }, { status: 400 })
    );
  }

  // Users can publish directly without moderator approval unless explicitly enabled in system_settings
  const settingsRes = await dbQuery<{ marketplace: { requireProductApproval?: boolean } }>(
    `SELECT marketplace FROM system_settings WHERE id = 'default' LIMIT 1`
  );
  const requiresApproval = settingsRes.rows[0]?.marketplace?.requireProductApproval === true;
  const initialStatus = requestedStatus ?? (requiresApproval ? "pending" : "active");

  const client = await getPool().connect();
  let createdProductId = "";
  let feeDeducted = 0;

  try {
    await client.query("BEGIN");

    if (idempotencyKey) {
      const dup = await client.query<{ id: string }>(
        `SELECT id FROM products WHERE seller_id = $1 AND idempotency_key = $2 LIMIT 1`,
        [sellerId, idempotencyKey]
      );
      if (dup.rows[0]) {
        await client.query("COMMIT");
        const existing = await dbQuery(
          `SELECT ${PRODUCT_PUBLIC_SELECT}
           FROM products p
           JOIN categories c ON c.id = p.category_id
           JOIN users u ON u.id = p.seller_id
           WHERE p.id = $1 LIMIT 1`,
          [dup.rows[0].id]
        );
        return withCors(req, NextResponse.json({ data: existing.rows[0] }, { status: 200 }));
      }
    }

    // Lock user row to prevent concurrent free-post or wallet-balance race conditions
    await client.query(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, [sellerId]);
    const allowance = await getUserPostingAllowance(sellerId, client);

    if (requestedStatus !== "draft" && allowance.remainingFreeToday <= 0) {
      feeDeducted = allowance.paidPostFeeEtb;
      if (!confirmWalletDeduction) {
        await client.query("ROLLBACK");
        return withCors(
          req,
          NextResponse.json(
            {
              code: "WALLET_CONFIRMATION_REQUIRED",
              error: `Daily free posts (0/${allowance.dailyFreeLimit}) used. Confirm wallet deduction of ${feeDeducted} ETB to publish.`,
            },
            { status: 400 }
          )
        );
      }

      if (allowance.walletBalanceEtb < feeDeducted) {
        await client.query("ROLLBACK");
        void dispatchUserNotification({
          userId: sellerId,
          type: "insufficient_balance_listing",
          category: "wallet",
          priority: "high",
          title: "Top up needed to publish listing",
          body: `You need ${feeDeducted} ETB to publish "${d.title}". Your balance is ${allowance.walletBalanceEtb} ETB.`,
          deepLink: "/wallet/top-up",
          eventKey: `insuff_bal_${sellerId}_${Math.floor(Date.now() / (10 * 60 * 1000))}`,
        });
        return withCors(
          req,
          NextResponse.json(
            {
              code: "INSUFFICIENT_BALANCE",
              error: `Insufficient wallet balance (${allowance.walletBalanceEtb} ETB) for ${feeDeducted} ETB posting fee.`,
            },
            { status: 402 }
          )
        );
      }

      await client.query(
        `UPDATE users SET wallet_balance_etb = wallet_balance_etb - $2 WHERE id = $1`,
        [sellerId, feeDeducted]
      );
      await client.query(
        `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, description, idempotency_key)
         VALUES ($1, $2, 'post_deduction', $3, 'successful', $4, $5)`,
        [
          `wtx-${crypto.randomUUID().slice(0, 8)}`,
          sellerId,
          feeDeducted,
          `Additional listing posting fee: ${d.title}`,
          idempotencyKey ? `post_${idempotencyKey}` : null,
        ]
      );
    }

    createdProductId = `prd-${crypto.randomUUID().slice(0, 8)}`;
    await client.query(
      `INSERT INTO products (
         id, title, description, price_etb, currency, listing_type, rent_period,
         security_deposit, minimum_rental_duration, maximum_rental_duration, rental_terms,
         delivery_options, availability_status, category_id, seller_id,
         location, region, city, sub_city, condition, quantity, sizes, colors,
         brand, material, target_audience, product_type, seller_phone,
         images, thumbnail_url, status, idempotency_key
       ) VALUES (
         $1, $2, $3, $4, $5, $6, $7,
         $8, $9, $10, $11,
         $12, $13, $14, $15,
         $16, $17, $18, $19, $20, $21, $22::jsonb, $23::jsonb,
         $24, $25, $26, $27, $28,
         $29::jsonb, $30, $31, $32
       )`,
      [
        createdProductId,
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
        resolvedCategoryId,
        sellerId,
        d.location,
        d.region,
        d.city,
        d.subCity,
        d.condition,
        d.quantity,
        JSON.stringify(d.sizes),
        JSON.stringify(d.colors),
        d.brand,
        d.material,
        d.targetAudience,
        d.productType,
        d.sellerPhone,
        JSON.stringify(d.images),
        d.images[0] ?? null,
        initialStatus,
        idempotencyKey,
      ]
    );

    await client.query("COMMIT");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    console.error("[POST /api/products]", err);
    return withCors(
      req,
      NextResponse.json({ error: "Failed to publish product." }, { status: 500 })
    );
  } finally {
    client.release();
  }

  const created = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [createdProductId]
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
    targetId: createdProductId,
    deepLink: "/my-products",
    eventKey: `prod_create_${createdProductId}`,
  });

  if (feeDeducted > 0) {
    void dispatchUserNotification({
      userId: sellerId,
      type: "posting_fee_deducted",
      category: "wallet",
      title: "Posting fee deducted",
      body: `${feeDeducted} ETB was deducted from your wallet for publishing "${d.title}".`,
      targetType: "product",
      targetId: createdProductId,
      deepLink: "/wallet",
      eventKey: `prod_fee_${createdProductId}`,
    });
  }

  if (initialStatus === "active") {
    void notifyInterestedUsersForProduct({
      productId: createdProductId,
      sellerId,
      categoryId: resolvedCategoryId,
      title: d.title,
      listingType: d.listingType,
      imageUrl: d.images[0] ?? null,
    });
  }

  invalidateAllPublicMarketplaceCache();
  return withCors(
    req,
    NextResponse.json({ data: created.rows[0] }, { status: 201 })
  );
}
