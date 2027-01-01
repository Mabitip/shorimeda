import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getOrLoadCached } from "@/lib/cache/server-cache";
import { normalizeListingTypeParam, PRODUCT_CARD_SELECT } from "@/lib/db/product-sql";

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

  try {
    const lt = normalizeListingTypeParam(req.nextUrl.searchParams.get("listingType"));
    const cacheKey = `home:${lt ?? "all"}`;

    const { value, hit } = await getOrLoadCached(cacheKey, 25_000, async () => {
      const ltCond = lt ? `AND LOWER(p.listing_type) = $1` : "";
      const ltVals = lt ? [lt] : [];

      const [cmsRes, catsRes, productsRes] = await Promise.all([
        dbQuery<{ banners: unknown[] }>(
          `SELECT banners FROM cms_content WHERE id = 'default' LIMIT 1`
        ),
        dbQuery(`
          SELECT c.id, c.slug, c.name, c.image_url AS "imageUrl",
            COUNT(p.id) FILTER (WHERE p.status = 'active')::int AS "productCount"
          FROM categories c
          LEFT JOIN products p ON p.category_id = c.id
          WHERE c.is_active = TRUE
          GROUP BY c.id
          ORDER BY c.sort_order ASC
        `),
        dbQuery(
          `SELECT ${PRODUCT_CARD_SELECT}
           FROM products p
           JOIN categories c ON c.id = p.category_id
           JOIN users u ON u.id = p.seller_id
           WHERE p.status = 'active' ${ltCond}
           ORDER BY p.created_at DESC
           LIMIT 16`,
          ltVals
        ),
      ]);

      const items = productsRes.rows;
      return {
        banners: cmsRes.rows[0]?.banners ?? [],
        categories: catsRes.rows,
        recentProducts: items.slice(0, 12),
        trendingProducts: items.slice(0, 6),
        recommendedProducts: items.slice(0, 4),
        newArrivals: items.slice(0, 6),
        featuredKemis: items
          .filter((i) => String(i.categoryId) === "habesha-kemis")
          .slice(0, 6),
        nearbyProducts: items.slice(0, 4),
      };
    });

    const res = NextResponse.json({ data: value });
    res.headers.set("Cache-Control", "public, max-age=15, stale-while-revalidate=60");
    res.headers.set("X-Cache", hit ? "HIT" : "MISS");
    return withCors(req, res);
  } catch (err) {
    console.error("[GET /api/home]", err);
    return withCors(
      req,
      NextResponse.json({ code: "SERVER_ERROR", error: "Failed to load marketplace home feed." }, { status: 500 })
    );
  }
}
