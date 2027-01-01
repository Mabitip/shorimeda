import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function DELETE(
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
  const imageUrl = String(body?.imageUrl ?? "").trim();
  if (!imageUrl) {
    return NextResponse.json({ error: "imageUrl is required." }, { status: 400 });
  }

  const res = await dbQuery<{ images: string[] }>(
    `SELECT images FROM products WHERE id = $1 AND seller_id = $2 LIMIT 1`,
    [id, user.id]
  );
  if (!res.rows[0]) {
    return NextResponse.json({ error: "Product not found or forbidden." }, { status: 404 });
  }

  const remaining = (res.rows[0].images || []).filter((u) => u !== imageUrl);
  await dbQuery(
    `UPDATE products
     SET images = $2::jsonb, thumbnail_url = $3, updated_at = NOW()
     WHERE id = $1 AND seller_id = $4`,
    [id, JSON.stringify(remaining), remaining[0] ?? null, user.id]
  );

  invalidateAllPublicMarketplaceCache();
  return withCors(req, NextResponse.json({ data: { images: remaining } }));
}
