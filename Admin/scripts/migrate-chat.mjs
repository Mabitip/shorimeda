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

    // Presence & notification token columns on users (strictly privacy-controlled)
    await client.query(`
      ALTER TABLE users
        ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMPTZ,
        ADD COLUMN IF NOT EXISTS show_online_status BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS device_fcm_tokens JSONB NOT NULL DEFAULT '[]'::jsonb;
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS conversations (
        id TEXT PRIMARY KEY,
        buyer_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        vendor_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        product_id TEXT REFERENCES products(id) ON DELETE SET NULL,
        last_message_id TEXT,
        last_message_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT chk_conversations_distinct_users CHECK (buyer_id <> vendor_id)
      );

      CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_unique_triplet
        ON conversations (buyer_id, vendor_id, product_id);
      CREATE INDEX IF NOT EXISTS idx_conversations_buyer_activity
        ON conversations (buyer_id, last_message_at DESC);
      CREATE INDEX IF NOT EXISTS idx_conversations_vendor_activity
        ON conversations (vendor_id, last_message_at DESC);

      CREATE TABLE IF NOT EXISTS conversation_participants (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        muted BOOLEAN NOT NULL DEFAULT FALSE,
        archived BOOLEAN NOT NULL DEFAULT FALSE,
        blocked BOOLEAN NOT NULL DEFAULT FALSE,
        last_read_message_id TEXT,
        last_read_at TIMESTAMPTZ,
        typing_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE (conversation_id, user_id)
      );

      CREATE INDEX IF NOT EXISTS idx_conv_participants_user
        ON conversation_participants (user_id, archived, muted);

      CREATE TABLE IF NOT EXISTS messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
        sender_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        message_type TEXT NOT NULL DEFAULT 'text',
        message_text TEXT NOT NULL DEFAULT '',
        attachment_metadata JSONB NOT NULL DEFAULT '[]'::jsonb,
        reply_to_message_id TEXT REFERENCES messages(id) ON DELETE SET NULL,
        client_message_id TEXT,
        delivery_status TEXT NOT NULL DEFAULT 'sent',
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        deleted_at TIMESTAMPTZ
      );

      CREATE UNIQUE INDEX IF NOT EXISTS idx_messages_client_dedupe
        ON messages (conversation_id, sender_id, client_message_id)
        WHERE client_message_id IS NOT NULL;
      CREATE INDEX IF NOT EXISTS idx_messages_conv_created
        ON messages (conversation_id, created_at DESC);

      CREATE TABLE IF NOT EXISTS message_attachments (
        id TEXT PRIMARY KEY,
        message_id TEXT NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
        file_url TEXT NOT NULL,
        file_type TEXT NOT NULL,
        file_size INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS user_blocks (
        id TEXT PRIMARY KEY,
        blocker_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        blocked_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE (blocker_id, blocked_id)
      );

      CREATE TABLE IF NOT EXISTS message_reports (
        id TEXT PRIMARY KEY,
        reporter_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
        message_id TEXT REFERENCES messages(id) ON DELETE SET NULL,
        reported_user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        reason TEXT NOT NULL,
        details TEXT,
        status TEXT NOT NULL DEFAULT 'open',
        reviewed_by_admin_id TEXT REFERENCES admin_users(id) ON DELETE SET NULL,
        resolution_notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE INDEX IF NOT EXISTS idx_message_reports_status
        ON message_reports (status, created_at DESC);
    `);

    await client.query("COMMIT");
    console.log("CHAT MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("CHAT MIGRATION FAILED:", err);
    process.exit(1);
  } finally {
    client.release();
    await pool.end();
  }
}

run();
