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

    // 1. Extend user_notifications with category, priority, deep linking, and event deduplication
    await client.query(`
      ALTER TABLE user_notifications
        ADD COLUMN IF NOT EXISTS category TEXT NOT NULL DEFAULT 'system',
        ADD COLUMN IF NOT EXISTS priority TEXT NOT NULL DEFAULT 'normal',
        ADD COLUMN IF NOT EXISTS deep_link TEXT,
        ADD COLUMN IF NOT EXISTS image_url TEXT,
        ADD COLUMN IF NOT EXISTS event_key TEXT,
        ADD COLUMN IF NOT EXISTS read_at TIMESTAMPTZ,
        ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;
    `);

    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_user_notifications_event_key
      ON user_notifications (user_id, event_key)
      WHERE event_key IS NOT NULL;
      CREATE INDEX IF NOT EXISTS idx_user_notifications_category_read
      ON user_notifications (user_id, category, is_read, created_at DESC);
    `);

    // 2. Per-user notification preferences
    await client.query(`
      CREATE TABLE IF NOT EXISTS user_notification_preferences (
        user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
        push_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        message_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        wallet_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        order_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        rental_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        product_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        promotion_enabled BOOLEAN NOT NULL DEFAULT FALSE,
        system_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // 3. Multi-device FCM token registry
    await client.query(`
      CREATE TABLE IF NOT EXISTS user_devices (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        fcm_token TEXT NOT NULL UNIQUE,
        platform TEXT NOT NULL DEFAULT 'android',
        device_name TEXT,
        is_active BOOLEAN NOT NULL DEFAULT TRUE,
        last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_user_devices_user_active
      ON user_devices (user_id, is_active);
    `);

    // 4. Extend notification_campaigns with targeting, channels, deep linking, expiration, metrics
    await client.query(`
      ALTER TABLE notification_campaigns
        ADD COLUMN IF NOT EXISTS audience_config JSONB NOT NULL DEFAULT '{}'::jsonb,
        ADD COLUMN IF NOT EXISTS deep_link TEXT,
        ADD COLUMN IF NOT EXISTS image_url TEXT,
        ADD COLUMN IF NOT EXISTS priority TEXT NOT NULL DEFAULT 'normal',
        ADD COLUMN IF NOT EXISTS channels JSONB NOT NULL DEFAULT '["in_app","push"]'::jsonb,
        ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ,
        ADD COLUMN IF NOT EXISTS sent_count INTEGER NOT NULL DEFAULT 0,
        ADD COLUMN IF NOT EXISTS failed_count INTEGER NOT NULL DEFAULT 0,
        ADD COLUMN IF NOT EXISTS created_by TEXT REFERENCES admin_users(id) ON DELETE SET NULL,
        ADD COLUMN IF NOT EXISTS dispatched_at TIMESTAMPTZ;
    `);

    // 5. Delivery audit logs
    await client.query(`
      CREATE TABLE IF NOT EXISTS notification_delivery_logs (
        id TEXT PRIMARY KEY,
        notification_id TEXT REFERENCES user_notifications(id) ON DELETE CASCADE,
        campaign_id TEXT REFERENCES notification_campaigns(id) ON DELETE CASCADE,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        device_id TEXT REFERENCES user_devices(id) ON DELETE SET NULL,
        delivery_status TEXT NOT NULL,
        provider_message_id TEXT,
        error_code TEXT,
        attempted_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_notif_delivery_campaign
      ON notification_delivery_logs (campaign_id, delivery_status);
      CREATE INDEX IF NOT EXISTS idx_notif_delivery_user
      ON notification_delivery_logs (user_id, attempted_at DESC);
    `);

    await client.query("COMMIT");
    console.log("NOTIFICATIONS V2 MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("NOTIFICATIONS V2 MIGRATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
