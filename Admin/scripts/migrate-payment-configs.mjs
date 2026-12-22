import fs from "node:fs";
import path from "node:path";
import { Pool } from "pg";

function loadEnvLocal() {
  const envPath = path.resolve(process.cwd(), ".env.local");
  if (!fs.existsSync(envPath)) return;
  const lines = fs.readFileSync(envPath, "utf8").split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const eqIdx = trimmed.indexOf("=");
    if (eqIdx <= 0) continue;
    const key = trimmed.slice(0, eqIdx).trim();
    const val = trimmed.slice(eqIdx + 1).trim();
    if (!process.env[key]) process.env[key] = val;
  }
}

loadEnvLocal();
const dbUrl = process.env.DATABASE_URL;
if (!dbUrl) {
  console.error("DATABASE_URL missing in Admin/.env.local");
  process.exit(1);
}

const pool = new Pool({
  connectionString: dbUrl,
  ssl: { rejectUnauthorized: false },
});

async function run() {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    await client.query(`
      CREATE TABLE IF NOT EXISTS payment_topup_configs (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        provider_type TEXT NOT NULL DEFAULT 'mobile_money',
        description TEXT,
        environment TEXT NOT NULL DEFAULT 'sandbox',
        enabled BOOLEAN NOT NULL DEFAULT TRUE,
        min_amount_etb NUMERIC(12, 2) NOT NULL DEFAULT 10,
        max_amount_etb NUMERIC(12, 2) NOT NULL DEFAULT 100000,
        fee_percent NUMERIC(5, 2) NOT NULL DEFAULT 0,
        flat_fee_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
        preset_amounts JSONB NOT NULL DEFAULT '[50,100,200,500,1000]'::jsonb,
        merchant_id TEXT,
        short_code TEXT,
        account_name TEXT,
        account_number TEXT,
        checkout_base_url TEXT,
        callback_url TEXT,
        secret_key_hint TEXT,
        secret_key_encrypted TEXT,
        instructions TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT chk_payment_topup_min_max CHECK (min_amount_etb > 0 AND max_amount_etb >= min_amount_etb),
        CONSTRAINT chk_payment_topup_env CHECK (environment IN ('sandbox', 'production'))
      );
    `);

    const countRes = await client.query(`SELECT COUNT(*)::int AS cnt FROM payment_topup_configs`);
    if ((countRes.rows[0]?.cnt ?? 0) === 0) {
      await client.query(`
        INSERT INTO payment_topup_configs (
          id, code, name, provider_type, description, environment, enabled,
          min_amount_etb, max_amount_etb, fee_percent, flat_fee_etb, preset_amounts,
          account_name, account_number, instructions, sort_order
        ) VALUES
        (
          'paycfg-telebirr',
          'telebirr',
          'Telebirr',
          'mobile_money',
          'Send ETB via Telebirr to Mebrat (0926485089) & upload screenshot',
          'production',
          TRUE,
          10,
          50000,
          0,
          0,
          '[50,100,200,500,1000]'::jsonb,
          'Mebrat',
          '0926485089',
          '1. Copy 0926485089 and send via Telebirr (Owner: Mebrat).\n2. Take a screenshot of the Telebirr confirmation.\n3. Upload the screenshot here to top up your wallet.',
          1
        ),
        (
          'paycfg-cbebirr',
          'cbebirr',
          'CBE Birr',
          'mobile_money',
          'Commercial Bank of Ethiopia mobile wallet transfer',
          'sandbox',
          TRUE,
          20,
          100000,
          0,
          0,
          '[100,200,500,1000,2500]'::jsonb,
          'Shiromeda Marketplace',
          '1000123456789',
          'Transfer the exact amount and upload your CBE Birr screenshot.',
          2
        ),
        (
          'paycfg-chapa',
          'chapa',
          'Chapa Gateway',
          'gateway',
          'Cards & local Ethiopian bank wallets via Chapa Checkout',
          'sandbox',
          FALSE,
          50,
          100000,
          1.5,
          0,
          '[100,500,1000,2000,5000]'::jsonb,
          NULL,
          NULL,
          'Add your Chapa public/merchant details and enable when ready.',
          3
        );
      `);
    }

    await client.query("COMMIT");
    console.log("PAYMENT TOPUP CONFIG MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("PAYMENT TOPUP CONFIG MIGRATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
