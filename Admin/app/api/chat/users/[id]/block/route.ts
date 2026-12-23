import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id: targetUserId } = await context.params;
  if (!targetUserId || targetUserId === user.id) {
    return NextResponse.json({ error: "Invalid user." }, { status: 400 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const blocked = body?.blocked !== false;

  if (blocked) {
    await dbQuery(
      `INSERT INTO user_blocks (id, blocker_id, blocked_id)
       VALUES ($1, $2, $3)
       ON CONFLICT (blocker_id, blocked_id) DO NOTHING`,
      [`blk-${crypto.randomUUID().slice(0, 10)}`, user.id, targetUserId]
    );
  } else {
    await dbQuery(
      `DELETE FROM user_blocks WHERE blocker_id = $1 AND blocked_id = $2`,
      [user.id, targetUserId]
    );
  }

  return NextResponse.json({ data: { blocked } });
}
