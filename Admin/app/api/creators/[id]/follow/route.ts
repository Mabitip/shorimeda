import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getBearerTokenFromRequest, verifyUserToken } from "@/lib/auth/user-token";
import { ensureCreatorFollowersTable } from "@/lib/creators/creator-followers";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }

  const token = getBearerTokenFromRequest(req);
  const payload = token ? verifyUserToken(token, "user_access") : null;
  if (!payload) {
    return withCors(
      req,
      NextResponse.json({ error: "Unauthorized." }, { status: 401 })
    );
  }

  const { id: creatorId } = await context.params;
  if (!creatorId) {
    return withCors(
      req,
      NextResponse.json({ error: "Creator ID is required." }, { status: 400 })
    );
  }
  if (creatorId === payload.sub) {
    return withCors(
      req,
      NextResponse.json(
        { error: "You cannot follow your own storefront." },
        { status: 400 }
      )
    );
  }

  await ensureCreatorFollowersTable();

  const creatorRes = await dbQuery<{ id: string; status: string }>(
    `SELECT id, status FROM users WHERE id = $1 LIMIT 1`,
    [creatorId]
  );
  const creator = creatorRes.rows[0];
  if (!creator || creator.status !== "active") {
    return withCors(
      req,
      NextResponse.json({ error: "Creator not found." }, { status: 404 })
    );
  }

  const existing = await dbQuery<{ follower_id: string }>(
    `SELECT follower_id FROM creator_followers
     WHERE follower_id = $1 AND creator_id = $2
     LIMIT 1`,
    [payload.sub, creatorId]
  );

  let isFollowing: boolean;
  if (existing.rows.length > 0) {
    await dbQuery(
      `DELETE FROM creator_followers WHERE follower_id = $1 AND creator_id = $2`,
      [payload.sub, creatorId]
    );
    isFollowing = false;
  } else {
    await dbQuery(
      `INSERT INTO creator_followers (follower_id, creator_id)
       VALUES ($1, $2)
       ON CONFLICT (follower_id, creator_id) DO NOTHING`,
      [payload.sub, creatorId]
    );
    isFollowing = true;
  }

  const countRes = await dbQuery<{ count: number }>(
    `SELECT COUNT(*)::int AS count FROM creator_followers WHERE creator_id = $1`,
    [creatorId]
  );

  return withCors(
    req,
    NextResponse.json({
      isFollowing,
      following: isFollowing,
      followersCount: countRes.rows[0]?.count ?? 0,
    })
  );
}
