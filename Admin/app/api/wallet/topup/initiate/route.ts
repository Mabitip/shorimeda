import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { getFinancialTopUpLimits } from "@/lib/payments/topup-config-helpers";

/** Initiates a server-validated, idempotent wallet top-up transaction using configured gateway rules. */
export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const amount = Number(body?.amount);
  const paymentMethodCode = String(body?.paymentMethod ?? "").trim().toLowerCase();
  const idempotencyKey =
    req.headers.get("Idempotency-Key")?.trim() ||
    String(body?.idempotencyKey ?? "").trim() ||
    crypto.randomUUID();

  if (!Number.isFinite(amount) || amount <= 0) {
    return NextResponse.json({ error: "Invalid top-up amount." }, { status: 400 });
  }
  if (!paymentMethodCode) {
    return NextResponse.json({ error: "Payment method is required." }, { status: 400 });
  }

  const [cfgRes, limits] = await Promise.all([
    dbQuery<{
      id: string;
      code: string;
      name: string;
      environment: string;
      enabled: boolean;
      min_amount_etb: string;
      max_amount_etb: string;
      checkout_base_url: string | null;
    }>(
      `SELECT id, code, name, environment, enabled, min_amount_etb::text, max_amount_etb::text, checkout_base_url
       FROM payment_topup_configs
       WHERE LOWER(code) = $1
       LIMIT 1`,
      [paymentMethodCode]
    ),
    getFinancialTopUpLimits(),
  ]);

  const cfg = cfgRes.rows[0];
  if (!cfg || !cfg.enabled || (cfg.code === "telebirr" && !limits.telebirrEnabled)) {
    return NextResponse.json(
      { error: "Selected payment method is currently unavailable." },
      { status: 400 }
    );
  }

  const effectiveMin = Math.max(Number(cfg.min_amount_etb), limits.minTopUpEtb);
  const effectiveMax = Math.min(Number(cfg.max_amount_etb), limits.maxTopUpEtb);
  if (amount < effectiveMin || amount > effectiveMax) {
    return NextResponse.json(
      { error: `Top-up amount must be between ${effectiveMin} and ${effectiveMax} ${limits.currency}.` },
      { status: 400 }
    );
  }

  const existing = await dbQuery<{
    id: string;
    provider_reference: string;
    status: string;
  }>(
    `SELECT id, provider_reference, status
     FROM wallet_transactions
     WHERE idempotency_key = $1 AND user_id = $2
     LIMIT 1`,
    [idempotencyKey, user.id]
  );

  const origin = req.nextUrl.origin;
  if (existing.rows[0]) {
    const row = existing.rows[0];
    const baseCheckout =
      cfg.checkout_base_url?.trim() || `${origin}/api/wallet/topup/verify/${row.provider_reference}`;
    const checkoutUrl = baseCheckout.includes("{reference}")
      ? baseCheckout.replace("{reference}", encodeURIComponent(row.provider_reference))
      : `${baseCheckout}${baseCheckout.includes("?") ? "&" : "?"}reference=${encodeURIComponent(row.provider_reference)}&amount=${amount}`;
    return NextResponse.json({
      data: {
        reference: row.provider_reference,
        checkoutUrl,
        transactionId: row.id,
        status: row.status,
      },
    });
  }

  const reference = `SH-${cfg.code.toUpperCase()}-${crypto.randomUUID().slice(0, 10).toUpperCase()}`;
  const walletTxId = `wt-${crypto.randomUUID().slice(0, 12)}`;
  const paymentTxId = `pay-${crypto.randomUUID().slice(0, 12)}`;

  await withDbTransaction(async (client) => {
    await client.query(
      `INSERT INTO payment_transactions (id, user_id, amount_etb, payment_method, provider_reference, status, safe_provider_payload)
       VALUES ($1, $2, $3, $4, $5, 'pending', $6::jsonb)`,
      [
        paymentTxId,
        user.id,
        amount,
        cfg.name,
        reference,
        JSON.stringify({
          methodCode: cfg.code,
          environment: cfg.environment,
          initiatedAt: new Date().toISOString(),
        }),
      ]
    );
    await client.query(
      `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, payment_method, provider_reference, description, idempotency_key)
       VALUES ($1, $2, 'topup', $3, 'pending', $4, $5, $6, $7)`,
      [
        walletTxId,
        user.id,
        amount,
        cfg.name,
        reference,
        `Wallet top-up via ${cfg.name}`,
        idempotencyKey,
      ]
    );
  });

  const baseCheckout =
    cfg.checkout_base_url?.trim() || `${origin}/api/wallet/topup/verify/${reference}`;
  const checkoutUrl = baseCheckout.includes("{reference}")
    ? baseCheckout.replace("{reference}", encodeURIComponent(reference))
    : `${baseCheckout}${baseCheckout.includes("?") ? "&" : "?"}reference=${encodeURIComponent(reference)}&amount=${amount}`;

  return NextResponse.json(
    {
      data: {
        reference,
        checkoutUrl,
        transactionId: walletTxId,
        status: "pending",
      },
    },
    { status: 201 }
  );
}
