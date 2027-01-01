import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  const { id } = await context.params;
  const res = await dbQuery<{ order_status: string; history: unknown[]; created_at: string }>(
    `SELECT order_status, history, created_at
     FROM orders
     WHERE id = $1 AND (customer_id = $2 OR seller_id = $2)
     LIMIT 1`,
    [id, user.id]
  );

  const row = res.rows[0];
  if (!row) {
    return NextResponse.json({ error: "Order not found." }, { status: 404 });
  }

  const steps =
    Array.isArray(row.history) && row.history.length > 0
      ? row.history
      : [
          {
            title: "Order Placed",
            description: "Order recorded in Shiromeda",
            timestamp: row.created_at,
            isCompleted: true,
          },
          {
            title: "Current Status",
            description: row.order_status,
            timestamp: row.created_at,
            isCompleted: row.order_status !== "pending",
          },
        ];

  return withCors(req, NextResponse.json({ data: { steps } }));
}
