import fs from "node:fs";
import path from "node:path";
import { Pool } from "pg";

function loadEnvLocal() {
  const envPath = path.resolve(process.cwd(), ".env.local");
  if (!fs.existsSync(envPath)) return;
  for (const line of fs.readFileSync(envPath, "utf8").split(/\r?\n/)) {
    const t = line.trim();
    if (!t || t.startsWith("#")) continue;
    const i = t.indexOf("=");
    if (i > 0 && !process.env[t.slice(0, i).trim()]) {
      process.env[t.slice(0, i).trim()] = t.slice(i + 1).trim();
    }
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

    // Try enabling pg_trgm for fast substring ILIKE search
    let hasTrgm = false;
    try {
      await client.query("CREATE EXTENSION IF NOT EXISTS pg_trgm");
      hasTrgm = true;
    } catch {
      console.log("pg_trgm extension not permitted; falling back to FTS GIN index.");
    }

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_products_feed_listing
      ON products (status, LOWER(listing_type), availability_status, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_products_category_listing
      ON products (category_id, LOWER(listing_type), created_at DESC)
      WHERE status = 'active';

      CREATE INDEX IF NOT EXISTS idx_products_seller_created
      ON products (seller_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_products_search_fts
      ON products USING GIN (
        to_tsvector(
          'simple',
          COALESCE(title, '') || ' ' || COALESCE(location, '') || ' ' || COALESCE(region, '') || ' ' || COALESCE(city, '')
        )
      );

      CREATE INDEX IF NOT EXISTS idx_wallet_tx_user_created
      ON wallet_transactions (user_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_orders_customer_created
      ON orders (customer_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_orders_seller_created
      ON orders (seller_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_orders_status_created
      ON orders (order_status, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_categories_active_sort
      ON categories (is_active, sort_order, name);

      CREATE INDEX IF NOT EXISTS idx_users_status_created
      ON users (status, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_ad_analytics_event_ad
      ON advertisement_analytics (advertisement_id, event_type);

      CREATE INDEX IF NOT EXISTS idx_user_notifications_user_created
      ON user_notifications (user_id, is_read, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_user_notifications_category
      ON user_notifications (user_id, category, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_conversations_buyer_last
      ON conversations (buyer_id, last_message_at DESC);

      CREATE INDEX IF NOT EXISTS idx_conversations_vendor_last
      ON conversations (vendor_id, last_message_at DESC);

      CREATE INDEX IF NOT EXISTS idx_messages_conv_created
      ON messages (conversation_id, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_messages_conv_updated
      ON messages (conversation_id, GREATEST(created_at, updated_at) ASC);

      CREATE INDEX IF NOT EXISTS idx_topup_requests_user_status
      ON wallet_topup_requests (user_id, verification_status, created_at DESC);

      CREATE INDEX IF NOT EXISTS idx_products_id_active
      ON products (id, status);
    `);

    if (hasTrgm) {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_products_title_trgm
        ON products USING GIN (title gin_trgm_ops);
        CREATE INDEX IF NOT EXISTS idx_products_location_trgm
        ON products USING GIN (location gin_trgm_ops);
      `);
    }

    await client.query("COMMIT");
    console.log("DB INDEX OPTIMIZATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("DB INDEX OPTIMIZATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
