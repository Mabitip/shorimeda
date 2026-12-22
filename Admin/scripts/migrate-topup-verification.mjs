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

    // Extend existing wallet_transactions with immutable payment-to-ledger references
    await client.query(`
      ALTER TABLE wallet_transactions
        ADD COLUMN IF NOT EXISTS currency TEXT NOT NULL DEFAULT 'ETB',
        ADD COLUMN IF NOT EXISTS reference_type TEXT,
        ADD COLUMN IF NOT EXISTS reference_id TEXT;
    `);

    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_wallet_tx_reference_pair
      ON wallet_transactions (reference_type, reference_id)
      WHERE reference_type IS NOT NULL AND reference_id IS NOT NULL;
    `);

    // Screenshot-based wallet top-up verification requests
    await client.query(`
      CREATE TABLE IF NOT EXISTS wallet_topup_requests (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        payment_provider TEXT NOT NULL,
        provider_name TEXT NOT NULL,
        requested_amount NUMERIC(12, 2) NOT NULL,
        fee_amount NUMERIC(12, 2) NOT NULL DEFAULT 0,
        total_payable NUMERIC(12, 2) NOT NULL,
        currency TEXT NOT NULL DEFAULT 'ETB',
        transaction_reference TEXT,
        normalized_transaction_reference TEXT,
        reference_fingerprint TEXT,
        payment_id TEXT,
        receipt_number TEXT,
        extracted_amount NUMERIC(12, 2),
        sender_name TEXT,
        sender_phone TEXT,
        receiver_name TEXT,
        receiver_identifier TEXT,
        transaction_date TEXT,
        transaction_time TEXT,
        receipt_storage_key TEXT,
        receipt_mime_type TEXT,
        receipt_size_bytes INTEGER,
        receipt_file_hash TEXT,
        ocr_engine TEXT,
        ocr_status TEXT NOT NULL DEFAULT 'PENDING',
        ocr_raw_text TEXT,
        ocr_result JSONB,
        ocr_confidence NUMERIC(5, 2) DEFAULT 0,
        duplicate_signals JSONB NOT NULL DEFAULT '[]'::jsonb,
        suspicious_signals JSONB NOT NULL DEFAULT '[]'::jsonb,
        verification_status TEXT NOT NULL DEFAULT 'DRAFT',
        submission_idempotency_key TEXT UNIQUE,
        verification_method TEXT,
        admin_id TEXT REFERENCES admin_users(id) ON DELETE SET NULL,
        admin_note TEXT,
        rejection_reason TEXT,
        wallet_transaction_id TEXT REFERENCES wallet_transactions(id) ON DELETE SET NULL,
        locked_for_user_edit BOOLEAN NOT NULL DEFAULT FALSE,
        approved_at TIMESTAMPTZ,
        expires_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // Hard database uniqueness constraint preventing the same provider + transaction ID
    // from ever being used across multiple active or approved requests.
    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_topup_provider_norm_tx
      ON wallet_topup_requests (payment_provider, normalized_transaction_reference)
      WHERE normalized_transaction_reference IS NOT NULL
        AND normalized_transaction_reference <> ''
        AND verification_status NOT IN ('REJECTED', 'CANCELLED', 'EXPIRED', 'DUPLICATE_DETECTED');
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_topup_requests_user_status
      ON wallet_topup_requests (user_id, verification_status, created_at DESC);
      CREATE INDEX IF NOT EXISTS idx_topup_requests_file_hash
      ON wallet_topup_requests (receipt_file_hash)
      WHERE receipt_file_hash IS NOT NULL;
      CREATE INDEX IF NOT EXISTS idx_topup_requests_status_created
      ON wallet_topup_requests (verification_status, created_at DESC);
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS payment_verification_audit_logs (
        id TEXT PRIMARY KEY,
        payment_request_id TEXT NOT NULL REFERENCES wallet_topup_requests(id) ON DELETE CASCADE,
        actor_type TEXT NOT NULL,
        actor_id TEXT,
        action TEXT NOT NULL,
        previous_status TEXT,
        new_status TEXT,
        verification_method TEXT,
        notes TEXT,
        metadata JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_pva_request_created
      ON payment_verification_audit_logs (payment_request_id, created_at DESC);
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS user_notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        target_type TEXT,
        target_id TEXT,
        is_read BOOLEAN NOT NULL DEFAULT FALSE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_user_notifications_user_created
      ON user_notifications (user_id, created_at DESC);
    `);

    await client.query("COMMIT");
    console.log("TOPUP VERIFICATION MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("TOPUP VERIFICATION MIGRATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
