import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

export async function POST(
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
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  const reason = String(body?.reason ?? "").trim();
  const details = body?.details ? String(body.details).trim() : null;
  const messageId = body?.messageId ? String(body.messageId) : null;
  if (reason.length < 3) {
    return NextResponse.json(
      { error: "Please select or enter a report reason." },
      { status: 400 }
    );
  }

  const reportedUserId =
    conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;

  const reportId = `mrep-${crypto.randomUUID().slice(0, 10)}`;
  await dbQuery(
    `INSERT INTO message_reports (
       id, reporter_id, conversation_id, message_id, reported_user_id, reason, details
     ) VALUES ($1, $2, $3, $4, $5, $6, $7)`,
    [reportId, user.id, id, messageId, reportedUserId, reason, details]
  );

  return NextResponse.json({ data: { id: reportId, status: "open" } }, { status: 201 });
}
