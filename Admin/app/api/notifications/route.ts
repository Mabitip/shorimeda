import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

/** Lists paginated user notifications filtered by category, unread state, or search query. */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  try {
    const sp = req.nextUrl.searchParams;
    const page = Math.max(1, Number(sp.get("page") || 1));
    const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 20)));
    const offset = (page - 1) * limit;
    const category = (sp.get("category") || "").trim().toLowerCase();
    const unreadOnly = sp.get("unreadOnly") === "true";
    const search = (sp.get("search") || "").trim();
    const sinceRaw = (sp.get("since") || "").trim();

    const conds = [
      `user_id = $1`,
      `(expires_at IS NULL OR expires_at > NOW())`,
    ];
    const vals: unknown[] = [user.id];

    if (sinceRaw) {
      const parsedSince = new Date(sinceRaw);
      if (!Number.isNaN(parsedSince.getTime())) {
        vals.push(parsedSince.toISOString());
        conds.push(`created_at > $${vals.length}`);
      }
    }

    if (category && category !== "all" && category !== "unread") {
      vals.push(category);
      conds.push(`category = $${vals.length}`);
    }
    if (unreadOnly || category === "unread") {
      conds.push(`is_read = FALSE`);
    }
    if (search) {
      vals.push(`%${search}%`);
      conds.push(`(title ILIKE $${vals.length} OR body ILIKE $${vals.length})`);
    }

    const where = `WHERE ${conds.join(" AND ")}`;

    const [countRes, listRes, unreadRes] = await Promise.all([
      dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM user_notifications ${where}`,
        vals
      ),
      dbQuery(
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
           created_at AS "createdAt"
         FROM user_notifications
         ${where}
         ORDER BY created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      ),
      dbQuery<{ unread_count: number }>(
        `SELECT COUNT(*)::int AS unread_count
         FROM user_notifications
         WHERE user_id = $1 AND is_read = FALSE AND (expires_at IS NULL OR expires_at > NOW())`,
        [user.id]
      ),
    ]);

    const total = countRes.rows[0]?.total ?? 0;
    return NextResponse.json({
      items: listRes.rows,
      unreadCount: unreadRes.rows[0]?.unread_count ?? 0,
      page,
      limit,
      total,
      totalPages: Math.max(1, Math.ceil(total / limit)),
      hasMore: offset + listRes.rows.length < total,
    });
  } catch (err) {
    console.error("[GET /api/notifications]", err);
    return NextResponse.json(
      { code: "SERVER_ERROR", error: "Failed to load notifications." },
      { status: 500 }
    );
  }
}

/** Clears read notifications (`?clearRead=true`) or full history (`?clearAll=true`). */
export async function DELETE(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  try {
    const clearAll = req.nextUrl.searchParams.get("clearAll") === "true";
    if (clearAll) {
      await dbQuery(`DELETE FROM user_notifications WHERE user_id = $1`, [user.id]);
      return NextResponse.json({ data: { clearedAll: true } });
    }
    await dbQuery(
      `DELETE FROM user_notifications WHERE user_id = $1 AND is_read = TRUE`,
      [user.id]
    );
    return NextResponse.json({ data: { cleared: true } });
  } catch (err) {
    console.error("[DELETE /api/notifications]", err);
    return NextResponse.json(
      { code: "SERVER_ERROR", error: "Failed to delete notifications." },
      { status: 500 }
    );
  }
}
