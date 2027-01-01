import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getOrLoadCached } from "@/lib/cache/server-cache";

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
    const { value, hit } = await getOrLoadCached("categories:active", 60_000, async () => {
      const res = await dbQuery(`
        SELECT
          c.id, c.slug, c.name, c.image_url AS "imageUrl",
          COUNT(p.id) FILTER (WHERE p.status = 'active')::int AS "productCount"
        FROM categories c
        LEFT JOIN products p ON p.category_id = c.id
        WHERE c.is_active = TRUE
        GROUP BY c.id
        ORDER BY c.sort_order ASC, c.name ASC
      `);
      return res.rows;
    });

    const res = NextResponse.json({ categories: value, items: value });
    res.headers.set("Cache-Control", "public, max-age=30, stale-while-revalidate=120");
    res.headers.set("X-Cache", hit ? "HIT" : "MISS");
    return withCors(req, res);
  } catch (err) {
    console.error("[GET /api/categories]", err);
    return withCors(
      req,
      NextResponse.json({ code: "SERVER_ERROR", error: "Failed to load categories." }, { status: 500 })
    );
  }
}
