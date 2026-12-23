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

    // 1. Extend existing user_notification_preferences with sound, vibration,
    //    lock-screen privacy (hide message previews), and quiet hours.
    await client.query(`
      ALTER TABLE user_notification_preferences
        ADD COLUMN IF NOT EXISTS sound_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS vibration_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS hide_message_previews BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS quiet_hours_enabled BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS quiet_hours_start TEXT NOT NULL DEFAULT '22:00',
        ADD COLUMN IF NOT EXISTS quiet_hours_end TEXT NOT NULL DEFAULT '07:00';
    `);

    // 2. Extend existing notification_delivery_logs with human-readable error_message
    await client.query(`
      ALTER TABLE notification_delivery_logs
        ADD COLUMN IF NOT EXISTS error_message TEXT;
    `);

    // 3. Fast index for delta sync (?since=...) and ordered history pagination
    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_user_notifications_user_created
      ON user_notifications (user_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_notif_delivery_logs_attempted
      ON notification_delivery_logs (attempted_at DESC);
    `);

    await client.query("COMMIT");
    console.log("Notifications v3 migration applied successfully.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Notifications v3 migration failed:", err);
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
      DROP INDEX IF EXISTS idx_notif_delivery_logs_attempted;
      DROP INDEX IF EXISTS idx_user_notifications_user_created;
      ALTER TABLE notification_delivery_logs DROP COLUMN IF EXISTS error_message;
      ALTER TABLE user_notification_preferences
        DROP COLUMN IF EXISTS quiet_hours_end,
        DROP COLUMN IF EXISTS quiet_hours_start,
        DROP COLUMN IF EXISTS quiet_hours_enabled,
        DROP COLUMN IF EXISTS hide_message_previews,
        DROP COLUMN IF EXISTS vibration_enabled,
        DROP COLUMN IF EXISTS sound_enabled;
    `);
    await client.query("COMMIT");
    console.log("Notifications v3 migration rolled back cleanly.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Notifications v3 rollback failed:", err);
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
