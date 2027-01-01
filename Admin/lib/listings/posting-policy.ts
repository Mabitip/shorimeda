import { type Pool, type PoolClient } from "pg";
import { dbQuery } from "@/lib/db/pool";

type Queryable = Pick<Pool, "query"> | Pick<PoolClient, "query">;

export interface PostingAllowanceSummary {
  dailyFreeLimit: number;
  usedFreeToday: number;
  remainingFreeToday: number;
  paidPostFeeEtb: number;
  walletBalanceEtb: number;
  resetsAt: string;
}

export async function getUserPostingAllowance(
  userId: string,
  executor: Queryable = { query: dbQuery } as unknown as Queryable
): Promise<PostingAllowanceSummary> {
  const query = async <T extends Record<string, unknown>>(
    sql: string,
    params: unknown[]
  ): Promise<{ rows: T[] }> => {
    if ("query" in executor && typeof executor.query === "function") {
      return (await executor.query(sql, params)) as { rows: T[] };
    }
    return dbQuery<T>(sql, params);
  };

  const [policyRes, settingsRes, countRes, walletRes] = await Promise.all([
    query<{
      daily_free_limit: number;
      additional_post_fee_etb: string | number;
    }>(
      `SELECT daily_free_limit, additional_post_fee_etb
       FROM posting_fee_policies
       ORDER BY updated_at DESC
       LIMIT 1`,
      []
    ),
    query<{
      marketplace: { dailyFreePostLimit?: number; paidPostFeeEtb?: number } | null;
    }>(`SELECT marketplace FROM system_settings WHERE id = 'default' LIMIT 1`, []),
    query<{ used_today: number }>(
      `SELECT COUNT(*)::int AS used_today
       FROM products
       WHERE seller_id = $1
         AND created_at >= DATE_TRUNC('day', NOW() AT TIME ZONE 'UTC')`,
      [userId]
    ),
    query<{ wallet_balance_etb: string | number }>(
      `SELECT wallet_balance_etb FROM users WHERE id = $1 LIMIT 1`,
      [userId]
    ),
  ]);

  const policy = policyRes.rows[0];
  const mkt = settingsRes.rows[0]?.marketplace;

  const dailyFreeLimit = Number(
    policy?.daily_free_limit ?? mkt?.dailyFreePostLimit ?? 2
  );
  const paidPostFeeEtb = Number(
    policy?.additional_post_fee_etb ?? mkt?.paidPostFeeEtb ?? 25
  );
  const usedFreeToday = Number(countRes.rows[0]?.used_today ?? 0);
  const remainingFreeToday = Math.max(0, dailyFreeLimit - usedFreeToday);
  const walletBalanceEtb = Number(walletRes.rows[0]?.wallet_balance_etb ?? 0);

  const now = new Date();
  const nextMidnightUtc = new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1)
  );

  return {
    dailyFreeLimit,
    usedFreeToday,
    remainingFreeToday,
    paidPostFeeEtb,
    walletBalanceEtb,
    resetsAt: nextMidnightUtc.toISOString(),
  };
}
