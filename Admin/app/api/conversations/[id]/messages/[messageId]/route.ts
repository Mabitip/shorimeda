import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  buildMessageSelectSql,
  requireConversationParticipant,
  requireMarketplaceUser,
  sanitizeMessageText,
} from "@/lib/chat/chat-helpers";

const EDIT_WINDOW_MINUTES = 15;
const DELETE_EVERYONE_WINDOW_MINUTES = 30;

/** Edit own text message (within 15m) or pin/unpin a message in the conversation. */
export async function PATCH(
  req: NextRequest,
  context: { params: Promise<{ id: string; messageId: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id, messageId } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid request body." }, { status: 400 });
  }

  if (typeof body.isPinned === "boolean") {
    const pinRes = await dbQuery(
      `UPDATE messages
       SET is_pinned = $1, updated_at = NOW()
       WHERE id = $2 AND conversation_id = $3 AND deleted_at IS NULL
       RETURNING id`,
      [body.isPinned, messageId, id]
    );
    if (pinRes.rowCount === 0) {
      return NextResponse.json({ error: "Message not found." }, { status: 404 });
    }
  }

  if (typeof body.messageText === "string") {
    const nextText = sanitizeMessageText(body.messageText);
    if (!nextText) {
      return NextResponse.json({ error: "Message text cannot be empty." }, { status: 400 });
    }

    const msgCheck = await dbQuery<{
      sender_id: string;
      deleted_at: string | null;
      within_window: boolean;
    }>(
      `SELECT
         sender_id,
         deleted_at,
         (created_at >= NOW() - ($3 || ' minutes')::interval) AS within_window
       FROM messages
       WHERE id = $1 AND conversation_id = $2
       LIMIT 1`,
      [messageId, id, String(EDIT_WINDOW_MINUTES)]
    );
    const existing = msgCheck.rows[0];
    if (!existing) {
      return NextResponse.json({ error: "Message not found." }, { status: 404 });
    }
    if (existing.sender_id !== user.id) {
      return NextResponse.json(
        { error: "You can only edit your own messages." },
        { status: 403 }
      );
    }
    if (existing.deleted_at) {
      return NextResponse.json(
        { error: "Deleted messages cannot be edited." },
        { status: 400 }
      );
    }
    if (!existing.within_window) {
      return NextResponse.json(
        { error: `Messages can only be edited within ${EDIT_WINDOW_MINUTES} minutes.` },
        { status: 400 }
      );
    }

    await dbQuery(
      `UPDATE messages
       SET message_text = $1, edited_at = NOW(), updated_at = NOW()
       WHERE id = $2 AND conversation_id = $3`,
      [nextText, messageId, id]
    );
  }

  const selectSql = buildMessageSelectSql(2);
  const updated = await dbQuery(
    `${selectSql} WHERE m.id = $1 AND m.conversation_id = $3 LIMIT 1`,
    [messageId, user.id, id]
  );

  return NextResponse.json({ data: updated.rows[0] });
}

/** Delete for me (`?scope=me`) or delete for everyone (`?scope=everyone` within 30m). */
export async function DELETE(
  req: NextRequest,
  context: { params: Promise<{ id: string; messageId: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const { id, messageId } = await context.params;
  const conv = await requireConversationParticipant(id, user.id);
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const scope = (req.nextUrl.searchParams.get("scope") || "everyone").toLowerCase();

  if (scope === "me") {
    const res = await dbQuery(
      `UPDATE messages
       SET deleted_for_user_ids = CASE
         WHEN NOT (COALESCE(deleted_for_user_ids, '[]'::jsonb) ? $3)
         THEN COALESCE(deleted_for_user_ids, '[]'::jsonb) || to_jsonb($3::text)
         ELSE COALESCE(deleted_for_user_ids, '[]'::jsonb)
       END,
       updated_at = NOW()
       WHERE id = $1 AND conversation_id = $2
       RETURNING id`,
      [messageId, id, user.id]
    );
    if (res.rowCount === 0) {
      return NextResponse.json({ error: "Message not found." }, { status: 404 });
    }
    return NextResponse.json({ data: { deleted: true, scope: "me" } });
  }

  const check = await dbQuery<{
    sender_id: string;
    within_window: boolean;
  }>(
    `SELECT
       sender_id,
       (created_at >= NOW() - ($3 || ' minutes')::interval) AS within_window
     FROM messages
     WHERE id = $1 AND conversation_id = $2
     LIMIT 1`,
    [messageId, id, String(DELETE_EVERYONE_WINDOW_MINUTES)]
  );
  const existing = check.rows[0];
  if (!existing) {
    return NextResponse.json({ error: "Message not found." }, { status: 404 });
  }
  if (existing.sender_id !== user.id) {
    return NextResponse.json(
      { error: "You can only delete your own messages for everyone." },
      { status: 403 }
    );
  }
  if (!existing.within_window) {
    return NextResponse.json(
      {
        error: `Delete for everyone is available within ${DELETE_EVERYONE_WINDOW_MINUTES} minutes. Use Delete for me instead.`,
      },
      { status: 400 }
    );
  }

  await dbQuery(
    `UPDATE messages
     SET deleted_at = NOW(), is_pinned = FALSE, updated_at = NOW()
     WHERE id = $1 AND conversation_id = $2 AND sender_id = $3`,
    [messageId, id, user.id]
  );

  return NextResponse.json({ data: { deleted: true, scope: "everyone" } });
}
