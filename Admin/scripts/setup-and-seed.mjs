import fs from "node:fs";
import path from "node:path";
import bcrypt from "bcryptjs";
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
  console.error("DATABASE_URL missing. Set it in Admin/.env.local");
  process.exit(1);
}

const ADMIN_EMAIL = process.env.SEED_ADMIN_EMAIL || "admin@shiromeda.et";
const ADMIN_PASSWORD = process.env.SEED_ADMIN_PASSWORD || "Shiromeda@2026!";
const SAMPLE_USER_PASSWORD = process.env.SEED_USER_PASSWORD || "User@2026!";

const pool = new Pool({
  connectionString: dbUrl,
  ssl: { rejectUnauthorized: false },
});

const SUPER_ADMIN_PERMISSIONS = [
  "dashboard:view",
  "users:read",
  "users:write",
  "users:delete",
  "products:read",
  "products:write",
  "products:approve",
  "products:delete",
  "categories:read",
  "categories:write",
  "orders:read",
  "orders:write",
  "orders:refund",
  "wallets:read",
  "wallets:adjust",
  "payments:read",
  "payments:investigate",
  "posting_fees:read",
  "posting_fees:write",
  "locations:read",
  "locations:write",
  "reports:read",
  "reports:moderate",
  "notifications:read",
  "notifications:send",
  "content:read",
  "content:write",
  "admins:read",
  "admins:write",
  "audit_logs:read",
  "settings:read",
  "settings:write",
];

async function run() {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    // 1. Create Schema Tables
    await client.query(`
      CREATE TABLE IF NOT EXISTS admin_users (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL,
        permissions JSONB NOT NULL DEFAULT '[]'::jsonb,
        status TEXT NOT NULL DEFAULT 'active',
        avatar_url TEXT,
        last_login_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        username TEXT,
        email TEXT NOT NULL UNIQUE,
        phone TEXT NOT NULL UNIQUE,
        password_hash TEXT,
        avatar_url TEXT,
        location TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        is_verified BOOLEAN NOT NULL DEFAULT TRUE,
        wallet_balance_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
        admin_notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS user_activities (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        action TEXT NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS categories (
        id TEXT PRIMARY KEY,
        slug TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        name_am TEXT,
        name_om TEXT,
        name_ti TEXT,
        icon TEXT,
        image_url TEXT,
        parent_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_active BOOLEAN NOT NULL DEFAULT TRUE
      );

      CREATE TABLE IF NOT EXISTS locations (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        level TEXT NOT NULL,
        parent_id TEXT REFERENCES locations(id) ON DELETE SET NULL,
        is_active BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS products (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        price_etb NUMERIC(12, 2) NOT NULL,
        listing_type TEXT NOT NULL DEFAULT 'buy',
        rent_period TEXT,
        category_id TEXT NOT NULL REFERENCES categories(id),
        seller_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        location TEXT NOT NULL,
        region TEXT,
        city TEXT,
        sub_city TEXT,
        occasion TEXT DEFAULT 'All',
        condition TEXT NOT NULL DEFAULT 'New',
        quantity INTEGER NOT NULL DEFAULT 1,
        sizes JSONB NOT NULL DEFAULT '[]'::jsonb,
        colors JSONB NOT NULL DEFAULT '[]'::jsonb,
        material TEXT,
        brand TEXT,
        images JSONB NOT NULL DEFAULT '[]'::jsonb,
        thumbnail_url TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        rejection_reason TEXT,
        views_count INTEGER NOT NULL DEFAULT 0,
        rating NUMERIC(3, 2) NOT NULL DEFAULT 4.8,
        review_count INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS orders (
        id TEXT PRIMARY KEY,
        order_number TEXT NOT NULL UNIQUE,
        customer_id TEXT NOT NULL REFERENCES users(id),
        seller_id TEXT NOT NULL REFERENCES users(id),
        product_id TEXT REFERENCES products(id) ON DELETE SET NULL,
        product_title TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        total_price_etb NUMERIC(12, 2) NOT NULL,
        payment_status TEXT NOT NULL DEFAULT 'pending',
        order_status TEXT NOT NULL DEFAULT 'pending',
        payment_method TEXT,
        shipping_address TEXT,
        internal_notes TEXT,
        history JSONB NOT NULL DEFAULT '[]'::jsonb,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS wallet_transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        type TEXT NOT NULL,
        amount_etb NUMERIC(12, 2) NOT NULL,
        status TEXT NOT NULL DEFAULT 'successful',
        payment_method TEXT,
        provider_reference TEXT,
        description TEXT NOT NULL,
        idempotency_key TEXT UNIQUE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS payment_transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        amount_etb NUMERIC(12, 2) NOT NULL,
        payment_method TEXT NOT NULL,
        provider_reference TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        safe_provider_payload JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS posting_fee_policies (
        id TEXT PRIMARY KEY,
        daily_free_limit INTEGER NOT NULL DEFAULT 2,
        additional_post_fee_etb NUMERIC(12, 2) NOT NULL DEFAULT 25,
        currency TEXT NOT NULL DEFAULT 'ETB',
        effective_date DATE NOT NULL DEFAULT CURRENT_DATE,
        applicable_listing_types JSONB NOT NULL DEFAULT '["buy","rent"]'::jsonb,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS moderation_reports (
        id TEXT PRIMARY KEY,
        target_type TEXT NOT NULL,
        target_id TEXT NOT NULL,
        target_title TEXT NOT NULL,
        reporter_name TEXT NOT NULL,
        reason TEXT NOT NULL,
        details TEXT,
        status TEXT NOT NULL DEFAULT 'open',
        assigned_admin_id TEXT REFERENCES admin_users(id) ON DELETE SET NULL,
        internal_notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS notification_campaigns (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        type TEXT NOT NULL,
        audience TEXT NOT NULL,
        target_user_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
        scheduled_at TIMESTAMPTZ,
        delivery_status TEXT NOT NULL DEFAULT 'sent',
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS cms_content (
        id TEXT PRIMARY KEY,
        banners JSONB NOT NULL DEFAULT '[]'::jsonb,
        featured_product_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
        featured_category_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
        about_text TEXT NOT NULL DEFAULT '',
        privacy_policy_text TEXT NOT NULL DEFAULT '',
        terms_text TEXT NOT NULL DEFAULT '',
        help_content_text TEXT NOT NULL DEFAULT '',
        faqs JSONB NOT NULL DEFAULT '[]'::jsonb,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS audit_logs (
        id TEXT PRIMARY KEY,
        admin_id TEXT NOT NULL,
        admin_name TEXT NOT NULL,
        admin_role TEXT NOT NULL,
        action TEXT NOT NULL,
        target_type TEXT NOT NULL,
        target_id TEXT NOT NULL,
        previous_value JSONB,
        new_value JSONB,
        reason TEXT,
        ip_address TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS system_settings (
        id TEXT PRIMARY KEY,
        brand JSONB NOT NULL,
        marketplace JSONB NOT NULL,
        financial JSONB NOT NULL,
        application JSONB NOT NULL,
        security JSONB NOT NULL,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // 2. Seed Super Admin Account (hashed password)
    const passwordHash = await bcrypt.hash(ADMIN_PASSWORD, 12);
    await client.query(
      `INSERT INTO admin_users (id, full_name, email, password_hash, role, permissions, status)
       VALUES ($1, $2, $3, $4, 'super_admin', $5::jsonb, 'active')
       ON CONFLICT (email) DO UPDATE
         SET password_hash = EXCLUDED.password_hash,
             role = 'super_admin',
             permissions = EXCLUDED.permissions,
             status = 'active'`,
      [
        "adm-super-1",
        "Shiromeda Super Admin",
        ADMIN_EMAIL.toLowerCase(),
        passwordHash,
        JSON.stringify(SUPER_ADMIN_PERMISSIONS),
      ]
    );

    // 3. Seed Canonical Ethiopian Cultural Categories
    const categories = [
      ["womens-habesha", "womens-habesha", "Women's Habesha Clothing", "የሴቶች የሐበሻ ልብስ", "Uffata Aadaa Dubartootaa", "ክዳን ባህሊ ደቂ ኣንስትዮ", "assets/images/products/womens_habesha.jpg", 1],
      ["mens-traditional", "mens-traditional", "Men's Traditional Clothing", "የወንዶች ባህላዊ ልብስ", "Uffata Aadaa Dhiiraa", "ክዳን ባህሊ ደቂ ተባዕትዮ", "assets/images/products/mens_traditional.jpg", 2],
      ["childrens-clothing", "childrens-clothing", "Children's Clothing", "የልጆች ባህላዊ ልብስ", "Uffata Daa'immanii", "ክዳን ቆልዑ", "assets/images/products/childrens_kemis.jpg", 3],
      ["habesha-kemis", "habesha-kemis", "Habesha Kemis", "የሐበሻ ቀሚስ", "Qamisii Habashaa", "ዝተሰርሐ ቀሚስ ሐበሻ", "assets/images/products/raya_kemis.jpg", 4],
      ["cultural-accessories", "cultural-accessories", "Cultural Accessories", "ባህላዊ መለዋወጫዎች", "Miidhagina Aadaa", "ባህላዊ መመላእቲ", "assets/images/products/netela_shawl.jpg", 5],
      ["traditional-jewelry", "traditional-jewelry", "Traditional Jewelry", "ባህላዊ ጌጣጌጥ", "Faaya Aadaa", "ባህላዊ ወርቅን ብሩርን", "assets/images/products/filigree_necklace.jpg", 6],
      ["shoes", "shoes", "Shoes", "ጫማዎች", "Kophee Aadaa", "ሳእኒ ባህሊ", "assets/images/products/ethiopian_shoes.jpg", 7],
      ["bags", "bags", "Bags", "ቦርሳዎች", "Boorsaa Aadaa", "ቦርሳ ባህሊ", "assets/images/products/tibeb_bag.jpg", 8],
      ["handmade-products", "handmade-products", "Handmade Products", "በእጅ የተሰሩ ምርቶች", "Oomisha Harka", "ብኢድ ዝተሰርሑ", "assets/images/products/mesob_jebena.jpg", 9],
      ["other-products", "other-products", "Other Products", "ሌሎች ምርቶች", "Oomishaalee Biroo", "ካልኦት ፍርያት", "assets/images/products/timket_banner.jpg", 10],
    ];
    for (const [id, slug, name, am, om, ti, img, order] of categories) {
      await client.query(
        `INSERT INTO categories (id, slug, name, name_am, name_om, name_ti, image_url, sort_order, is_active)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE)
         ON CONFLICT (id) DO NOTHING`,
        [id, slug, name, am, om, ti, img, order]
      );
    }

    // 4. Seed Ethiopian Administrative Regions & Key Cities
    const locations = [
      ["loc-addis-ababa", "Addis Ababa", "region", null],
      ["loc-oromia", "Oromia", "region", null],
      ["loc-amhara", "Amhara", "region", null],
      ["loc-sidama", "Sidama", "region", null],
      ["loc-central-ethiopia", "Central Ethiopia", "region", null],
      ["loc-south-ethiopia", "South Ethiopia", "region", null],
      ["loc-tigray", "Tigray", "region", null],
      ["loc-somali", "Somali", "region", null],
      ["loc-afar", "Afar", "region", null],
      ["loc-benishangul", "Benishangul-Gumuz", "region", null],
      ["loc-gambella", "Gambella", "region", null],
      ["loc-harari", "Harari", "region", null],
      ["loc-dire-dawa", "Dire Dawa", "region", null],
      ["loc-aa-bole", "Bole", "sub_city", "loc-addis-ababa"],
      ["loc-aa-kazanchis", "Kazanchis", "sub_city", "loc-addis-ababa"],
      ["loc-aa-piazza", "Piazza", "sub_city", "loc-addis-ababa"],
      ["loc-aa-shiromeda", "Shiromeda", "neighborhood", "loc-addis-ababa"],
      ["loc-gondar", "Gondar", "city", "loc-amhara"],
      ["loc-bahir-dar", "Bahir Dar", "city", "loc-amhara"],
      ["loc-hawassa", "Hawassa", "city", "loc-sidama"],
    ];
    for (const [id, name, level, parentId] of locations) {
      await client.query(
        `INSERT INTO locations (id, name, level, parent_id, is_active)
         VALUES ($1, $2, $3, $4, TRUE)
         ON CONFLICT (id) DO NOTHING`,
        [id, name, level, parentId]
      );
    }

    // 5. Seed Verified Cultural Sellers (with hashed sample password)
    const sampleUserPasswordHash = await bcrypt.hash(SAMPLE_USER_PASSWORD, 10);
    const sellers = [
      ["seller-hanna", "Hanna Tadesse", "hanna_habesha", "hanna@shiromeda.et", "+251911234567", "Addis Ababa, Ethiopia"],
      ["seller-kenenisa", "Kenenisa Crafts", "kenenisa_crafts", "kenenisa@shiromeda.et", "+251912345678", "Adama / Addis Ababa"],
      ["seller-fasil", "Fasil Heritage", "fasil_heritage", "fasil@shiromeda.et", "+251913456789", "Gondar"],
      ["seller-zewd", "Zewd Jewelry", "zewd_jewelry", "zewd@shiromeda.et", "+251914567890", "Piazza, Addis Ababa"],
      ["seller-saba", "Saba Boutique", "saba_boutique", "saba@shiromeda.et", "+251915678901", "Bole, Addis Ababa"],
      ["seller-lydia", "Lydia Habesha", "lydia_habesha", "lydia@shiromeda.et", "+251916789012", "Addis Ababa"],
      ["seller-taitu", "Taitu Heritage", "taitu_heritage", "taitu@shiromeda.et", "+251917890123", "Gondar"],
    ];
    for (const [id, fullName, username, email, phone, loc] of sellers) {
      await client.query(
        `INSERT INTO users (id, full_name, username, email, phone, password_hash, location, status, is_verified, wallet_balance_etb)
         VALUES ($1, $2, $3, $4, $5, $6, $7, 'active', TRUE, 0)
         ON CONFLICT (id) DO UPDATE
           SET password_hash = COALESCE(users.password_hash, EXCLUDED.password_hash)`,
        [id, fullName, username, email, phone, sampleUserPasswordHash, loc]
      );
    }

    // 6. Seed 10 Ethiopian Cultural Fashion Products
    const products = [
      {
        id: "sample-1",
        title: "Handwoven Raya Habesha Kemis",
        description:
          "Authentic hand-loomed white cotton Raya Habesha Kemis featuring vibrant emerald, gold, and burgundy diamond Tibeb embroidery with matching waist sash.",
        priceEtb: 1500,
        listingType: "rent",
        rentPeriod: "day",
        categoryId: "habesha-kemis",
        sellerId: "seller-hanna",
        location: "Addis Ababa, Bole",
        region: "Tigray",
        city: "Addis Ababa",
        subCity: "Bole",
        occasion: "Weddings",
        condition: "Handcrafted",
        quantity: 3,
        sizes: ["S", "M", "L"],
        colors: ["Ivory", "Emerald", "Gold"],
        images: ["assets/images/products/raya_kemis.jpg"],
        rating: 4.9,
        reviewCount: 42,
      },
      {
        id: "sample-2",
        title: "Traditional Woven Mesob & Jebena Set",
        description:
          "Handwoven natural grass Mesob dining basket paired with a seasoned black clay Ethiopian Jebena coffee pot, woven coaster, and serving cup.",
        priceEtb: 4800,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "handmade-products",
        sellerId: "seller-kenenisa",
        location: "Addis Ababa, Shiromeda",
        region: "Oromia",
        city: "Addis Ababa",
        subCity: "Shiromeda",
        occasion: "Timket & Holidays",
        condition: "New",
        quantity: 5,
        sizes: ["Standard"],
        colors: ["Natural Straw", "Crimson", "Black Clay"],
        images: ["assets/images/products/mesob_jebena.jpg"],
        rating: 4.9,
        reviewCount: 31,
      },
      {
        id: "sample-3",
        title: "Gondar Style Habesha Kemis",
        description:
          "Regal Gondar ceremonial cotton gown adorned with wide golden-thread geometric Tibeb border down the front panel and flared cuffs.",
        priceEtb: 1800,
        listingType: "rent",
        rentPeriod: "day",
        categoryId: "habesha-kemis",
        sellerId: "seller-fasil",
        location: "Gondar & Addis Ababa",
        region: "Amhara",
        city: "Gondar",
        subCity: null,
        occasion: "Timket & Holidays",
        condition: "Like New",
        quantity: 2,
        sizes: ["S", "M", "L", "XL"],
        colors: ["Pure White", "Ethiopian Gold"],
        images: ["assets/images/products/gondar_kemis.jpg"],
        rating: 4.9,
        reviewCount: 28,
      },
      {
        id: "sample-4",
        title: "Silver Ethiopian Filigree Necklace",
        description:
          "Artisan-crafted sterling silver filigree Lalibela-inspired medallion pendant on a delicate Ethiopian chain.",
        priceEtb: 6500,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "traditional-jewelry",
        sellerId: "seller-zewd",
        location: "Addis Ababa, Piazza",
        region: "Amhara",
        city: "Addis Ababa",
        subCity: "Piazza",
        occasion: "Weddings",
        condition: "Handcrafted",
        quantity: 4,
        sizes: ["45cm Chain"],
        colors: ["Sterling Silver"],
        images: ["assets/images/products/filigree_necklace.jpg"],
        rating: 4.8,
        reviewCount: 19,
      },
      {
        id: "sample-5",
        title: "Yeha Men's Traditional Cotton Suit",
        description:
          "Breathable Ethiopian spun cotton shirt and tailored trousers finished with deep green and gold woven Tibeb along the collar and cuffs.",
        priceEtb: 5400,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "mens-traditional",
        sellerId: "seller-saba",
        location: "Addis Ababa, Kazanchis",
        region: "Tigray",
        city: "Addis Ababa",
        subCity: "Kazanchis",
        occasion: "Timket & Holidays",
        condition: "New",
        quantity: 6,
        sizes: ["M", "L", "XL"],
        colors: ["White", "Deep Green", "Gold"],
        images: ["assets/images/products/mens_traditional.jpg"],
        rating: 4.8,
        reviewCount: 24,
      },
      {
        id: "sample-6",
        title: "Children's Holiday Habesha Kemis Set",
        description:
          "Soft handwoven cotton dress for children with bright emerald and Ethiopian gold Tibeb motifs, comfortable for Timket and family celebrations.",
        priceEtb: 2600,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "childrens-clothing",
        sellerId: "seller-lydia",
        location: "Hawassa",
        region: "Sidama",
        city: "Hawassa",
        subCity: null,
        occasion: "Timket & Holidays",
        condition: "New",
        quantity: 7,
        sizes: ["4Y", "6Y", "8Y", "10Y"],
        colors: ["Cream", "Gold", "Emerald"],
        images: ["assets/images/products/childrens_kemis.jpg"],
        rating: 4.9,
        reviewCount: 16,
      },
      {
        id: "sample-7",
        title: "Handwoven Gold-Border Netela Shawl",
        description:
          "Featherlight double-layered Ethiopian shemma Netela shawl with shimmering gold and deep green Tibeb bands at both ends.",
        priceEtb: 2200,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "cultural-accessories",
        sellerId: "seller-taitu",
        location: "Addis Ababa, Merkato",
        region: "Oromia",
        city: "Addis Ababa",
        subCity: "Merkato",
        occasion: "Timket & Holidays",
        condition: "Handcrafted",
        quantity: 8,
        sizes: ["Full Length (280cm)"],
        colors: ["Ivory", "Gold", "Forest Green"],
        images: ["assets/images/products/netela_shawl.jpg"],
        rating: 4.7,
        reviewCount: 35,
      },
      {
        id: "sample-8",
        title: "Ethiopian Leather & Tibeb Tote Bag",
        description:
          "Full-grain Ethiopian highland brown leather tote inlaid with an authentic hand-loomed Habesha Tibeb fabric panel.",
        priceEtb: 3900,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "bags",
        sellerId: "seller-kenenisa",
        location: "Addis Ababa, Sarbet",
        region: "Oromia",
        city: "Addis Ababa",
        subCity: "Sarbet",
        occasion: "All",
        condition: "New",
        quantity: 4,
        sizes: ["Medium Tote"],
        colors: ["Cognac Brown", "Gold Trim"],
        images: ["assets/images/products/tibeb_bag.jpg"],
        rating: 4.8,
        reviewCount: 21,
      },
      {
        id: "sample-9",
        title: "Artisan Leather & Tibeb Sandals",
        description:
          "Hand-stitched tan Ethiopian leather sandals accented with woven geometric Tibeb straps and cushioned sole for all-day comfort.",
        priceEtb: 2950,
        listingType: "buy",
        rentPeriod: null,
        categoryId: "shoes",
        sellerId: "seller-saba",
        location: "Bahir Dar",
        region: "Amhara",
        city: "Bahir Dar",
        subCity: null,
        occasion: "All",
        condition: "New",
        quantity: 5,
        sizes: ["38", "39", "40", "41", "42"],
        colors: ["Tan Leather", "Woven Gold"],
        images: ["assets/images/products/ethiopian_shoes.jpg"],
        rating: 4.7,
        reviewCount: 14,
      },
      {
        id: "sample-10",
        title: "Modern Two-Piece Women's Habesha Set",
        description:
          "Contemporary two-piece ivory Habesha cotton tunic and wrap skirt embroidered with emerald and gold geometric heritage borders.",
        priceEtb: 2100,
        listingType: "rent",
        rentPeriod: "day",
        categoryId: "womens-habesha",
        sellerId: "seller-hanna",
        location: "Addis Ababa, CMC",
        region: "Central Ethiopia",
        city: "Addis Ababa",
        subCity: "CMC",
        occasion: "Weddings",
        condition: "Handcrafted",
        quantity: 3,
        sizes: ["S", "M", "L"],
        colors: ["Ivory", "Emerald", "Gold"],
        images: ["assets/images/products/womens_habesha.jpg"],
        rating: 4.9,
        reviewCount: 33,
      },
    ];

    for (const p of products) {
      await client.query(
        `INSERT INTO products (
           id, title, description, price_etb, listing_type, rent_period,
           category_id, seller_id, location, region, city, sub_city,
           occasion, condition, quantity, sizes, colors, images, thumbnail_url,
           status, views_count, rating, review_count
         ) VALUES (
           $1, $2, $3, $4, $5, $6,
           $7, $8, $9, $10, $11, $12,
           $13, $14, $15, $16::jsonb, $17::jsonb, $18::jsonb, $19,
           'active', $20, $21, $22
         )
         ON CONFLICT (id) DO UPDATE SET
           title = EXCLUDED.title,
           description = EXCLUDED.description,
           price_etb = EXCLUDED.price_etb,
           images = EXCLUDED.images,
           thumbnail_url = EXCLUDED.thumbnail_url,
           status = 'active'`,
        [
          p.id,
          p.title,
          p.description,
          p.priceEtb,
          p.listingType,
          p.rentPeriod,
          p.categoryId,
          p.sellerId,
          p.location,
          p.region,
          p.city,
          p.subCity,
          p.occasion,
          p.condition,
          p.quantity,
          JSON.stringify(p.sizes),
          JSON.stringify(p.colors),
          JSON.stringify(p.images),
          p.images[0],
          p.reviewCount * 5,
          p.rating,
          p.reviewCount,
        ]
      );
    }

    // 7. Seed Posting Fee Policy
    await client.query(
      `INSERT INTO posting_fee_policies (id, daily_free_limit, additional_post_fee_etb, currency)
       VALUES ('default', 2, 25, 'ETB')
       ON CONFLICT (id) DO NOTHING`
    );

    // 8. Seed Default CMS Content
    await client.query(
      `INSERT INTO cms_content (
         id, banners, featured_product_ids, featured_category_ids,
         about_text, privacy_policy_text, terms_text, help_content_text, faqs
       ) VALUES (
         'default',
         $1::jsonb,
         $2::jsonb,
         $3::jsonb,
         $4,
         $5,
         $6,
         $7,
         $8::jsonb
       )
       ON CONFLICT (id) DO NOTHING`,
      [
        JSON.stringify([
          {
            id: "banner-timket",
            title: "Timket & Holiday Heritage",
            subtitle: "Handwoven Kemis, Netela & ceremonial attire from master weavers.",
            imageUrl: "assets/images/products/timket_banner.jpg",
            occasion: "Timket & Holidays",
            isActive: true,
            sortOrder: 1,
          },
          {
            id: "banner-coffee",
            title: "Traditional Coffee Ceremony",
            subtitle: "Authentic Mesob baskets & handcrafted clay Jebena sets.",
            imageUrl: "assets/images/products/coffee_ceremony.jpg",
            occasion: "All",
            isActive: true,
            sortOrder: 2,
          },
        ]),
        JSON.stringify(["sample-1", "sample-3", "sample-5", "sample-10"]),
        JSON.stringify(["womens-habesha", "habesha-kemis", "mens-traditional", "traditional-jewelry"]),
        "Shiromeda is Ethiopia's trusted cultural fashion marketplace connecting skilled weavers, artisans, and boutiques with shoppers nationwide.",
        "Shiromeda protects your phone number, email address, location privacy, and wallet balance using strict encrypted storage and verified backend policies.",
        "By listing or purchasing items on Shiromeda, sellers confirm authentic descriptions and adhere to marketplace posting policies (2 free posts per day).",
        "Contact Shiromeda support for Telebirr wallet top-up assistance, order inquiries, or product moderation questions.",
        JSON.stringify([
          {
            id: "faq-posting",
            category: "Selling",
            question: "How does the daily free product posting allowance work?",
            answer: "Every registered user receives 2 free product posts per calendar day. Additional posts use your verified Shiromeda wallet balance.",
            sortOrder: 1,
          },
          {
            id: "faq-wallet",
            category: "Wallet",
            question: "How do I top up my Shiromeda Wallet?",
            answer: "Open My Wallet -> Top Up Wallet, enter your ETB amount, and pay via Telebirr or another supported Ethiopian gateway.",
            sortOrder: 2,
          },
        ]),
      ]
    );

    // 9. Seed Default System Settings
    await client.query(
      `INSERT INTO system_settings (id, brand, marketplace, financial, application, security)
       VALUES (
         'default',
         $1::jsonb,
         $2::jsonb,
         $3::jsonb,
         $4::jsonb,
         $5::jsonb
       )
       ON CONFLICT (id) DO NOTHING`,
      [
        JSON.stringify({
          appName: "Shiromeda",
          logoUrl: "/logos/shiromeda-mark.png",
          supportEmail: "support@shiromeda.et",
          supportPhone: "+251911000000",
        }),
        JSON.stringify({
          requireProductApproval: false,
          dailyFreePostLimit: 2,
          paidPostFeeEtb: 25,
          productExpirationDays: 30,
        }),
        JSON.stringify({
          currency: "ETB",
          minTopUpEtb: 50,
          maxTopUpEtb: 50000,
          telebirrEnabled: true,
        }),
        JSON.stringify({
          defaultLanguage: "en",
          supportedLanguages: ["en", "am", "om", "ti"],
          maintenanceMode: false,
        }),
        JSON.stringify({
          sessionTimeoutMinutes: 480,
          requireOtpForAdmins: false,
          maxLoginAttempts: 8,
        }),
      ]
    );

    await client.query("COMMIT");

    const counts = await client.query(`
      SELECT
        (SELECT count(*)::int FROM admin_users) AS admins,
        (SELECT count(*)::int FROM users) AS users,
        (SELECT count(*)::int FROM categories) AS categories,
        (SELECT count(*)::int FROM locations) AS locations,
        (SELECT count(*)::int FROM products) AS products
    `);
    console.log("SEED COMPLETE:", JSON.stringify(counts.rows[0]));
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("SEED FAILED:", err);
    process.exit(1);
  } finally {
    client.release();
    await pool.end();
  }
}

run();
