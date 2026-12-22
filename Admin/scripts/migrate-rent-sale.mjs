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
      ALTER TABLE products
        ADD COLUMN IF NOT EXISTS currency TEXT NOT NULL DEFAULT 'ETB',
        ADD COLUMN IF NOT EXISTS security_deposit NUMERIC(12, 2),
        ADD COLUMN IF NOT EXISTS minimum_rental_duration TEXT,
        ADD COLUMN IF NOT EXISTS maximum_rental_duration TEXT,
        ADD COLUMN IF NOT EXISTS rental_terms TEXT,
        ADD COLUMN IF NOT EXISTS delivery_options TEXT DEFAULT 'Pickup & Delivery',
        ADD COLUMN IF NOT EXISTS availability_status TEXT NOT NULL DEFAULT 'available';
    `);

    // Add listing_type / rental consistency constraint safely if not already present
    await client.query(`
      DO $$
      BEGIN
        IF NOT EXISTS (
          SELECT 1 FROM pg_constraint WHERE conname = 'chk_products_listing_type'
        ) THEN
          ALTER TABLE products
            ADD CONSTRAINT chk_products_listing_type
            CHECK (LOWER(listing_type) IN ('rent', 'buy', 'sale'));
        END IF;
      END$$;
    `);

    // Enrich existing 3 rental listings with realistic Ethiopian rental terms & deposits
    await client.query(`
      UPDATE products
      SET
        security_deposit = 2500,
        minimum_rental_duration = '1 day',
        maximum_rental_duration = '14 days',
        rental_terms = 'Dry clean return or cleaning service included. Valid Ethiopian ID required at pickup.',
        delivery_options = 'Pickup & Addis Ababa Delivery',
        availability_status = 'available'
      WHERE id IN ('sample-1', 'sample-3', 'sample-10')
        AND security_deposit IS NULL;
    `);

    // Ensure sale listings stay clean without rental period
    await client.query(`
      UPDATE products
      SET
        rent_period = NULL,
        delivery_options = COALESCE(delivery_options, 'Pickup & Nationwide Delivery'),
        availability_status = COALESCE(availability_status, 'available')
      WHERE LOWER(listing_type) IN ('buy', 'sale');
    `);

    await client.query("COMMIT");

    const summary = await client.query(`
      SELECT
        COUNT(*)::int AS total,
        COUNT(*) FILTER (WHERE LOWER(listing_type) = 'rent')::int AS rentals,
        COUNT(*) FILTER (WHERE LOWER(listing_type) IN ('buy', 'sale'))::int AS sales
      FROM products
    `);
    console.log("MIGRATION COMPLETE:", JSON.stringify(summary.rows[0]));
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("MIGRATION FAILED:", err);
    process.exit(1);
  } finally {
    client.release();
    await pool.end();
  }
}

run();
