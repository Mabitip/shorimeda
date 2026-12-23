import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import {
  buildMessageSelectSql,
  requireConversationParticipant,
  requireMarketplaceUser,
} from "@/lib/chat/chat-helpers";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/**
 * Server-Sent Events (SSE) real-time stream for an authorized conversation.
 * Streams new/edited messages, typing indicator transitions, and read receipt updates
 * cleanly while avoiding aggressive short-interval client HTTP requests.
 */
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
  if (!conv) return NextResponse.json({ error: "Forbidden." }, { status: 403 });

  const otherId = conv.buyer_id === user.id ? conv.vendor_id : conv.buyer_id;
  let lastWatermark =
    req.nextUrl.searchParams.get("after") || new Date(Date.now() - 5000).toISOString();
  let lastTyping = false;
  let lastReadIso: string | null = null;

  const encoder = new TextEncoder();
  const stream = new ReadableStream({
    async start(controller) {
      let closed = false;
      const sendEvent = (event: string, payload: unknown) => {
        if (closed) return;
        try {
          controller.enqueue(
            encoder.encode(`event: ${event}\ndata: ${JSON.stringify(payload)}\n\n`)
          );
        } catch {
          closed = true;
        }
      };

      const abortHandler = () => {
        closed = true;
        try {
          controller.close();
        } catch {}
      };
      req.signal.addEventListener("abort", abortHandler);

      sendEvent("connected", { conversationId: id, serverTime: new Date().toISOString() });

      const deadline = Date.now() + 45_000;
      const selectSql = buildMessageSelectSql(2);

      while (!closed && Date.now() < deadline) {
        try {
          const msgRes = await dbQuery(
            `${selectSql}
             WHERE m.conversation_id = $1
               AND NOT (COALESCE(m.deleted_for_user_ids, '[]'::jsonb) ? $2)
               AND GREATEST(m.created_at, m.updated_at) > $3::timestamptz
             ORDER BY m.created_at ASC
             LIMIT 30`,
            [id, user.id, lastWatermark]
          );

          if (msgRes.rows.length > 0) {
            for (const row of msgRes.rows) {
              const updatedAt = String(row.editedAt ?? row.createdAt);
              if (updatedAt > lastWatermark) {
                lastWatermark = updatedAt;
              }
            }
            sendEvent("messages", { items: msgRes.rows });
          }

          const stateRes = await dbQuery<{
            typing_at: string | null;
            last_read_at: string | null;
            read_receipts_enabled: boolean;
          }>(
            `SELECT cp.typing_at, cp.last_read_at, COALESCE(u.read_receipts_enabled, TRUE) AS read_receipts_enabled
             FROM conversation_participants cp
             JOIN users u ON u.id = cp.user_id
             WHERE cp.conversation_id = $1 AND cp.user_id = $2 LIMIT 1`,
            [id, otherId]
          );
          const row = stateRes.rows[0];
          const typing =
            Boolean(row?.typing_at) &&
            Date.now() - new Date(row!.typing_at!).getTime() < 6000;
          const readIso =
            row?.read_receipts_enabled !== false && row?.last_read_at
              ? new Date(row.last_read_at).toISOString()
              : null;

          if (typing !== lastTyping || readIso !== lastReadIso) {
            lastTyping = typing;
            lastReadIso = readIso;
            sendEvent("presence", {
              otherTyping: typing,
              otherLastReadAt: readIso,
            });
          }
        } catch {
          // Keep SSE connection alive across transient DB hiccups
        }

        await new Promise((r) => setTimeout(r, 1400));
      }

      if (!closed) {
        sendEvent("reconnect", { after: lastWatermark });
        try {
          controller.close();
        } catch {}
      }
      req.signal.removeEventListener("abort", abortHandler);
    },
  });

  return new NextResponse(stream, {
    headers: {
      "Content-Type": "text/event-stream; charset=utf-8",
      "Cache-Control": "no-cache, no-transform",
      Connection: "keep-alive",
      "X-Accel-Buffering": "no",
    },
  });
}
