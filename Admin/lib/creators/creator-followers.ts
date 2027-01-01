import type { NextRequest } from "next/server";
import { dbQuery } from "@/lib/db/pool";
import { getBearerTokenFromRequest, verifyUserToken } from "@/lib/auth/user-token";

let ensureTablePromise: Promise<void> | null = null;

/** Lazily ensures the `creator_followers` table and index exist once per process. */
export async function ensureCreatorFollowersTable(): Promise<void> {
  if (!ensureTablePromise) {
    ensureTablePromise = (async () => {
      await dbQuery(`
        CREATE TABLE IF NOT EXISTS creator_followers (
          follower_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          creator_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          PRIMARY KEY (follower_id, creator_id)
        )
      `);
      await dbQuery(`
        CREATE INDEX IF NOT EXISTS idx_creator_followers_creator
          ON creator_followers(creator_id)
      `);
    })().catch((err) => {
      ensureTablePromise = null;
      throw err;
    });
  }
  return ensureTablePromise;
}

/** Extracts an optional authenticated user ID from a Bearer token without failing guests. */
export function getOptionalViewerId(req: NextRequest): string | null {
  const token = getBearerTokenFromRequest(req);
  if (!token) return null;
  const payload = verifyUserToken(token, "user_access");
  return payload?.sub ?? null;
}
