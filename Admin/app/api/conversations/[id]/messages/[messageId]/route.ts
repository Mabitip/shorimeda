import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

/** Allows only the authenticated message author to delete their own message. */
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

  const res = await dbQuery(
    `UPDATE messages
     SET deleted_at = NOW(), updated_at = NOW()
     WHERE id = $1 AND conversation_id = $2 AND sender_id = $3
     RETURNING id`,
    [messageId, id, user.id]
  );

  if (res.rowCount === 0) {
    return NextResponse.json(
      { error: "You can only delete your own messages." },
      { status: 403 }
    );
  }

  return NextResponse.json({ data: { deleted: true } });
}
