import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { normalizeListingTypeParam } from "@/lib/db/product-sql";
import {
  ensureCreatorFollowersTable,
  getOptionalViewerId,
} from "@/lib/creators/creator-followers";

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

  await ensureCreatorFollowersTable();

  const sp = req.nextUrl.searchParams;
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 10)));
  const listingType = normalizeListingTypeParam(sp.get("listingType"));
  const category = (sp.get("category") || "").trim();
  const occasion = (sp.get("occasion") || "").trim();
  const region = (sp.get("region") || "").trim();
  const location = (sp.get("location") || "").trim();
  const q = (sp.get("q") || sp.get("query") || sp.get("search") || "").trim();
  const viewerId = getOptionalViewerId(req);

  const conds: string[] = [`u.status = 'active'`, `p.status = 'active'`];
  const vals: unknown[] = [];

  if (listingType) {
    vals.push(listingType);
    conds.push(`LOWER(p.listing_type) = $${vals.length}`);
  }
  if (category) {
    vals.push(category);
    conds.push(
      `(p.category_id = $${vals.length} OR LOWER(c.name) = LOWER($${vals.length}))`
    );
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
    conds.push(
      `(COALESCE(u.location, '') ILIKE $${vals.length} OR p.location ILIKE $${vals.length} OR COALESCE(p.city, '') ILIKE $${vals.length} OR COALESCE(p.region, '') ILIKE $${vals.length})`
    );
  }
  if (q) {
    vals.push(`%${q}%`);
    conds.push(
      `(u.full_name ILIKE $${vals.length} OR COALESCE(u.username, '') ILIKE $${vals.length} OR COALESCE(u.location, '') ILIKE $${vals.length} OR p.title ILIKE $${vals.length} OR c.name ILIKE $${vals.length})`
    );
  }

  let followingExpr = "FALSE";
  if (viewerId) {
    vals.push(viewerId);
    followingExpr = `EXISTS (
      SELECT 1 FROM creator_followers cf
      WHERE cf.creator_id = u.id AND cf.follower_id = $${vals.length}
    )`;
  }

  vals.push(limit);
  const limitParam = `$${vals.length}`;

  const res = await dbQuery(
    `SELECT
       u.id,
       u.full_name AS "fullName",
       u.username,
       u.avatar_url AS "avatarUrl",
       u.location,
       u.is_verified AS "isVerified",
       COALESCE(AVG(p.rating), 4.8)::float AS rating,
       COUNT(p.id)::int AS "productCount",
       (SELECT COUNT(*)::int FROM creator_followers cf2 WHERE cf2.creator_id = u.id) AS "followersCount",
       ${followingExpr} AS "isFollowing"
     FROM users u
     JOIN products p ON p.seller_id = u.id
     JOIN categories c ON c.id = p.category_id
     WHERE ${conds.join(" AND ")}
     GROUP BY u.id
     ORDER BY "productCount" DESC, rating DESC, MAX(p.created_at) DESC
     LIMIT ${limitParam}`,
    vals
  );

  const response = NextResponse.json({ creators: res.rows, items: res.rows });
  if (!viewerId) {
    response.headers.set(
      "Cache-Control",
      "public, max-age=15, stale-while-revalidate=60"
    );
  }
  return withCors(req, response);
}
