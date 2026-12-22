import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";

export interface PaymentTopUpConfigRow {
  id: string;
  code: string;
  name: string;
  providerType: "mobile_money" | "gateway" | "bank_transfer";
  description: string | null;
  environment: "sandbox" | "production";
  enabled: boolean;
  minAmountEtb: number;
  maxAmountEtb: number;
  feePercent: number;
  flatFeeEtb: number;
  presetAmounts: number[];
  merchantId: string | null;
  shortCode: string | null;
  accountName: string | null;
  accountNumber: string | null;
  checkoutBaseUrl: string | null;
  callbackUrl: string | null;
  hasSecret: boolean;
  secretKeyHint: string | null;
  instructions: string | null;
  sortOrder: number;
  createdAt: string;
  updatedAt: string;
}

function getCipherKey(): Buffer {
  const raw =
    process.env.PAYMENT_CONFIG_SECRET ||
    process.env.ADMIN_SESSION_SECRET ||
    "shiromeda-dev-payment-config-key";
  return crypto.createHash("sha256").update(raw).digest();
}

export function encryptGatewaySecret(secret: string): {
  encrypted: string;
  hint: string;
} {
  const trimmed = secret.trim();
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv("aes-256-gcm", getCipherKey(), iv);
  const enc = Buffer.concat([cipher.update(trimmed, "utf8"), cipher.final()]);
  const tag = cipher.getAuthTag();
  const payload = `${iv.toString("hex")}:${tag.toString("hex")}:${enc.toString("hex")}`;
  const tail = trimmed.length > 4 ? trimmed.slice(-4) : trimmed;
  return {
    encrypted: payload,
    hint: `••••${tail}`,
  };
}

export function normalizePresetAmounts(raw: unknown): number[] {
  let list: unknown[] = [];
  if (Array.isArray(raw)) {
    list = raw;
  } else if (typeof raw === "string") {
    list = raw
      .split(",")
      .map((s) => s.trim())
      .filter(Boolean);
  }
  const nums = list
    .map((v) => Number(v))
    .filter((n) => Number.isFinite(n) && n > 0)
    .map((n) => Math.round(n * 100) / 100);
  const unique = Array.from(new Set(nums)).sort((a, b) => a - b);
  return unique.length > 0 ? unique.slice(0, 8) : [50, 100, 200, 500, 1000];
}

export async function listAdminTopUpConfigs(): Promise<PaymentTopUpConfigRow[]> {
  const res = await dbQuery<PaymentTopUpConfigRow>(
    `SELECT
       id,
       code,
       name,
       provider_type AS "providerType",
       description,
       environment,
       enabled,
       min_amount_etb::float AS "minAmountEtb",
       max_amount_etb::float AS "maxAmountEtb",
       fee_percent::float AS "feePercent",
       flat_fee_etb::float AS "flatFeeEtb",
       preset_amounts AS "presetAmounts",
       merchant_id AS "merchantId",
       short_code AS "shortCode",
       account_name AS "accountName",
       account_number AS "accountNumber",
       checkout_base_url AS "checkoutBaseUrl",
       callback_url AS "callbackUrl",
       (secret_key_encrypted IS NOT NULL AND secret_key_encrypted <> '') AS "hasSecret",
       secret_key_hint AS "secretKeyHint",
       instructions,
       sort_order AS "sortOrder",
       created_at AS "createdAt",
       updated_at AS "updatedAt"
     FROM payment_topup_configs
     ORDER BY sort_order ASC, created_at ASC`
  );
  return res.rows;
}

export async function getFinancialTopUpLimits() {
  const res = await dbQuery<{ financial: Record<string, unknown> }>(
    `SELECT financial FROM system_settings WHERE id = 'default' LIMIT 1`
  );
  const fin = res.rows[0]?.financial ?? {};
  return {
    currency: String(fin.currency ?? "ETB"),
    minTopUpEtb: Number(fin.minTopUpEtb ?? 10),
    maxTopUpEtb: Number(fin.maxTopUpEtb ?? 100000),
    telebirrEnabled: fin.telebirrEnabled !== false,
  };
}

export async function listEnabledPublicPaymentMethods() {
  const [configsRes, limits] = await Promise.all([
    dbQuery<{
      id: string;
      code: string;
      name: string;
      providerType: string;
      description: string | null;
      environment: string;
      enabled: boolean;
      minAmount: number;
      maxAmount: number;
      feePercent: number;
      flatFee: number;
      presetAmounts: number[];
      merchantId: string | null;
      shortCode: string | null;
      accountName: string | null;
      accountNumber: string | null;
      instructions: string | null;
    }>(
      `SELECT
         id,
         code,
         name,
         provider_type AS "providerType",
         description,
         environment,
         enabled,
         min_amount_etb::float AS "minAmount",
         max_amount_etb::float AS "maxAmount",
         fee_percent::float AS "feePercent",
         flat_fee_etb::float AS "flatFee",
         preset_amounts AS "presetAmounts",
         merchant_id AS "merchantId",
         short_code AS "shortCode",
         account_name AS "accountName",
         account_number AS "accountNumber",
         instructions
       FROM payment_topup_configs
       WHERE enabled = TRUE
       ORDER BY sort_order ASC, created_at ASC`
    ),
    getFinancialTopUpLimits(),
  ]);

  const methods = configsRes.rows
    .filter((m) => !(m.code === "telebirr" && !limits.telebirrEnabled))
    .map((m) => ({
      ...m,
      minAmount: Math.max(m.minAmount, limits.minTopUpEtb),
      maxAmount: Math.min(m.maxAmount, limits.maxTopUpEtb),
    }));

  return { methods, limits };
}
