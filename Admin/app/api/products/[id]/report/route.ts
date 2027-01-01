import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Authentication required." }, { status: 401 });
  }
  const { id } = await context.params;
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const reason = String(body?.reason ?? "").trim();
  const details = String(body?.details ?? "").trim() || null;
  if (!reason) {
    return NextResponse.json({ error: "Report reason is required." }, { status: 400 });
  }

  const prodRes = await dbQuery<{ title: string }>(
    `SELECT title FROM products WHERE id = $1 LIMIT 1`,
    [id]
  );
  const title = prodRes.rows[0]?.title ?? "Product Listing";

  await dbQuery(
    `INSERT INTO moderation_reports (id, target_type, target_id, target_title, reporter_name, reason, details, status)
     VALUES ($1, 'product', $2, $3, $4, $5, $6, 'open')`,
    [
      `rep-${crypto.randomUUID().slice(0, 8)}`,
      id,
      title,
      user.full_name,
      reason,
      details,
    ]
  );

  return withCors(req, NextResponse.json({ data: { reported: true } }, { status: 201 }));
}
