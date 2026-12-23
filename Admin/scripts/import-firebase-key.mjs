import fs from "node:fs";
import path from "node:path";

/**
 * Safely imports a downloaded Firebase Admin SDK service-account JSON file
 * into `Admin/.env.local` (FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL,
 * FIREBASE_PRIVATE_KEY) without printing private keys to stdout.
 *
 * Usage:
 *   node scripts/import-firebase-key.mjs "C:\path\to\shiromeda-firebase-adminsdk.json"
 */
const inputPath = process.argv[2];
if (!inputPath) {
  console.error("Usage: node scripts/import-firebase-key.mjs <path-to-service-account.json>");
  process.exit(1);
}

const resolved = path.resolve(inputPath);
if (!fs.existsSync(resolved)) {
  console.error(`File not found: ${resolved}`);
  process.exit(1);
}

const json = JSON.parse(fs.readFileSync(resolved, "utf8"));
if (!json.project_id || !json.client_email || !json.private_key) {
  console.error("Invalid Firebase service account JSON (missing project_id, client_email, or private_key).");
  process.exit(1);
}

const envPath = path.resolve(process.cwd(), ".env.local");
const existing = fs.existsSync(envPath)
  ? fs.readFileSync(envPath, "utf8").split(/\r?\n/)
  : [];

const filtered = existing.filter(
  (line) =>
    !/^(FIREBASE_PROJECT_ID|FIREBASE_CLIENT_EMAIL|FIREBASE_PRIVATE_KEY|FIREBASE_SERVICE_ACCOUNT_JSON)=/.test(
      line.trim()
    )
);

const escapedPrivateKey = String(json.private_key).replace(/\r?\n/g, "\\n");
filtered.push(`FIREBASE_PROJECT_ID=${json.project_id}`);
filtered.push(`FIREBASE_CLIENT_EMAIL=${json.client_email}`);
filtered.push(`FIREBASE_PRIVATE_KEY="${escapedPrivateKey}"`);

fs.writeFileSync(envPath, `${filtered.filter((l, i, arr) => i < arr.length - 1 || l !== "").join("\n")}\n`, "utf8");
console.log(`Configured FIREBASE_PROJECT_ID (${json.project_id}) and FIREBASE_CLIENT_EMAIL in Admin/.env.local.`);
