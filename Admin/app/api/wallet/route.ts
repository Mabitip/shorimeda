import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { getFinancialTopUpLimits } from "@/lib/payments/topup-config-helpers";

/** Returns authenticated user's wallet balance and aggregate totals. */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  try {
    const [balRes, statsRes, reqStatsRes, limits] = await Promise.all([
      dbQuery<{ wallet_balance_etb: string }>(
        `SELECT wallet_balance_etb::text FROM users WHERE id = $1 LIMIT 1`,
        [user.id]
      ),
      dbQuery<{ total_topups: string; total_deductions: string; pending_amount: string }>(
        `SELECT
           COALESCE(SUM(CASE WHEN type = 'topup' AND status = 'successful' THEN amount_etb ELSE 0 END), 0)::text AS total_topups,
           COALESCE(SUM(CASE WHEN type = 'post_deduction' AND status = 'successful' THEN amount_etb ELSE 0 END), 0)::text AS total_deductions,
           COALESCE(SUM(CASE WHEN type = 'topup' AND status = 'pending' THEN amount_etb ELSE 0 END), 0)::text AS pending_amount
         FROM wallet_transactions
         WHERE user_id = $1`,
        [user.id]
      ),
      dbQuery<{ pending_count: number; rejected_count: number; pending_req_amount: string }>(
        `SELECT
           COUNT(*) FILTER (WHERE verification_status IN ('UPLOADED','OCR_PROCESSING','OCR_FAILED','PENDING_REVIEW','UNDER_REVIEW','SUSPICIOUS'))::int AS pending_count,
           COUNT(*) FILTER (WHERE verification_status IN ('REJECTED','DUPLICATE_DETECTED'))::int AS rejected_count,
           COALESCE(SUM(requested_amount) FILTER (WHERE verification_status IN ('UPLOADED','OCR_PROCESSING','OCR_FAILED','PENDING_REVIEW','UNDER_REVIEW','SUSPICIOUS')), 0)::text AS pending_req_amount
         FROM wallet_topup_requests
         WHERE user_id = $1`,
        [user.id]
      ),
      getFinancialTopUpLimits(),
    ]);

    const stats = statsRes.rows[0];
    const reqStats = reqStatsRes.rows[0];
    const pendingTotal =
      Number(stats?.pending_amount ?? 0) + Number(reqStats?.pending_req_amount ?? 0);

    return NextResponse.json({
      data: {
        balance: Number(balRes.rows[0]?.wallet_balance_etb ?? 0),
        totalTopUps: Number(stats?.total_topups ?? 0),
        totalPostingDeductions: Number(stats?.total_deductions ?? 0),
        pendingAmount: pendingTotal,
        pendingTopUpCount: reqStats?.pending_count ?? 0,
        rejectedTopUpCount: reqStats?.rejected_count ?? 0,
        currency: limits.currency,
      },
    });
  } catch (err) {
    console.error("[GET /api/wallet]", err);
    return NextResponse.json(
      { code: "SERVER_ERROR", error: "Failed to load wallet summary." },
      { status: 500 }
    );
  }
}
