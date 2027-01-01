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

const isDown = process.argv.includes("--down");

const pool = new Pool({
  connectionString: dbUrl,
  ssl: { rejectUnauthorized: false },
});

async function migrateUp() {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    await client.query(`
      ALTER TABLE user_notifications
        ADD COLUMN IF NOT EXISTS sender_id TEXT,
        ADD COLUMN IF NOT EXISTS campaign_id TEXT REFERENCES notification_campaigns(id) ON DELETE SET NULL,
        ADD COLUMN IF NOT EXISTS delivered_at TIMESTAMPTZ DEFAULT NOW(),
        ADD COLUMN IF NOT EXISTS delivery_status TEXT NOT NULL DEFAULT 'delivered',
        ADD COLUMN IF NOT EXISTS opened_at TIMESTAMPTZ;

      CREATE INDEX IF NOT EXISTS idx_user_notifications_campaign_opened
      ON user_notifications (campaign_id, opened_at);

      CREATE INDEX IF NOT EXISTS idx_user_notifications_sse_watermark
      ON user_notifications (user_id, created_at ASC, id);
    `);

    await client.query(`
      ALTER TABLE user_notification_preferences
        ADD COLUMN IF NOT EXISTS in_app_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS email_enabled BOOLEAN NOT NULL DEFAULT FALSE;
    `);

    await client.query(`
      ALTER TABLE notification_campaigns
        ADD COLUMN IF NOT EXISTS recurrence_rule TEXT NOT NULL DEFAULT 'none',
        ADD COLUMN IF NOT EXISTS last_run_at TIMESTAMPTZ,
        ADD COLUMN IF NOT EXISTS opened_count INTEGER NOT NULL DEFAULT 0;

      CREATE INDEX IF NOT EXISTS idx_notif_campaigns_due
      ON notification_campaigns (delivery_status, scheduled_at)
      WHERE delivery_status = 'scheduled';
    `);

    await client.query(`
      ALTER TABLE products
        ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;

      CREATE INDEX IF NOT EXISTS idx_products_expiry_active
      ON products (status, expires_at, created_at)
      WHERE status = 'active';
    `);

    await client.query(`
      ALTER TABLE users
        ADD COLUMN IF NOT EXISTS last_login_ua TEXT,
        ADD COLUMN IF NOT EXISTS last_login_ip TEXT;
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_user_wishlists_product_user
      ON user_wishlists (product_id, user_id);
    `).catch(() => {});

    await client.query("COMMIT");
    console.log("NOTIFICATIONS V4 MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("NOTIFICATIONS V4 MIGRATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

async function migrateDown() {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    await client.query(`
      DROP INDEX IF EXISTS idx_products_expiry_active;
      DROP INDEX IF EXISTS idx_notif_campaigns_due;
      DROP INDEX IF EXISTS idx_user_notifications_sse_watermark;
      DROP INDEX IF EXISTS idx_user_notifications_campaign_opened;

      ALTER TABLE users
        DROP COLUMN IF EXISTS last_login_ip,
        DROP COLUMN IF EXISTS last_login_ua;

      ALTER TABLE products
        DROP COLUMN IF EXISTS expires_at;

      ALTER TABLE notification_campaigns
        DROP COLUMN IF EXISTS opened_count,
        DROP COLUMN IF EXISTS last_run_at,
        DROP COLUMN IF EXISTS recurrence_rule;

      ALTER TABLE user_notification_preferences
        DROP COLUMN IF EXISTS email_enabled,
        DROP COLUMN IF EXISTS in_app_enabled;

      ALTER TABLE user_notifications
        DROP COLUMN IF EXISTS opened_at,
        DROP COLUMN IF EXISTS delivery_status,
        DROP COLUMN IF EXISTS delivered_at,
        DROP COLUMN IF EXISTS campaign_id,
        DROP COLUMN IF EXISTS sender_id;
    `);
    await client.query("COMMIT");
    console.log("NOTIFICATIONS V4 ROLLBACK COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("NOTIFICATIONS V4 ROLLBACK FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

if (isDown) {
  migrateDown();
} else {
  migrateUp();
}
