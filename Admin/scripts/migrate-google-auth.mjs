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

    // 1. Allow Google Sign-In users without a phone number yet while preserving
    //    uniqueness on non-null phone numbers and preserving all existing rows.
    await client.query(`
      ALTER TABLE users
        ALTER COLUMN phone DROP NOT NULL;

      ALTER TABLE users
        ADD COLUMN IF NOT EXISTS email_verified BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
        ADD COLUMN IF NOT EXISTS auth_provider TEXT NOT NULL DEFAULT 'local',
        ADD COLUMN IF NOT EXISTS last_login_at TIMESTAMPTZ;

      UPDATE users
      SET email_verified = TRUE,
          phone_verified = CASE WHEN phone IS NOT NULL AND phone <> '' THEN TRUE ELSE FALSE END
      WHERE is_verified = TRUE AND email_verified = FALSE;
    `);

    // 2. OAuth identity linkage table supporting multiple providers cleanly
    await client.query(`
      CREATE TABLE IF NOT EXISTS user_oauth_identities (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        provider TEXT NOT NULL,
        provider_user_id TEXT NOT NULL,
        verified_email TEXT NOT NULL,
        profile_image_url TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        last_login_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE (provider, provider_user_id)
      );

      CREATE INDEX IF NOT EXISTS idx_user_oauth_identities_user_id
        ON user_oauth_identities (user_id);

      CREATE INDEX IF NOT EXISTS idx_user_oauth_identities_provider_email
        ON user_oauth_identities (provider, LOWER(verified_email));
    `);

    await client.query("COMMIT");
    console.log("Google OAuth identity migration applied successfully.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Google OAuth migration failed:", err);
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
      DROP INDEX IF EXISTS idx_user_oauth_identities_provider_email;
      DROP INDEX IF EXISTS idx_user_oauth_identities_user_id;
      DROP TABLE IF EXISTS user_oauth_identities;
    `);
    await client.query("COMMIT");
    console.log("Google OAuth identity table rolled back cleanly.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Google OAuth rollback failed:", err);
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
