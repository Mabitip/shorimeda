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
      CREATE TABLE IF NOT EXISTS advertisements (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        slogan TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        image_url TEXT NOT NULL,
        mobile_image_url TEXT,
        destination_url TEXT NOT NULL DEFAULT '/discover',
        button_text TEXT NOT NULL DEFAULT 'Explore Now',
        display_style TEXT NOT NULL DEFAULT 'hero_banner' CHECK (
          display_style IN (
            'hero_banner',
            'minimal_banner',
            'split_card',
            'compact_card',
            'full_campaign_banner',
            'category_promo',
            'product_promo',
            'floating_card'
          )
        ),
        design_config JSONB NOT NULL DEFAULT '{}'::jsonb,
        placement TEXT NOT NULL DEFAULT 'HOME_TOP' CHECK (
          placement IN (
            'HOME_TOP',
            'HOME_PROMO',
            'BETWEEN_LISTINGS',
            'RENT_SECTION',
            'BUY_SECTION',
            'EXPLORE_SECTION',
            'CATEGORY_PAGE',
            'DISCOVERY_SECTION',
            'SEARCH_RESULTS'
          )
        ),
        target_audience JSONB NOT NULL DEFAULT '{"audience":"all","locations":[],"categories":[]}'::jsonb,
        status TEXT NOT NULL DEFAULT 'draft' CHECK (
          status IN (
            'draft',
            'pending_approval',
            'scheduled',
            'active',
            'paused',
            'expired',
            'archived'
          )
        ),
        priority INTEGER NOT NULL DEFAULT 5,
        display_order INTEGER NOT NULL DEFAULT 0,
        start_at TIMESTAMPTZ,
        end_at TIMESTAMPTZ,
        timezone TEXT NOT NULL DEFAULT 'Africa/Addis_Ababa',
        created_by TEXT,
        updated_by TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_advertisements_status_placement
      ON advertisements (status, placement, priority DESC, display_order ASC, created_at DESC);
      CREATE INDEX IF NOT EXISTS idx_advertisements_schedule
      ON advertisements (status, start_at, end_at);
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS advertisement_analytics (
        id TEXT PRIMARY KEY,
        advertisement_id TEXT NOT NULL REFERENCES advertisements(id) ON DELETE CASCADE,
        event_type TEXT NOT NULL CHECK (event_type IN ('impression', 'click')),
        user_id TEXT,
        session_id TEXT NOT NULL,
        placement TEXT NOT NULL DEFAULT 'HOME_TOP',
        event_date DATE NOT NULL DEFAULT CURRENT_DATE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS uq_ad_daily_impression
      ON advertisement_analytics (
        advertisement_id,
        COALESCE(user_id, session_id),
        placement,
        event_date
      )
      WHERE event_type = 'impression';

      CREATE INDEX IF NOT EXISTS idx_ad_analytics_ad_date
      ON advertisement_analytics (advertisement_id, event_type, event_date DESC);

      CREATE INDEX IF NOT EXISTS idx_ad_analytics_placement_created
      ON advertisement_analytics (placement, event_type, created_at DESC);
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS advertisement_settings (
        id TEXT PRIMARY KEY DEFAULT 'default',
        max_ads_per_placement INTEGER NOT NULL DEFAULT 5,
        rotation_interval_seconds INTEGER NOT NULL DEFAULT 5,
        auto_activate_scheduled BOOLEAN NOT NULL DEFAULT TRUE,
        auto_expire_ended BOOLEAN NOT NULL DEFAULT TRUE,
        enable_floating_promo BOOLEAN NOT NULL DEFAULT TRUE,
        analytics_retention_days INTEGER NOT NULL DEFAULT 90,
        require_approval BOOLEAN NOT NULL DEFAULT FALSE,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query(`
      INSERT INTO advertisement_settings (id)
      VALUES ('default')
      ON CONFLICT (id) DO NOTHING;
    `);

    const countRes = await client.query(`SELECT COUNT(*)::int AS total FROM advertisements`);
    if ((countRes.rows[0]?.total ?? 0) === 0) {
      const seeds = [
        {
          id: "ad_timket_hero",
          title: "Timket & Wedding Kemis Collection",
          slogan: "Handwoven Ethiopian Heritage, Ready to Wear",
          description: "Discover artisan-crafted Tilf embroidery and ceremonial Netela sets from master weavers.",
          image_url: "/assets/images/products/timket_banner.jpg",
          mobile_image_url: "/assets/images/products/timket_banner.jpg",
          destination_url: "/discover",
          button_text: "Explore Now",
          display_style: "hero_banner",
          placement: "HOME_TOP",
          priority: 10,
          display_order: 1,
          design_config: {
            presetTheme: "shiromeda_green_gold",
            textAlign: "left",
            imagePosition: "background",
            textPosition: "left",
            backgroundColor: "#0E4B30",
            textColor: "#FFFFFF",
            buttonColor: "#D99B26",
            buttonTextColor: "#1B1B1B",
            borderRadius: 18,
            overlayIntensity: 0.45,
            bannerHeight: 196,
            focalPointX: 0.5,
            focalPointY: 0.35,
            badgeText: "TIMKET SPECIAL",
          },
          target_audience: { audience: "all", locations: [], categories: [] },
        },
        {
          id: "ad_rent_gondar_split",
          title: "Rent Royal Gondar Kemis",
          slogan: "Luxury Ceremonial Attire From 1,200 ETB / Day",
          description: "Reserve authentic hand-embroidered wedding and holiday wear with verified local artisans.",
          image_url: "/assets/images/products/gondar_kemis.jpg",
          mobile_image_url: "/assets/images/products/gondar_kemis.jpg",
          destination_url: "/discover?listingType=RENT",
          button_text: "Rent Now",
          display_style: "split_card",
          placement: "RENT_SECTION",
          priority: 9,
          display_order: 1,
          design_config: {
            presetTheme: "elegant_white",
            textAlign: "left",
            imagePosition: "right",
            textPosition: "left",
            backgroundColor: "#FFFFFF",
            textColor: "#202820",
            buttonColor: "#0E4B30",
            buttonTextColor: "#FFFFFF",
            borderRadius: 16,
            overlayIntensity: 0.12,
            bannerHeight: 152,
            focalPointX: 0.5,
            focalPointY: 0.25,
            badgeText: "RENTAL FEATURE",
          },
          target_audience: { audience: "rental_interested", locations: [], categories: [] },
        },
        {
          id: "ad_buy_jewelry_compact",
          title: "Handcrafted Ethiopian Filigree",
          slogan: "Timeless Gold & Silver Cultural Jewelry",
          description: "Own heirloom-grade Aksumite pendants and bracelets crafted for everyday elegance.",
          image_url: "/assets/images/products/filigree_necklace.jpg",
          mobile_image_url: "/assets/images/products/filigree_necklace.jpg",
          destination_url: "/discover?listingType=SALE",
          button_text: "Buy Now",
          display_style: "compact_card",
          placement: "BUY_SECTION",
          priority: 8,
          display_order: 1,
          design_config: {
            presetTheme: "ethiopian_heritage",
            textAlign: "left",
            imagePosition: "left",
            textPosition: "right",
            backgroundColor: "#FAF7F0",
            textColor: "#202820",
            buttonColor: "#D99B26",
            buttonTextColor: "#1B1B1B",
            borderRadius: 16,
            overlayIntensity: 0.1,
            bannerHeight: 128,
            focalPointX: 0.5,
            focalPointY: 0.5,
            badgeText: "BUY DIRECT",
          },
          target_audience: { audience: "sale_interested", locations: [], categories: [] },
        },
        {
          id: "ad_home_promo_campaign",
          title: "Support Master Weavers Across Ethiopia",
          slogan: "Zero-Middleman Traditional Fashion",
          description: "Shop directly from Addis Ababa, Gondar, Raya, and Wollo craftspeople.",
          image_url: "/assets/images/products/raya_kemis.jpg",
          mobile_image_url: "/assets/images/products/raya_kemis.jpg",
          destination_url: "/discover",
          button_text: "Discover More",
          display_style: "full_campaign_banner",
          placement: "HOME_PROMO",
          priority: 7,
          display_order: 1,
          design_config: {
            presetTheme: "premium_dark",
            textAlign: "center",
            imagePosition: "background",
            textPosition: "center",
            backgroundColor: "#162920",
            textColor: "#FFFFFF",
            buttonColor: "#D99B26",
            buttonTextColor: "#1B1B1B",
            borderRadius: 18,
            overlayIntensity: 0.58,
            bannerHeight: 168,
            focalPointX: 0.5,
            focalPointY: 0.3,
            badgeText: "ARTISAN SPOTLIGHT",
          },
          target_audience: { audience: "all", locations: [], categories: [] },
        },
      ];

      for (const s of seeds) {
        await client.query(
          `INSERT INTO advertisements (
             id, title, slogan, description, image_url, mobile_image_url,
             destination_url, button_text, display_style, design_config,
             placement, target_audience, status, priority, display_order,
             start_at, end_at, timezone, created_by
           ) VALUES (
             $1, $2, $3, $4, $5, $6,
             $7, $8, $9, $10::jsonb,
             $11, $12::jsonb, 'active', $13, $14,
             NOW() - INTERVAL '1 hour', NOW() + INTERVAL '90 days', 'Africa/Addis_Ababa', 'admin_seed'
           )`,
          [
            s.id,
            s.title,
            s.slogan,
            s.description,
            s.image_url,
            s.mobile_image_url,
            s.destination_url,
            s.button_text,
            s.display_style,
            JSON.stringify(s.design_config),
            s.placement,
            JSON.stringify(s.target_audience),
            s.priority,
            s.display_order,
          ]
        );
      }
    }

    await client.query("COMMIT");
    console.log("ADVERTISEMENTS MIGRATION COMPLETE");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("ADVERTISEMENTS MIGRATION FAILED:", err);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

run();
