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

const isDown = process.argv.includes("--down");

async function run() {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    if (isDown) {
      await client.query(`
        DROP TABLE IF EXISTS support_tickets;
        DROP TABLE IF EXISTS auth_otps;
        DROP TABLE IF EXISTS user_settings;
        DROP TABLE IF EXISTS user_recently_viewed;
        DROP TABLE IF EXISTS user_wishlists;
        DROP TABLE IF EXISTS uploaded_media;
      `);
      await client.query("COMMIT");
      console.log("Marketplace complete rollback applied.");
      return;
    }

    await client.query(`
      ALTER TABLE users
        ADD COLUMN IF NOT EXISTS bio TEXT;

      ALTER TABLE products
        ADD COLUMN IF NOT EXISTS seller_phone TEXT,
        ADD COLUMN IF NOT EXISTS target_audience TEXT,
        ADD COLUMN IF NOT EXISTS product_type TEXT,
        ADD COLUMN IF NOT EXISTS idempotency_key TEXT;

      CREATE UNIQUE INDEX IF NOT EXISTS idx_products_seller_idempotency
        ON products(seller_id, idempotency_key)
        WHERE idempotency_key IS NOT NULL;

      CREATE TABLE IF NOT EXISTS uploaded_media (
        id TEXT PRIMARY KEY,
        owner_id TEXT,
        scope TEXT NOT NULL DEFAULT 'product',
        mime_type TEXT NOT NULL,
        size_bytes INTEGER NOT NULL,
        file_name TEXT,
        content BYTEA NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_uploaded_media_scope
        ON uploaded_media(scope, created_at DESC);

      CREATE TABLE IF NOT EXISTS user_wishlists (
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        product_id TEXT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        PRIMARY KEY (user_id, product_id)
      );
      CREATE INDEX IF NOT EXISTS idx_user_wishlists_user
        ON user_wishlists(user_id, created_at DESC);

      CREATE TABLE IF NOT EXISTS user_recently_viewed (
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        product_id TEXT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
        viewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        PRIMARY KEY (user_id, product_id)
      );
      CREATE INDEX IF NOT EXISTS idx_user_recently_viewed_user
        ON user_recently_viewed(user_id, viewed_at DESC);

      CREATE TABLE IF NOT EXISTS user_settings (
        user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
        profile_visibility TEXT NOT NULL DEFAULT 'public',
        show_phone_on_listings BOOLEAN NOT NULL DEFAULT TRUE,
        show_location BOOLEAN NOT NULL DEFAULT TRUE,
        location_visibility TEXT NOT NULL DEFAULT 'city_only',
        notification_privacy BOOLEAN NOT NULL DEFAULT FALSE,
        preferred_language TEXT NOT NULL DEFAULT 'en',
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auth_otps (
        id TEXT PRIMARY KEY,
        user_id TEXT REFERENCES users(id) ON DELETE CASCADE,
        identifier TEXT NOT NULL,
        purpose TEXT NOT NULL,
        code_hash TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        max_attempts INTEGER NOT NULL DEFAULT 5,
        verified_at TIMESTAMPTZ,
        reset_token TEXT,
        expires_at TIMESTAMPTZ NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auth_otps_identifier
        ON auth_otps(identifier, purpose, created_at DESC);

      CREATE TABLE IF NOT EXISTS support_tickets (
        id TEXT PRIMARY KEY,
        user_id TEXT REFERENCES users(id) ON DELETE SET NULL,
        category TEXT NOT NULL,
        subject TEXT NOT NULL,
        description TEXT NOT NULL,
        reference_id TEXT,
        status TEXT NOT NULL DEFAULT 'open',
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query("COMMIT");
    console.log("Marketplace complete migration applied successfully.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Migration failed:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
