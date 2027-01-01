import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ productId: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const { productId } = await context.params;
  await dbQuery(
    `INSERT INTO user_wishlists (user_id, product_id)
     VALUES ($1, $2) ON CONFLICT DO NOTHING`,
    [user.id, productId]
  );
  return withCors(req, NextResponse.json({ data: { saved: true } }, { status: 201 }));
}

export async function DELETE(
  req: NextRequest,
  context: { params: Promise<{ productId: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const { productId } = await context.params;
  await dbQuery(
    `DELETE FROM user_wishlists WHERE user_id = $1 AND product_id = $2`,
    [user.id, productId]
  );
  return withCors(req, NextResponse.json({ data: { saved: false } }));
}
