import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const res = await dbQuery<{
    showOnlineStatus: boolean;
    showLastSeen: boolean;
    readReceiptsEnabled: boolean;
    allowMessagesFrom: string;
  }>(
    `SELECT
       COALESCE(show_online_status, TRUE) AS "showOnlineStatus",
       COALESCE(show_last_seen, TRUE) AS "showLastSeen",
       COALESCE(read_receipts_enabled, TRUE) AS "readReceiptsEnabled",
       COALESCE(allow_messages_from, 'everyone') AS "allowMessagesFrom"
     FROM users WHERE id = $1 LIMIT 1`,
    [user.id]
  );
  return NextResponse.json({
    data: res.rows[0] ?? {
      showOnlineStatus: true,
      showLastSeen: true,
      readReceiptsEnabled: true,
      allowMessagesFrom: "everyone",
    },
  });
}

export async function PATCH(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) return NextResponse.json({ error: "Invalid JSON body." }, { status: 400 });

  const allow =
    typeof body.allowMessagesFrom === "string" &&
    ["everyone", "buyers_only", "nobody"].includes(body.allowMessagesFrom)
      ? body.allowMessagesFrom
      : null;

  const updated = await dbQuery(
    `UPDATE users SET
       show_online_status = COALESCE($2, show_online_status),
       show_last_seen = COALESCE($3, show_last_seen),
       read_receipts_enabled = COALESCE($4, read_receipts_enabled),
       allow_messages_from = COALESCE($5, allow_messages_from)
     WHERE id = $1
     RETURNING
       COALESCE(show_online_status, TRUE) AS "showOnlineStatus",
       COALESCE(show_last_seen, TRUE) AS "showLastSeen",
       COALESCE(read_receipts_enabled, TRUE) AS "readReceiptsEnabled",
       COALESCE(allow_messages_from, 'everyone') AS "allowMessagesFrom"`,
    [
      user.id,
      typeof body.showOnlineStatus === "boolean" ? body.showOnlineStatus : null,
      typeof body.showLastSeen === "boolean" ? body.showLastSeen : null,
      typeof body.readReceiptsEnabled === "boolean"
        ? body.readReceiptsEnabled
        : null,
      allow,
    ]
  );

  return NextResponse.json({ data: updated.rows[0] });
}

export const PUT = PATCH;
