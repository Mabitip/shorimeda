import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, getPool, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { PRODUCT_PUBLIC_SELECT } from "@/lib/db/product-sql";
import { getUserPostingAllowance } from "@/lib/listings/posting-policy";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Authentication required." }, { status: 401 });
  }
  const { id } = await context.params;
  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const confirmWalletDeduction = Boolean(body?.confirmWalletDeduction);
  const idempotencyKey = req.headers.get("idempotency-key")?.trim() || null;

  const client = await getPool().connect();
  let repostedTitle = "";
  let feeDeducted = 0;
  try {
    await client.query("BEGIN");
    const prodRes = await client.query<{ id: string; title: string; seller_id: string }>(
      `SELECT id, title, seller_id FROM products WHERE id = $1 AND seller_id = $2 FOR UPDATE`,
      [id, user.id]
    );
    const prod = prodRes.rows[0];
    if (!prod) {
      await client.query("ROLLBACK");
      return NextResponse.json({ error: "Product not found or forbidden." }, { status: 404 });
    }
    repostedTitle = prod.title;

    await client.query(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, [user.id]);
    const allowance = await getUserPostingAllowance(user.id, client);

    if (allowance.remainingFreeToday <= 0) {
      if (!confirmWalletDeduction) {
        await client.query("ROLLBACK");
        return NextResponse.json(
          { error: "Wallet deduction confirmation required." },
          { status: 400 }
        );
      }
      if (allowance.walletBalanceEtb < allowance.paidPostFeeEtb) {
        await client.query("ROLLBACK");
        void dispatchUserNotification({
          userId: user.id,
          type: "insufficient_balance_listing",
          category: "wallet",
          priority: "high",
          title: "Insufficient balance to repost listing",
          body: `You need ${allowance.paidPostFeeEtb} ETB to repost "${prod.title}". Top up your wallet to continue.`,
          deepLink: "/wallet/top-up",
          eventKey: `insuff_repost_${id}_${Math.floor(Date.now() / (10 * 60 * 1000))}`,
        });
        return NextResponse.json(
          {
            code: "INSUFFICIENT_BALANCE",
            error: "Insufficient wallet balance to repost this item.",
          },
          { status: 402 }
        );
      }

      feeDeducted = allowance.paidPostFeeEtb;

      await client.query(
        `UPDATE users SET wallet_balance_etb = wallet_balance_etb - $2 WHERE id = $1`,
        [user.id, allowance.paidPostFeeEtb]
      );
      await client.query(
        `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, description, idempotency_key)
         VALUES ($1, $2, 'post_deduction', $3, 'successful', $4, $5)`,
        [
          `wtx-${crypto.randomUUID().slice(0, 8)}`,
          user.id,
          allowance.paidPostFeeEtb,
          `Repost listing fee: ${prod.title}`,
          idempotencyKey ? `repost_${idempotencyKey}` : null,
        ]
      );
    }

    await client.query(
      `UPDATE products
       SET status = 'active', availability_status = 'available', updated_at = NOW()
       WHERE id = $1`,
      [id]
    );
    await client.query("COMMIT");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    console.error("[POST /api/products/[id]/repost]", err);
    return NextResponse.json({ error: "Failed to repost product." }, { status: 500 });
  } finally {
    client.release();
  }

  const fresh = await dbQuery(
    `SELECT ${PRODUCT_PUBLIC_SELECT}
     FROM products p
     JOIN categories c ON c.id = p.category_id
     JOIN users u ON u.id = p.seller_id
     WHERE p.id = $1 LIMIT 1`,
    [id]
  );

  void dispatchUserNotification({
    userId: user.id,
    type: "product_published",
    category: "products",
    title: "Listing reposted & live",
    body: `"${repostedTitle}" is active again on Shiromeda.`,
    targetType: "product",
    targetId: id,
    deepLink: "/my-products",
    eventKey: `repost_${id}_${Math.floor(Date.now() / 60000)}`,
  });

  if (feeDeducted > 0) {
    void dispatchUserNotification({
      userId: user.id,
      type: "posting_fee_deducted",
      category: "wallet",
      title: "Reposting fee deducted",
      body: `${feeDeducted} ETB was deducted from your wallet for reposting "${repostedTitle}".`,
      targetType: "product",
      targetId: id,
      deepLink: "/wallet",
    });
  }

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: fresh.rows[0] }));
}
