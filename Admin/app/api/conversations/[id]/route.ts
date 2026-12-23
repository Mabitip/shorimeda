import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  fetchConversationSummaryForUser,
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) {
    return NextResponse.json({ error: "Conversation not found." }, { status: 404 });
  }

  const summary = await fetchConversationSummaryForUser(id, user.id);
  return NextResponse.json({ data: summary });
}

/** Update participant conversation preferences (mute, archive, block/unblock, typing heartbeat). */
export async function PATCH(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) {
    return NextResponse.json({ error: "Forbidden." }, { status: 403 });
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
  }

  const otherId = conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;

  if (
    typeof body.muted === "boolean" ||
    typeof body.archived === "boolean" ||
    typeof body.pinned === "boolean" ||
    typeof body.markedUnread === "boolean"
  ) {
    await dbQuery(
      `UPDATE conversation_participants SET
         muted = COALESCE($1, muted),
         archived = COALESCE($2, archived),
         is_pinned = COALESCE($3, is_pinned),
         marked_unread = COALESCE($4, marked_unread),
         last_read_at = CASE WHEN $4 = FALSE THEN NOW() ELSE last_read_at END
       WHERE conversation_id = $5 AND user_id = $6`,
      [
        typeof body.muted === "boolean" ? body.muted : null,
        typeof body.archived === "boolean" ? body.archived : null,
        typeof body.pinned === "boolean" ? body.pinned : null,
        typeof body.markedUnread === "boolean" ? body.markedUnread : null,
        id,
        user.id,
      ]
    );
  }

  if (typeof body.isTyping === "boolean") {
    await dbQuery(
      `UPDATE conversation_participants
       SET typing_at = CASE WHEN $1 THEN NOW() ELSE NULL END
       WHERE conversation_id = $2 AND user_id = $3`,
      [body.isTyping, id, user.id]
    );
  }

  if (typeof body.blocked === "boolean") {
    if (body.blocked) {
      await dbQuery(
        `INSERT INTO user_blocks (id, blocker_id, blocked_id)
         VALUES ($1, $2, $3)
         ON CONFLICT (blocker_id, blocked_id) DO NOTHING`,
        [`blk-${crypto.randomUUID().slice(0, 10)}`, user.id, otherId]
      );
    } else {
      await dbQuery(
        `DELETE FROM user_blocks WHERE blocker_id = $1 AND blocked_id = $2`,
        [user.id, otherId]
      );
    }
  }

  const summary = await fetchConversationSummaryForUser(id, user.id);
  return NextResponse.json({ data: summary });
}

/** Soft-deletes a conversation from the authenticated user's inbox only. */
export async function DELETE(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) {
    return NextResponse.json({ error: "Forbidden." }, { status: 403 });
  }

  await dbQuery(
    `UPDATE conversation_participants
     SET deleted_at = NOW(), is_pinned = FALSE, archived = FALSE, marked_unread = FALSE
     WHERE conversation_id = $1 AND user_id = $2`,
    [id, user.id]
  );

  return NextResponse.json({ data: { deleted: true } });
}
