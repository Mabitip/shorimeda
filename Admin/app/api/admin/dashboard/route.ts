import { NextRequest, NextResponse } from "next/server";
import { requireAdminSession } from "@/lib/auth/session";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";
import type { DashboardOverview } from "@/types/admin";

function resolveRangeDays(range: string | null): number {
  switch (range) {
    case "today":
      return 1;
    case "7d":
      return 7;
    case "90d":
      return 90;
    default:
      return 30;
  }
}

export async function GET(req: NextRequest) {
  const { session, errorStatus, errorMessage } = await requireAdminSession(
    "dashboard:view"
  );
  if (!session) {
    return NextResponse.json(
      { error: errorMessage },
      { status: errorStatus ?? 401 }
    );
  }

  if (isDatabaseConfigured()) {
    const range = req.nextUrl.searchParams.get("range");
    const days = resolveRangeDays(range);

    const [
      userCounts,
      productCounts,
      orderCounts,
      walletStats,
      catDist,
      userTrend,
      prodTrend,
      orderTrend,
      walletTrend,
      activities,
    ] = await Promise.all([
      dbQuery<{ total: number; active: number }>(`
        SELECT
          COUNT(*)::int AS total,
          COUNT(*) FILTER (WHERE status = 'active')::int AS active
        FROM users
      `),
      dbQuery<{
        total: number;
        active: number;
        pending: number;
        sold: number;
        rentals: number;
        sales: number;
        pending_rentals: number;
        pending_sales: number;
      }>(`
        SELECT
          COUNT(*)::int AS total,
          COUNT(*) FILTER (WHERE status = 'active')::int AS active,
          COUNT(*) FILTER (WHERE status = 'pending')::int AS pending,
          COUNT(*) FILTER (WHERE status = 'sold')::int AS sold,
          COUNT(*) FILTER (WHERE LOWER(listing_type) = 'rent')::int AS rentals,
          COUNT(*) FILTER (WHERE LOWER(listing_type) IN ('buy', 'sale'))::int AS sales,
          COUNT(*) FILTER (WHERE status = 'pending' AND LOWER(listing_type) = 'rent')::int AS pending_rentals,
          COUNT(*) FILTER (WHERE status = 'pending' AND LOWER(listing_type) IN ('buy', 'sale'))::int AS pending_sales
        FROM products
      `),
      dbQuery<{ total: number; pending: number }>(`
        SELECT
          COUNT(*)::int AS total,
          COUNT(*) FILTER (WHERE order_status = 'pending')::int AS pending
        FROM orders
      `),
      dbQuery<{ liability: string; topups: string; posting_rev: string }>(`
        SELECT
          COALESCE((SELECT SUM(wallet_balance_etb) FROM users), 0)::text AS liability,
          COALESCE((SELECT SUM(amount_etb) FROM wallet_transactions WHERE type = 'topup' AND status = 'successful'), 0)::text AS topups,
          COALESCE((SELECT SUM(amount_etb) FROM wallet_transactions WHERE type = 'post_deduction' AND status = 'successful'), 0)::text AS posting_rev
      `),
      dbQuery<{ name: string; count: number }>(`
        SELECT c.name, COUNT(p.id)::int AS count
        FROM categories c
        LEFT JOIN products p ON p.category_id = c.id
        GROUP BY c.id, c.name
        ORDER BY count DESC, c.sort_order ASC
      `),
      dbQuery<{ label: string; value: number }>(
        `SELECT TO_CHAR(created_at::date, 'Mon DD') AS label, COUNT(*)::int AS value
         FROM users
         WHERE created_at >= NOW() - ($1::int || ' days')::interval
         GROUP BY created_at::date
         ORDER BY created_at::date ASC`,
        [days]
      ),
      dbQuery<{ label: string; value: number }>(
        `SELECT TO_CHAR(created_at::date, 'Mon DD') AS label, COUNT(*)::int AS value
         FROM products
         WHERE created_at >= NOW() - ($1::int || ' days')::interval
         GROUP BY created_at::date
         ORDER BY created_at::date ASC`,
        [days]
      ),
      dbQuery<{ label: string; value: number }>(
        `SELECT TO_CHAR(created_at::date, 'Mon DD') AS label, COUNT(*)::int AS value
         FROM orders
         WHERE created_at >= NOW() - ($1::int || ' days')::interval
         GROUP BY created_at::date
         ORDER BY created_at::date ASC`,
        [days]
      ),
      dbQuery<{ label: string; topups: number; posting: number }>(
        `SELECT
           TO_CHAR(created_at::date, 'Mon DD') AS label,
           COALESCE(SUM(amount_etb) FILTER (WHERE type = 'topup' AND status = 'successful'), 0)::float AS topups,
           COALESCE(SUM(amount_etb) FILTER (WHERE type = 'post_deduction' AND status = 'successful'), 0)::float AS posting
         FROM wallet_transactions
         WHERE created_at >= NOW() - ($1::int || ' days')::interval
         GROUP BY created_at::date
         ORDER BY created_at::date ASC`,
        [days]
      ),
      dbQuery<{
        id: string;
        type: string;
        title: string;
        description: string;
        timestamp: string;
      }>(`
        SELECT id, 'product_submitted' AS type, title, location AS description, created_at::text AS timestamp
        FROM products
        ORDER BY created_at DESC
        LIMIT 8
      `),
    ]);

    const overview: DashboardOverview = {
      kpis: {
        totalUsers: userCounts.rows[0]?.total ?? 0,
        activeUsers: userCounts.rows[0]?.active ?? 0,
        totalProducts: productCounts.rows[0]?.total ?? 0,
        activeProducts: productCounts.rows[0]?.active ?? 0,
        pendingProducts: productCounts.rows[0]?.pending ?? 0,
        soldProducts: productCounts.rows[0]?.sold ?? 0,
        totalRentalListings: productCounts.rows[0]?.rentals ?? 0,
        totalSaleListings: productCounts.rows[0]?.sales ?? 0,
        pendingRentalApprovals: productCounts.rows[0]?.pending_rentals ?? 0,
        pendingSaleApprovals: productCounts.rows[0]?.pending_sales ?? 0,
        totalOrders: orderCounts.rows[0]?.total ?? 0,
        pendingOrders: orderCounts.rows[0]?.pending ?? 0,
        totalWalletLiabilityEtb: Number(walletStats.rows[0]?.liability ?? 0),
        totalWalletTopUpsEtb: Number(walletStats.rows[0]?.topups ?? 0),
        totalPostingRevenueEtb: Number(walletStats.rows[0]?.posting_rev ?? 0),
      },
      charts: {
        userGrowth: userTrend.rows,
        productTrends: prodTrend.rows,
        ordersTrend: orderTrend.rows,
        categoryDistribution: catDist.rows,
        walletTopUps: walletTrend.rows.map((w) => ({ label: w.label, value: w.topups })),
        postingRevenue: walletTrend.rows.map((w) => ({ label: w.label, value: w.posting })),
      },
      recentActivities: activities.rows as DashboardOverview["recentActivities"],
    };

    return NextResponse.json({ data: overview });
  }

  const searchParams = req.nextUrl.searchParams;
  const res = await proxyBackendRequest<DashboardOverview>(
    "/api/admin/dashboard/overview",
    {
      method: "GET",
      token: session.token,
      searchParams,
    }
  );

  if (!res.ok) {
    return NextResponse.json(
      { error: res.error, endpointMissing: res.endpointMissing },
      { status: res.status }
    );
  }

  return NextResponse.json({ data: res.data });
}
