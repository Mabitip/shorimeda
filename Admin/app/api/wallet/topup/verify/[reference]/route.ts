import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

/** Server-side verification check for a top-up payment reference owned by the user. */
export async function GET(
  req: NextRequest,
  context: { params: Promise<{ reference: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const { reference } = await context.params;
  const [txRes, balRes] = await Promise.all([
    dbQuery<{ status: string; amount_etb: string; payment_method: string }>(
      `SELECT status, amount_etb::text, payment_method
       FROM payment_transactions
       WHERE provider_reference = $1 AND user_id = $2
       LIMIT 1`,
      [reference, user.id]
    ),
    dbQuery<{ wallet_balance_etb: string }>(
      `SELECT wallet_balance_etb::text FROM users WHERE id = $1 LIMIT 1`,
      [user.id]
    ),
  ]);

  const tx = txRes.rows[0];
  if (!tx) {
    return NextResponse.json({ error: "Payment reference not found." }, { status: 404 });
  }

  const verified = tx.status === "successful";
  return NextResponse.json({
    data: {
      reference,
      verified,
      status: tx.status,
      newBalance: Number(balRes.rows[0]?.wallet_balance_etb ?? 0),
      message: verified
        ? "Payment confirmed by backend."
        : tx.status === "pending"
          ? "Payment is awaiting gateway confirmation."
          : `Payment status is ${tx.status}.`,
    },
  });
}
