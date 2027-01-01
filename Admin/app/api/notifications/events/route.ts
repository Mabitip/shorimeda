import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { resolveCorsOrigin, corsPreflight } from "@/lib/api/cors";
import {
  fetchUserWithStatsById,
  getBearerTokenFromRequest,
  verifyUserToken,
} from "@/lib/auth/user-token";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

/**
 * Real-time Server-Sent Events (SSE) stream for an authenticated Shiromeda user.
 * Immediately streams newly created notifications and live unread counter changes
 * across Flutter Mobile (iOS/Android) and Flutter Web clients without heavy polling.
 */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const headerToken = getBearerTokenFromRequest(req);
  const queryToken = req.nextUrl.searchParams.get("token")?.trim() || null;
  const rawToken = headerToken ?? queryToken;
  const payload = rawToken ? verifyUserToken(rawToken, "user_access") : null;
  const user = payload ? await fetchUserWithStatsById(payload.sub) : null;

  if (!user || user.status === "suspended") {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  let lastWatermark =
    req.nextUrl.searchParams.get("after") || new Date(Date.now() - 3000).toISOString();
  let lastUnread: number | null = null;
  const seenIds = new Set<string>();

  const encoder = new TextEncoder();
  const stream = new ReadableStream({
    async start(controller) {
      let closed = false;
      const sendEvent = (event: string, data: unknown) => {
        if (closed) return;
        try {
          controller.enqueue(
            encoder.encode(`event: ${event}\ndata: ${JSON.stringify(data)}\n\n`)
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

      sendEvent("connected", {
        userId: user.id,
        serverTime: new Date().toISOString(),
      });

      // Stream for ~45s before returning cleanly so client reconnects within serverless execution budgets
      const deadline = Date.now() + 45_000;

      while (!closed && Date.now() < deadline) {
        try {
          const [newRes, unreadRes] = await Promise.all([
            dbQuery<{
              id: string;
              type: string;
              category: string;
              priority: string;
              title: string;
              body: string;
              isRead: boolean;
              readAt: string | null;
              targetType: string | null;
              targetId: string | null;
              deepLink: string | null;
              imageUrl: string | null;
              senderId: string | null;
              createdAt: string;
            }>(
              `SELECT
                 id,
                 type,
                 category,
                 priority,
                 title,
                 body,
                 is_read AS "isRead",
                 read_at AS "readAt",
                 target_type AS "targetType",
                 target_id AS "targetId",
                 deep_link AS "deepLink",
                 image_url AS "imageUrl",
                 sender_id AS "senderId",
                 created_at AS "createdAt"
               FROM user_notifications
               WHERE user_id = $1
                 AND created_at > $2::timestamptz
                 AND (expires_at IS NULL OR expires_at > NOW())
               ORDER BY created_at ASC
               LIMIT 25`,
              [user.id, lastWatermark]
            ),
            dbQuery<{ unread_count: number }>(
              `SELECT COUNT(*)::int AS unread_count
               FROM user_notifications
               WHERE user_id = $1
                 AND is_read = FALSE
                 AND (expires_at IS NULL OR expires_at > NOW())`,
              [user.id]
            ),
          ]);

          const freshRows = newRes.rows.filter((r) => !seenIds.has(r.id));
          if (freshRows.length > 0) {
            for (const row of freshRows) {
              seenIds.add(row.id);
              if (row.createdAt > lastWatermark) {
                lastWatermark = row.createdAt;
              }
            }
            if (seenIds.size > 200) seenIds.clear();

            await dbQuery(
              `UPDATE user_notifications
               SET delivered_at = COALESCE(delivered_at, NOW())
               WHERE id = ANY($1::text[])`,
              [freshRows.map((r) => r.id)]
            ).catch(() => {});

            sendEvent("notifications", {
              items: freshRows,
              unreadCount: unreadRes.rows[0]?.unread_count ?? 0,
            });
          }

          const unread = unreadRes.rows[0]?.unread_count ?? 0;
          if (lastUnread === null || unread !== lastUnread) {
            lastUnread = unread;
            sendEvent("unread_count", { unreadCount: unread });
          }
        } catch {
          // Keep SSE connection resilient across transient DB hiccups
        }

        await new Promise((r) => setTimeout(r, 1500));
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

  const headers = new Headers({
    "Content-Type": "text/event-stream; charset=utf-8",
    "Cache-Control": "no-cache, no-transform",
    Connection: "keep-alive",
    "X-Accel-Buffering": "no",
  });
  const allowedOrigin = resolveCorsOrigin(req.headers.get("origin"));
  if (allowedOrigin) {
    headers.set("Access-Control-Allow-Origin", allowedOrigin);
    headers.set("Access-Control-Allow-Credentials", "true");
    headers.set("Vary", "Origin");
  }

  return new NextResponse(stream, { headers });
}
