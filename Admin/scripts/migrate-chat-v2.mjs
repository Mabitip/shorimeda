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

    // 1. Privacy controls on users (reusing existing show_online_status & last_active_at)
    await client.query(`
      ALTER TABLE users
        ADD COLUMN IF NOT EXISTS show_last_seen BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS read_receipts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
        ADD COLUMN IF NOT EXISTS allow_messages_from TEXT NOT NULL DEFAULT 'everyone';
    `);

    // 2. Pinning, mark-as-unread, and per-user inbox deletion on conversation_participants
    await client.query(`
      ALTER TABLE conversation_participants
        ADD COLUMN IF NOT EXISTS is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS marked_unread BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

      CREATE INDEX IF NOT EXISTS idx_conv_participants_pin
        ON conversation_participants (user_id, is_pinned, archived);
    `);

    // 3. Edit, pin, forward, and delete-for-me support on messages
    await client.query(`
      ALTER TABLE messages
        ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ,
        ADD COLUMN IF NOT EXISTS is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS deleted_for_user_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
        ADD COLUMN IF NOT EXISTS forwarded_from_id TEXT REFERENCES messages(id) ON DELETE SET NULL;

      CREATE INDEX IF NOT EXISTS idx_messages_pinned
        ON messages (conversation_id, is_pinned)
        WHERE is_pinned = TRUE;
    `);

    // 4. Media metadata on message_attachments (thumbnails + voice/video duration)
    await client.query(`
      ALTER TABLE message_attachments
        ADD COLUMN IF NOT EXISTS thumbnail_url TEXT,
        ADD COLUMN IF NOT EXISTS duration_seconds INTEGER;
    `);

    // 5. Emoji reactions per message
    await client.query(`
      CREATE TABLE IF NOT EXISTS message_reactions (
        id TEXT PRIMARY KEY,
        message_id TEXT NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        reaction TEXT NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE (message_id, user_id, reaction)
      );

      CREATE INDEX IF NOT EXISTS idx_message_reactions_msg
        ON message_reactions (message_id);
    `);

    // 6. Seller customizable saved replies
    await client.query(`
      CREATE TABLE IF NOT EXISTS seller_saved_replies (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE INDEX IF NOT EXISTS idx_seller_saved_replies_user
        ON seller_saved_replies (user_id, sort_order, created_at DESC);
    `);

    await client.query("COMMIT");
    console.log("Chat v2 migration applied successfully.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Chat v2 migration failed:", err);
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
      DROP TABLE IF EXISTS seller_saved_replies;
      DROP TABLE IF EXISTS message_reactions;
      ALTER TABLE message_attachments
        DROP COLUMN IF EXISTS duration_seconds,
        DROP COLUMN IF EXISTS thumbnail_url;
      ALTER TABLE messages
        DROP COLUMN IF EXISTS forwarded_from_id,
        DROP COLUMN IF EXISTS deleted_for_user_ids,
        DROP COLUMN IF EXISTS is_pinned,
        DROP COLUMN IF EXISTS edited_at;
      ALTER TABLE conversation_participants
        DROP COLUMN IF EXISTS deleted_at,
        DROP COLUMN IF EXISTS marked_unread,
        DROP COLUMN IF EXISTS is_pinned;
      ALTER TABLE users
        DROP COLUMN IF EXISTS allow_messages_from,
        DROP COLUMN IF EXISTS read_receipts_enabled,
        DROP COLUMN IF EXISTS show_last_seen;
    `);
    await client.query("COMMIT");
    console.log("Chat v2 migration rolled back cleanly.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Chat v2 rollback failed:", err);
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
