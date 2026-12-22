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
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: { rejectUnauthorized: false },
});

async function benchDb(label, sql, params = []) {
  const runs = [];
  for (let i = 0; i < 3; i++) {
    const t0 = performance.now();
    await pool.query(sql, params);
    runs.push(performance.now() - t0);
  }
  const plan = await pool.query(`EXPLAIN ANALYZE ${sql}`, params);
  const lines = plan.rows.map((r) => r["QUERY PLAN"]);
  const execLine = lines.find((l) => l.includes("Execution Time")) || "";
  const scanLine = lines.find((l) => l.includes("Scan")) || "";
  console.log(
    `${label}: runs=[${runs.map((x) => x.toFixed(1)).join(", ")}] ms | ${execLine.trim()} | ${scanLine.trim()}`
  );
}

async function benchHttp(label, url) {
  const runs = [];
  let bytes = 0;
  let status = 0;
  for (let i = 0; i < 3; i++) {
    const t0 = performance.now();
    try {
      const res = await fetch(url);
      status = res.status;
      const text = await res.text();
      bytes = Buffer.byteLength(text, "utf8");
      runs.push(performance.now() - t0);
    } catch (e) {
      console.log(`${label}: HTTP unavailable (${e.message})`);
      return;
    }
  }
  console.log(
    `${label}: status=${status} payload=${(bytes / 1024).toFixed(1)}KB runs=[${runs
      .map((x) => x.toFixed(1))
      .join(", ")}] ms`
  );
}

async function main() {
  const idx = await pool.query(
    `SELECT tablename, indexname FROM pg_indexes WHERE schemaname = 'public' ORDER BY tablename, indexname`
  );
  console.log(`=== INDEXES (${idx.rows.length}) ===`);
  for (const r of idx.rows) {
    console.log(`  ${r.tablename}: ${r.indexname}`);
  }

  console.log("\n=== DB BENCHMARKS ===");
  await benchDb(
    "Q1 home products (rent)",
    `SELECT p.id, p.title, p.price_etb FROM products p JOIN categories c ON c.id=p.category_id JOIN users u ON u.id=p.seller_id WHERE p.status='active' AND LOWER(p.listing_type)='rent' ORDER BY p.created_at DESC LIMIT 30`
  );
  await benchDb(
    "Q2 search ILIKE",
    `SELECT p.id, p.title FROM products p JOIN categories c ON c.id=p.category_id JOIN users u ON u.id=p.seller_id WHERE p.status='active' AND (p.title ILIKE '%kemis%' OR c.name ILIKE '%kemis%' OR p.location ILIKE '%kemis%' OR u.full_name ILIKE '%kemis%') ORDER BY p.created_at DESC LIMIT 14`
  );
  await benchDb(
    "Q3 products count",
    `SELECT COUNT(*)::int AS total FROM products p JOIN categories c ON c.id=p.category_id JOIN users u ON u.id=p.seller_id WHERE p.status='active' AND LOWER(p.listing_type)='buy'`
  );
  await benchDb(
    "Q4 notifications unread",
    `SELECT COUNT(*)::int FROM user_notifications WHERE user_id='user_demo' AND is_read=FALSE`
  );
  await benchDb(
    "Q5 wallet transactions",
    `SELECT id, amount_etb, status FROM wallet_transactions WHERE user_id='user_demo' ORDER BY created_at DESC LIMIT 20`
  );
  await benchDb(
    "Q6 active ads HOME_TOP",
    `SELECT id, title FROM advertisements WHERE status='active' AND placement='HOME_TOP' ORDER BY priority DESC, display_order ASC LIMIT 5`
  );
  await benchDb(
    "Q7 admin ad analytics",
    `SELECT a.id, COUNT(*) FILTER (WHERE aa.event_type='impression')::int AS imp FROM advertisements a LEFT JOIN advertisement_analytics aa ON aa.advertisement_id=a.id GROUP BY a.id`
  );

  console.log("\n=== HTTP BENCHMARKS (localhost:3000) ===");
  await benchHttp("GET /api/home?listingType=rent", "http://localhost:3000/api/home?listingType=rent");
  await benchHttp("GET /api/products?listingType=RENT&page=1", "http://localhost:3000/api/products?listingType=RENT&page=1");
  await benchHttp("GET /api/products?q=kemis", "http://localhost:3000/api/products?q=kemis");
  await benchHttp("GET /api/categories", "http://localhost:3000/api/categories");
  await benchHttp("GET /api/advertisements/active?placement=HOME_TOP", "http://localhost:3000/api/advertisements/active?placement=HOME_TOP");

  await pool.end();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
