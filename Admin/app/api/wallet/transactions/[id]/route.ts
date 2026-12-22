import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

/** Fetches a single wallet transaction owned by the authenticated user. */
export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const { id } = await context.params;
  const res = await dbQuery(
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
     WHERE id = $1 AND user_id = $2
     LIMIT 1`,
    [id, user.id]
  );
  if (!res.rows[0]) {
    return NextResponse.json({ error: "Transaction not found." }, { status: 404 });
  }
  return NextResponse.json({ data: { transaction: res.rows[0] } });
}
