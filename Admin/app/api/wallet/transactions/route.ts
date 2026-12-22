import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

/** Lists paginated wallet transactions for the authenticated user. */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const sp = req.nextUrl.searchParams;
  const page = Math.max(1, Number(sp.get("page") || 1));
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 20)));
  const offset = (page - 1) * limit;
  const type = (sp.get("type") || "").trim();
  const status = (sp.get("status") || "").trim();
  const from = (sp.get("from") || "").trim();
  const to = (sp.get("to") || "").trim();

  const conds: string[] = [`user_id = $1`];
  const vals: unknown[] = [user.id];

  if (type) {
    vals.push(type);
    conds.push(`type = $${vals.length}`);
  }
  if (status) {
    vals.push(status);
    conds.push(`status = $${vals.length}`);
  }
  if (from) {
    vals.push(from);
    conds.push(`created_at >= $${vals.length}::timestamptz`);
  }
  if (to) {
    vals.push(to);
    conds.push(`created_at <= $${vals.length}::timestamptz`);
  }

  const where = `WHERE ${conds.join(" AND ")}`;
  const [countRes, listRes] = await Promise.all([
    dbQuery<{ total: number }>(
      `SELECT COUNT(*)::int AS total FROM wallet_transactions ${where}`,
      vals
    ),
    dbQuery(
      `SELECT
         id,
         type,
         amount_etb::float AS amount,
         status,
         payment_method AS "paymentMethod",
         provider_reference AS reference,
         description,
         created_at AS "createdAt"
       FROM wallet_transactions
       ${where}
       ORDER BY created_at DESC
       LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
      [...vals, limit, offset]
    ),
  ]);

  const total = countRes.rows[0]?.total ?? 0;
  return NextResponse.json({
    items: listRes.rows,
    page,
    limit,
    total,
    totalPages: Math.max(1, Math.ceil(total / limit)),
    hasMore: offset + listRes.rows.length < total,
  });
}
