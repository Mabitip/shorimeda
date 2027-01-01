import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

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
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Authentication required." }, { status: 401 })
    );
  }

  const res = await dbQuery<{
    totalProducts: number;
    activeProducts: number;
    pendingApproval: number;
    soldOutProducts: number;
    rejectedProducts: number;
    expiredProducts: number;
    draftProducts: number;
    suspendedProducts: number;
  }>(
    `SELECT
       COUNT(*)::int AS "totalProducts",
       COUNT(*) FILTER (WHERE status = 'active')::int AS "activeProducts",
       COUNT(*) FILTER (WHERE status = 'pending')::int AS "pendingApproval",
       COUNT(*) FILTER (WHERE status = 'sold')::int AS "soldOutProducts",
       COUNT(*) FILTER (WHERE status = 'rejected')::int AS "rejectedProducts",
       COUNT(*) FILTER (WHERE status = 'expired')::int AS "expiredProducts",
       COUNT(*) FILTER (WHERE status = 'draft')::int AS "draftProducts",
       COUNT(*) FILTER (WHERE status = 'suspended')::int AS "suspendedProducts"
     FROM products
     WHERE seller_id = $1`,
    [user.id]
  );

  return withCors(
    req,
    NextResponse.json({
      data: res.rows[0] ?? {
        totalProducts: 0,
        activeProducts: 0,
        pendingApproval: 0,
        soldOutProducts: 0,
        rejectedProducts: 0,
        expiredProducts: 0,
        draftProducts: 0,
        suspendedProducts: 0,
      },
    })
  );
}
