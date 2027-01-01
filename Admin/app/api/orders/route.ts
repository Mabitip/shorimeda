import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, getPool, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { invalidateAllPublicMarketplaceCache } from "@/lib/cache/server-cache";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Unauthorized." }, { status: 401 })
    );
  }

  try {
    const sp = req.nextUrl.searchParams;
    const page = Math.max(1, Number(sp.get("page") || 1));
    const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 14)));
    const offset = (page - 1) * limit;
    const status = (sp.get("status") || "").trim().toLowerCase();

    const conds = [`(o.customer_id = $1 OR o.seller_id = $1)`];
    const vals: unknown[] = [user.id];
    if (status && status !== "all") {
      vals.push(status);
      conds.push(`LOWER(o.order_status) = $${vals.length}`);
    }
    const where = `WHERE ${conds.join(" AND ")}`;

    const listRes = await dbQuery<Record<string, unknown> & { _totalCount: number }>(
      `SELECT
         o.id,
         o.order_number AS "orderNumber",
         o.product_id AS "productId",
         o.product_title AS "productTitle",
         p.thumbnail_url AS "productImage",
         o.quantity,
         o.total_price_etb::float AS "totalAmount",
         o.order_status AS status,
         s.full_name AS "sellerName",
         o.shipping_address AS "shippingAddress",
         o.payment_method AS "paymentMethod",
         o.history AS "trackingSteps",
         o.created_at AS "createdAt",
         COUNT(*) OVER()::int AS "_totalCount"
       FROM orders o
       LEFT JOIN products p ON p.id = o.product_id
       LEFT JOIN users s ON s.id = o.seller_id
       ${where}
       ORDER BY o.created_at DESC
       LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
      [...vals, limit, offset]
    );

    const total = listRes.rows[0]
      ? Number(listRes.rows[0]._totalCount ?? listRes.rows.length)
      : 0;
    const items = listRes.rows.map(({ _totalCount, ...rest }) => rest);

    return withCors(
      req,
      NextResponse.json({
        items,
        page,
        limit,
        total,
        hasMore: page * limit < total,
      })
    );
  } catch (err) {
    console.error("[GET /api/orders]", err);
    return withCors(
      req,
      NextResponse.json(
        { code: "SERVER_ERROR", error: "Failed to load orders." },
        { status: 500 }
      )
    );
  }
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Authentication required." }, { status: 401 })
    );
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) {
    return withCors(
      req,
      NextResponse.json({ error: "Invalid request payload." }, { status: 400 })
    );
  }

  const productId = String(body.productId ?? "").trim();
  const quantity = Math.max(1, Math.min(50, Math.floor(Number(body.quantity ?? 1) || 1)));
  const shippingAddress = String(body.shippingAddress ?? "").trim();
  const rawMethod = String(body.paymentMethod ?? "cash_on_delivery").trim().toLowerCase();
  const paymentMethod = rawMethod === "wallet" ? "wallet" : "cash_on_delivery";
  const note = body.note ? String(body.note).trim().slice(0, 300) : null;

  if (!productId) {
    return withCors(
      req,
      NextResponse.json({ error: "Product ID is required." }, { status: 400 })
    );
  }
  if (shippingAddress.length < 4) {
    return withCors(
      req,
      NextResponse.json(
        { error: "Please provide a delivery or meetup address (at least 4 characters)." },
        { status: 400 }
      )
    );
  }

  const client = await getPool().connect();
  let orderId = "";
  let orderNumber = "";
  let productTitle = "";
  let productImage: string | null = null;
  let sellerId = "";
  let sellerName = "";
  let totalAmount = 0;
  let listingType = "buy";

  try {
    await client.query("BEGIN");

    const prodRes = await client.query<{
      id: string;
      title: string;
      price_etb: string;
      listing_type: string;
      seller_id: string;
      seller_name: string;
      thumbnail_url: string | null;
      status: string;
      availability_status: string;
      quantity: number | null;
    }>(
      `SELECT
         p.id, p.title, p.price_etb::text, p.listing_type, p.seller_id,
         u.full_name AS seller_name, p.thumbnail_url, p.status,
         p.availability_status, p.quantity
       FROM products p
       JOIN users u ON u.id = p.seller_id
       WHERE p.id = $1
       FOR UPDATE OF p`,
      [productId]
    );

    const product = prodRes.rows[0];
    if (!product) {
      await client.query("ROLLBACK");
      return withCors(
        req,
        NextResponse.json({ error: "Product not found." }, { status: 404 })
      );
    }
    if (product.seller_id === user.id) {
      await client.query("ROLLBACK");
      return withCors(
        req,
        NextResponse.json(
          { error: "You cannot place an order on your own product." },
          { status: 400 }
        )
      );
    }
    if (
      product.status !== "active" ||
      product.availability_status !== "available"
    ) {
      await client.query("ROLLBACK");
      return withCors(
        req,
        NextResponse.json(
          { error: "This item is currently sold out or unavailable." },
          { status: 409 }
        )
      );
    }

    listingType = product.listing_type.toLowerCase();
    if (
      listingType === "buy" &&
      product.quantity !== null &&
      product.quantity < quantity
    ) {
      await client.query("ROLLBACK");
      return withCors(
        req,
        NextResponse.json(
          { error: `Only ${product.quantity} item(s) available in stock.` },
          { status: 409 }
        )
      );
    }

    totalAmount = Number(product.price_etb) * quantity;
    productTitle = product.title;
    productImage = product.thumbnail_url;
    sellerId = product.seller_id;
    sellerName = product.seller_name;

    let paymentStatus = "pending";
    if (paymentMethod === "wallet") {
      const buyerRes = await client.query<{ wallet_balance_etb: string }>(
        `SELECT wallet_balance_etb::text FROM users WHERE id = $1 FOR UPDATE`,
        [user.id]
      );
      const buyerBalance = Number(buyerRes.rows[0]?.wallet_balance_etb ?? 0);
      if (buyerBalance < totalAmount) {
        await client.query("ROLLBACK");
        return withCors(
          req,
          NextResponse.json(
            {
              code: "INSUFFICIENT_WALLET_BALANCE",
              error: `Insufficient wallet balance (${buyerBalance} ETB) for ${totalAmount} ETB order.`,
            },
            { status: 402 }
          )
        );
      }

      await client.query(
        `UPDATE users SET wallet_balance_etb = wallet_balance_etb - $2 WHERE id = $1`,
        [user.id, totalAmount]
      );
      await client.query(
        `UPDATE users SET wallet_balance_etb = wallet_balance_etb + $2 WHERE id = $1`,
        [sellerId, totalAmount]
      );
      await client.query(
        `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, description)
         VALUES ($1, $2, 'order_payment', $3, 'successful', $4)`,
        [
          `wtx-${crypto.randomUUID().slice(0, 8)}`,
          user.id,
          totalAmount,
          `Order payment: ${productTitle}`,
        ]
      );
      await client.query(
        `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, description)
         VALUES ($1, $2, 'topup', $3, 'successful', $4)`,
        [
          `wtx-${crypto.randomUUID().slice(0, 8)}`,
          sellerId,
          totalAmount,
          `Order payout received: ${productTitle}`,
        ]
      );
      paymentStatus = "paid";
    }

    if (listingType === "buy" && product.quantity !== null) {
      const remaining = Math.max(0, product.quantity - quantity);
      await client.query(
        `UPDATE products
         SET quantity = $2,
             status = CASE WHEN $2 = 0 THEN 'sold' ELSE status END,
             availability_status = CASE WHEN $2 = 0 THEN 'unavailable' ELSE availability_status END,
             updated_at = NOW()
         WHERE id = $1`,
        [productId, remaining]
      );
    }

    orderId = `ord-${crypto.randomUUID().slice(0, 10)}`;
    orderNumber = `SHR-${Date.now().toString().slice(-6)}`;
    const nowIso = new Date().toISOString();
    const initialHistory = [
      {
        title: listingType === "rent" ? "Rental Request Submitted" : "Order Placed",
        description:
          paymentMethod === "wallet"
            ? `Paid ${totalAmount} ETB via Shiromeda Wallet.`
            : "Order recorded with Pay on Delivery / Meetup.",
        timestamp: nowIso,
        isCompleted: true,
      },
    ];

    await client.query(
      `INSERT INTO orders (
         id, order_number, customer_id, seller_id, product_id, product_title,
         quantity, total_price_etb, payment_status, order_status, payment_method,
         shipping_address, internal_notes, history
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,'pending',$10,$11,$12,$13::jsonb)`,
      [
        orderId,
        orderNumber,
        user.id,
        sellerId,
        productId,
        productTitle,
        quantity,
        totalAmount,
        paymentStatus,
        paymentMethod,
        shippingAddress,
        note,
        JSON.stringify(initialHistory),
      ]
    );

    await client.query("COMMIT");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    console.error("[POST /api/orders]", err);
    return withCors(
      req,
      NextResponse.json(
        { code: "SERVER_ERROR", error: "Could not complete order placement." },
        { status: 500 }
      )
    );
  } finally {
    client.release();
  }

  invalidateAllPublicMarketplaceCache();

  void dispatchUserNotification({
    userId: sellerId,
    senderId: user.id,
    type: listingType === "rent" ? "rental_request" : "new_order",
    category: "orders",
    priority: "high",
    title:
      listingType === "rent"
        ? `New Rental Request (${orderNumber})`
        : `New Order Received (${orderNumber})`,
    body: `${user.full_name} placed a ${listingType === "rent" ? "rental request" : "purchase order"} for "${productTitle}" (${totalAmount} ETB).`,
    targetType: "order",
    targetId: orderId,
    deepLink: `/orders/${orderId}`,
    imageUrl: productImage,
    eventKey: `order_seller_${orderId}`,
  });

  void dispatchUserNotification({
    userId: user.id,
    type: "order_update",
    category: "orders",
    priority: "normal",
    title: `Order ${orderNumber} Placed`,
    body: `Your order for "${productTitle}" with ${sellerName} has been submitted.`,
    targetType: "order",
    targetId: orderId,
    deepLink: `/orders/${orderId}`,
    imageUrl: productImage,
    eventKey: `order_buyer_${orderId}`,
  });

  return withCors(
    req,
    NextResponse.json(
      {
        data: {
          id: orderId,
          orderNumber,
          productId,
          productTitle,
          productImage,
          quantity,
          totalAmount,
          status: "pending",
          sellerName,
          shippingAddress,
          paymentMethod,
          createdAt: new Date().toISOString(),
        },
      },
      { status: 201 }
    )
  );
}
