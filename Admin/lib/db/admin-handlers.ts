import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import bcrypt from "bcryptjs";
import { dbQuery, withDbTransaction } from "@/lib/db/pool";
import { recordAdminAuditLog } from "@/lib/db/audit";
import { ROLE_DEFAULT_PERMISSIONS } from "@/lib/permissions/rbac";
import {
  encryptGatewaySecret,
  getFinancialTopUpLimits,
  listAdminTopUpConfigs,
  normalizePresetAmounts,
} from "@/lib/payments/topup-config-helpers";
import { executeAdminVerificationAction } from "@/lib/payments/topup-verification-service";
import {
  dispatchCampaignById,
  dispatchUserNotification,
  notifyInterestedUsersForProduct,
  processDueScheduledCampaigns,
} from "@/lib/notifications/notification-service";
import {
  AD_DISPLAY_STYLES,
  AD_PLACEMENTS,
  AD_STATUSES,
  getAdvertisementAnalytics,
  getAdvertisementSettings,
  sanitizeDesignConfig,
  syncScheduledAndExpiredAds,
  updateAdvertisementSettings,
  validateDestinationUrl,
} from "@/lib/advertisements/ad-service";
import type { AdminRole, AdminUser, PaginatedResponse } from "@/types/admin";

function paginate<T>(
  items: T[],
  page: number,
  limit: number,
  total: number
): PaginatedResponse<T> {
  const totalPages = Math.max(1, Math.ceil(total / limit));
  return {
    items,
    page,
    limit,
    total,
    totalPages,
    hasMore: page < totalPages,
  };
}

export interface DbHandlerResult {
  status: number;
  data?: unknown;
  error?: string;
}

export async function handleDatabaseAdminRequest(params: {
  slug: string[];
  method: string;
  searchParams: URLSearchParams;
  body?: Record<string, unknown>;
  formData?: FormData;
  admin: AdminUser;
  ipAddress?: string;
}): Promise<DbHandlerResult> {
  const { slug, method, searchParams, body = {}, formData, admin, ipAddress } =
    params;
  const resource = slug[0];
  const id = slug[1];
  const sub = slug[2];
  const page = Math.max(1, Number(searchParams.get("page") || 1));
  const limit = Math.min(100, Math.max(1, Number(searchParams.get("limit") || 20)));
  const offset = (page - 1) * limit;
  const search = (searchParams.get("search") || "").trim();

  // ---------------- UPLOADS ----------------
  if (resource === "uploads" && id === "images" && method === "POST" && formData) {
    const uploadDir = path.join(process.cwd(), "public", "uploads");
    fs.mkdirSync(uploadDir, { recursive: true });
    const files = formData.getAll("images");
    const urls: string[] = [];
    for (const file of files) {
      if (file instanceof File) {
        const ext = path.extname(file.name) || ".jpg";
        const filename = `${Date.now()}-${crypto.randomUUID().slice(0, 8)}${ext}`;
        const buf = Buffer.from(await file.arrayBuffer());
        fs.writeFileSync(path.join(uploadDir, filename), buf);
        urls.push(`/uploads/${filename}`);
      }
    }
    return { status: 200, data: { urls } };
  }

  // ---------------- USERS ----------------
  if (resource === "users") {
    if (!id && method === "GET") {
      const status = searchParams.get("status") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(u.full_name ILIKE $${vals.length} OR u.email ILIKE $${vals.length} OR u.phone ILIKE $${vals.length})`
        );
      }
      if (status) {
        vals.push(status);
        conds.push(`u.status = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM users u ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           u.id, u.full_name AS "fullName", u.email, u.phone,
           u.avatar_url AS "avatarUrl", u.location, u.status,
           u.is_verified AS "isVerified",
           u.wallet_balance_etb::float AS "walletBalanceEtb",
           u.created_at AS "createdAt",
           COALESCE(p.cnt, 0)::int AS "totalProducts",
           COALESCE(o.cnt, 0)::int AS "totalOrders"
         FROM users u
         LEFT JOIN (SELECT seller_id, COUNT(*) AS cnt FROM products GROUP BY seller_id) p ON p.seller_id = u.id
         LEFT JOIN (SELECT customer_id, COUNT(*) AS cnt FROM orders GROUP BY customer_id) o ON o.customer_id = u.id
         ${where}
         ORDER BY u.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "POST") {
      const userId = `usr-${crypto.randomUUID().slice(0, 8)}`;
      const hash = body.password
        ? await bcrypt.hash(String(body.password), 10)
        : null;
      await dbQuery(
        `INSERT INTO users (id, full_name, email, phone, password_hash, location, status, is_verified)
         VALUES ($1, $2, $3, $4, $5, $6, 'active', TRUE)`,
        [
          userId,
          String(body.fullName || ""),
          String(body.email || "").toLowerCase(),
          String(body.phone || ""),
          hash,
          body.location ? String(body.location) : null,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "user.create",
        targetType: "user",
        targetId: userId,
        newValue: { email: body.email, fullName: body.fullName },
        ipAddress,
      });
      return { status: 201, data: { id: userId } };
    }

    if (id && !sub && method === "GET") {
      const uRes = await dbQuery(
        `SELECT
           u.id, u.full_name AS "fullName", u.email, u.phone,
           u.avatar_url AS "avatarUrl", u.location, u.status,
           u.is_verified AS "isVerified",
           u.wallet_balance_etb::float AS "walletBalanceEtb",
           u.created_at AS "createdAt",
           u.admin_notes AS "adminNotes",
           (SELECT COUNT(*)::int FROM products WHERE seller_id = u.id) AS "totalProducts",
           (SELECT COUNT(*)::int FROM orders WHERE customer_id = u.id) AS "totalOrders"
         FROM users u WHERE u.id = $1 LIMIT 1`,
        [id]
      );
      if (!uRes.rows[0]) return { status: 404, error: "User not found." };
      const actRes = await dbQuery(
        `SELECT id, action, created_at AS "createdAt"
         FROM user_activities WHERE user_id = $1 ORDER BY created_at DESC LIMIT 20`,
        [id]
      );
      return {
        status: 200,
        data: {
          user: uRes.rows[0],
          activities: actRes.rows,
          notes: [],
        },
      };
    }

    if (id && sub === "status" && method === "PATCH") {
      const nextStatus = String(body.status || "active");
      await dbQuery(`UPDATE users SET status = $1 WHERE id = $2`, [
        nextStatus,
        id,
      ]);
      await recordAdminAuditLog({
        admin,
        action: nextStatus === "suspended" ? "user.suspend" : "user.reactivate",
        targetType: "user",
        targetId: id,
        newValue: { status: nextStatus },
        ipAddress,
      });
      void dispatchUserNotification({
        userId: id,
        type: nextStatus === "suspended" ? "account_suspended" : "account_restored",
        category: "system",
        priority: "high",
        title:
          nextStatus === "suspended"
            ? "Account temporarily suspended"
            : "Account access restored",
        body:
          nextStatus === "suspended"
            ? "Your Shiromeda account was suspended by moderation. Contact support for review."
            : "Your Shiromeda account is active again.",
        deepLink: "/settings/security",
      });
      return { status: 200, data: { updated: true } };
    }

    if (id && sub === "notes" && method === "POST") {
      await dbQuery(`INSERT INTO user_activities (id, user_id, action) VALUES ($1, $2, $3)`, [
        `act-${crypto.randomUUID().slice(0, 8)}`,
        id,
        `Admin note (${admin.fullName}): ${String(body.note || "")}`,
      ]);
      return { status: 201, data: { saved: true } };
    }

    if (id && !sub && method === "PATCH") {
      await dbQuery(
        `UPDATE users SET full_name = COALESCE($1, full_name), phone = COALESCE($2, phone), status = COALESCE($3, status) WHERE id = $4`,
        [body.fullName ?? null, body.phone ?? null, body.status ?? null, id]
      );
      return { status: 200, data: { updated: true } };
    }

    if (id && !sub && method === "DELETE") {
      await dbQuery(`DELETE FROM users WHERE id = $1`, [id]);
      await recordAdminAuditLog({
        admin,
        action: "user.delete",
        targetType: "user",
        targetId: id,
        ipAddress,
      });
      return { status: 200, data: { deleted: true } };
    }
  }

  // ---------------- PRODUCTS & APPROVALS ----------------
  if (resource === "products" || resource === "approvals") {
    if (resource === "approvals" && id && sub === "approve" && method === "POST") {
      const prodRes = await dbQuery<{
        seller_id: string;
        title: string;
        category_id: string;
        listing_type: string;
        thumbnail_url: string | null;
      }>(
        `UPDATE products SET status = 'active', rejection_reason = NULL, updated_at = NOW()
         WHERE id = $1 RETURNING seller_id, title, category_id, listing_type, thumbnail_url`,
        [id]
      );
      await recordAdminAuditLog({
        admin,
        action: "product.approve",
        targetType: "product",
        targetId: id,
        ipAddress,
      });
      if (prodRes.rows[0]) {
        void dispatchUserNotification({
          userId: prodRes.rows[0].seller_id,
          type: "product_approved",
          category: "products",
          priority: "high",
          title: "Product approved & published",
          body: `"${prodRes.rows[0].title}" has been approved and is now live on Shiromeda.`,
          targetType: "product",
          targetId: id,
          deepLink: "/my-products",
          imageUrl: prodRes.rows[0].thumbnail_url,
          eventKey: `prod_approve_${id}_${Date.now()}`,
        });
        void notifyInterestedUsersForProduct({
          productId: id,
          sellerId: prodRes.rows[0].seller_id,
          categoryId: prodRes.rows[0].category_id,
          title: prodRes.rows[0].title,
          listingType: prodRes.rows[0].listing_type,
          imageUrl: prodRes.rows[0].thumbnail_url,
        });
      }
      return { status: 200, data: { approved: true } };
    }

    if (resource === "approvals" && id && sub === "reject" && method === "POST") {
      const reason = String(body.reason || "Did not meet listing guidelines.");
      const prodRes = await dbQuery<{ seller_id: string; title: string }>(
        `UPDATE products SET status = 'rejected', rejection_reason = $1, updated_at = NOW()
         WHERE id = $2 RETURNING seller_id, title`,
        [reason, id]
      );
      await recordAdminAuditLog({
        admin,
        action: "product.reject",
        targetType: "product",
        targetId: id,
        reason,
        ipAddress,
      });
      if (prodRes.rows[0]) {
        void dispatchUserNotification({
          userId: prodRes.rows[0].seller_id,
          type: "product_rejected",
          category: "products",
          priority: "high",
          title: "Product needs edits",
          body: `"${prodRes.rows[0].title}" was not approved: ${reason}`,
          targetType: "product",
          targetId: id,
          deepLink: `/my-products/${id}/edit`,
        });
      }
      return { status: 200, data: { rejected: true } };
    }

    if (!id && method === "GET") {
      const status =
        resource === "approvals" ? "pending" : searchParams.get("status") || "";
      const rawListingType = (searchParams.get("listingType") || "").toLowerCase();
      const listingType =
        rawListingType === "rent"
          ? "rent"
          : rawListingType === "buy" || rawListingType === "sale"
            ? "buy"
            : "";
      const categoryId = searchParams.get("categoryId") || "";
      const location = searchParams.get("location") || "";
      const minPrice = searchParams.get("minPrice");
      const maxPrice = searchParams.get("maxPrice");

      const conds: string[] = [];
      const vals: unknown[] = [];

      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(p.title ILIKE $${vals.length} OR u.full_name ILIKE $${vals.length})`
        );
      }
      if (status) {
        vals.push(status);
        conds.push(`p.status = $${vals.length}`);
      }
      if (listingType) {
        vals.push(listingType);
        conds.push(`LOWER(p.listing_type) = $${vals.length}`);
      }
      if (categoryId) {
        vals.push(categoryId);
        conds.push(`p.category_id = $${vals.length}`);
      }
      if (location) {
        vals.push(`%${location}%`);
        conds.push(`p.location ILIKE $${vals.length}`);
      }
      if (minPrice) {
        vals.push(Number(minPrice));
        conds.push(`p.price_etb >= $${vals.length}`);
      }
      if (maxPrice) {
        vals.push(Number(maxPrice));
        conds.push(`p.price_etb <= $${vals.length}`);
      }

      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM products p JOIN users u ON u.id = p.seller_id ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           p.id, p.title, p.description, p.price_etb::float AS "priceEtb",
           p.listing_type AS "listingType", p.rent_period AS "rentPeriod",
           p.security_deposit::float AS "securityDeposit",
           p.minimum_rental_duration AS "minimumRentalDuration",
           p.maximum_rental_duration AS "maximumRentalDuration",
           p.rental_terms AS "rentalTerms",
           p.delivery_options AS "deliveryOptions",
           p.availability_status AS "availabilityStatus",
           p.category_id AS "categoryId", c.name AS "categoryName",
           p.seller_id AS "sellerId", u.full_name AS "sellerName",
           u.email AS "sellerEmail", u.phone AS "sellerPhone",
           p.location, p.region, p.city, p.sub_city AS "subCity",
           p.condition, p.quantity, p.sizes, p.colors,
           p.images, p.status, p.rejection_reason AS "rejectionReason",
           p.views_count AS "viewsCount", p.created_at AS "createdAt"
         FROM products p
         JOIN categories c ON c.id = p.category_id
         JOIN users u ON u.id = p.seller_id
         ${where}
         ORDER BY p.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id === "bulk-status" && method === "POST") {
      const ids = Array.isArray(body.productIds) ? body.productIds : [];
      if (ids.length === 0) return { status: 400, error: "No products selected." };
      await dbQuery(
        `UPDATE products SET status = $1, updated_at = NOW() WHERE id = ANY($2::text[])`,
        [String(body.status || "suspended"), ids]
      );
      return { status: 200, data: { updated: ids.length } };
    }

    if (!id && method === "POST") {
      const newId = `prd-${crypto.randomUUID().slice(0, 8)}`;
      // Default seller falls back to first verified marketplace seller if admin creates listing directly.
      const sellerRes = await dbQuery<{ id: string }>(
        `SELECT id FROM users ORDER BY created_at ASC LIMIT 1`
      );
      const sellerId = String(body.sellerId || sellerRes.rows[0]?.id || "");
      if (!sellerId) {
        return { status: 400, error: "At least one seller user must exist first." };
      }
      const images = Array.isArray(body.images) ? body.images : [];
      const isRent = String(body.listingType || "buy").toLowerCase() === "rent";
      await dbQuery(
        `INSERT INTO products (
           id, title, description, price_etb, listing_type, rent_period,
           security_deposit, minimum_rental_duration, maximum_rental_duration,
           rental_terms, delivery_options, category_id,
           seller_id, location, condition, quantity, images, thumbnail_url, status
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17::jsonb, $18, $19)`,
        [
          newId,
          String(body.title || ""),
          String(body.description || ""),
          Number(body.priceEtb || 0),
          isRent ? "rent" : "buy",
          isRent ? String(body.rentPeriod || "day") : null,
          isRent && body.securityDeposit ? Number(body.securityDeposit) : null,
          isRent ? (body.minimumRentalDuration ? String(body.minimumRentalDuration) : "1 day") : null,
          isRent && body.maximumRentalDuration ? String(body.maximumRentalDuration) : null,
          isRent && body.rentalTerms ? String(body.rentalTerms) : null,
          body.deliveryOptions ? String(body.deliveryOptions) : "Pickup & Delivery",
          String(body.categoryId || ""),
          sellerId,
          String(body.location || "Addis Ababa"),
          String(body.condition || "New"),
          Number(body.quantity ?? 1),
          JSON.stringify(images),
          images[0] ?? null,
          String(body.status || "active"),
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "product.create",
        targetType: "product",
        targetId: newId,
        newValue: { title: body.title, priceEtb: body.priceEtb },
        ipAddress,
      });
      return { status: 201, data: { id: newId } };
    }

    if (id && !sub && method === "PATCH") {
      const images = Array.isArray(body.images) ? body.images : undefined;
      const lt = body.listingType ? String(body.listingType).toLowerCase() : null;
      const isRent = lt === "rent";
      const updatedProd = await dbQuery<{ seller_id: string; title: string }>(
        `UPDATE products SET
           title = COALESCE($1, title),
           description = COALESCE($2, description),
           price_etb = COALESCE($3, price_etb),
           listing_type = COALESCE($4, listing_type),
           rent_period = CASE WHEN $4 = 'buy' THEN NULL ELSE COALESCE($5, rent_period) END,
           security_deposit = CASE WHEN $4 = 'buy' THEN NULL ELSE COALESCE($6, security_deposit) END,
           minimum_rental_duration = CASE WHEN $4 = 'buy' THEN NULL ELSE COALESCE($7, minimum_rental_duration) END,
           rental_terms = CASE WHEN $4 = 'buy' THEN NULL ELSE COALESCE($8, rental_terms) END,
           delivery_options = COALESCE($9, delivery_options),
           category_id = COALESCE($10, category_id),
           location = COALESCE($11, location),
           condition = COALESCE($12, condition),
           quantity = COALESCE($13, quantity),
           status = COALESCE($14, status),
           images = COALESCE($15::jsonb, images),
           thumbnail_url = COALESCE($16, thumbnail_url),
           updated_at = NOW()
         WHERE id = $17
         RETURNING seller_id, title`,
        [
          body.title ?? null,
          body.description ?? null,
          body.priceEtb ?? null,
          lt,
          isRent ? (body.rentPeriod ?? "day") : null,
          isRent ? (body.securityDeposit ?? null) : null,
          isRent ? (body.minimumRentalDuration ?? null) : null,
          isRent ? (body.rentalTerms ?? null) : null,
          body.deliveryOptions ?? null,
          body.categoryId ?? null,
          body.location ?? null,
          body.condition ?? null,
          body.quantity ?? null,
          body.status ?? null,
          images ? JSON.stringify(images) : null,
          images?.[0] ?? null,
          id,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "product.update",
        targetType: "product",
        targetId: id,
        newValue: body,
        ipAddress,
      });
      if (updatedProd.rows[0] && body.status) {
        const st = String(body.status);
        if (st === "suspended" || st === "expired" || st === "active") {
          void dispatchUserNotification({
            userId: updatedProd.rows[0].seller_id,
            type:
              st === "suspended"
                ? "product_suspended"
                : st === "expired"
                  ? "product_expired"
                  : "product_approved",
            category: "products",
            title:
              st === "suspended"
                ? "Listing suspended"
                : st === "expired"
                  ? "Listing expired"
                  : "Listing active",
            body: `"${updatedProd.rows[0].title}" status changed to ${st}.`,
            targetType: "product",
            targetId: id,
            deepLink: "/my-products",
          });
        }
      }
      return { status: 200, data: { updated: true } };
    }

    if (id && !sub && method === "DELETE") {
      await dbQuery(`DELETE FROM products WHERE id = $1`, [id]);
      await recordAdminAuditLog({
        admin,
        action: "product.delete",
        targetType: "product",
        targetId: id,
        ipAddress,
      });
      return { status: 200, data: { deleted: true } };
    }
  }

  // ---------------- CATEGORIES ----------------
  if (resource === "categories") {
    if (!id && method === "GET") {
      const where = search ? `WHERE c.name ILIKE $1` : "";
      const args = search ? [`%${search}%`] : [];
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM categories c ${where}`,
        args
      );
      const listRes = await dbQuery(
        `SELECT
           c.id, c.slug, c.name, c.name_am AS "nameAm", c.name_om AS "nameOm",
           c.name_ti AS "nameTi", c.icon, c.image_url AS "imageUrl",
           c.parent_id AS "parentId", c.sort_order AS "sortOrder",
           c.is_active AS "isActive",
           COUNT(p.id)::int AS "productCount"
         FROM categories c
         LEFT JOIN products p ON p.category_id = c.id
         ${where}
         GROUP BY c.id
         ORDER BY c.sort_order ASC, c.name ASC
         LIMIT $${args.length + 1} OFFSET $${args.length + 2}`,
        [...args, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "POST") {
      const catId = String(body.slug || `cat-${crypto.randomUUID().slice(0, 6)}`);
      await dbQuery(
        `INSERT INTO categories (id, slug, name, name_am, name_om, name_ti, sort_order, is_active)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [
          catId,
          String(body.slug || catId),
          String(body.name || ""),
          body.nameAm || null,
          body.nameOm || null,
          body.nameTi || null,
          Number(body.sortOrder ?? 0),
          body.isActive !== false,
        ]
      );
      return { status: 201, data: { id: catId } };
    }

    if (id && method === "PATCH") {
      await dbQuery(
        `UPDATE categories SET
           name = COALESCE($1, name),
           slug = COALESCE($2, slug),
           name_am = COALESCE($3, name_am),
           name_om = COALESCE($4, name_om),
           name_ti = COALESCE($5, name_ti),
           sort_order = COALESCE($6, sort_order),
           is_active = COALESCE($7, is_active)
         WHERE id = $8`,
        [
          body.name ?? null,
          body.slug ?? null,
          body.nameAm ?? null,
          body.nameOm ?? null,
          body.nameTi ?? null,
          body.sortOrder ?? null,
          body.isActive ?? null,
          id,
        ]
      );
      return { status: 200, data: { updated: true } };
    }

    if (id && method === "DELETE") {
      const cnt = await dbQuery<{ c: number }>(
        `SELECT COUNT(*)::int AS c FROM products WHERE category_id = $1`,
        [id]
      );
      if ((cnt.rows[0]?.c ?? 0) > 0) {
        return {
          status: 409,
          error: "Cannot delete a category that still has assigned products.",
        };
      }
      await dbQuery(`DELETE FROM categories WHERE id = $1`, [id]);
      return { status: 200, data: { deleted: true } };
    }
  }

  // ---------------- ORDERS ----------------
  if (resource === "orders") {
    if (!id && method === "GET") {
      const status = searchParams.get("status") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(o.order_number ILIKE $${vals.length} OR c.full_name ILIKE $${vals.length} OR s.full_name ILIKE $${vals.length})`
        );
      }
      if (status) {
        vals.push(status);
        conds.push(`o.order_status = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM orders o JOIN users c ON c.id = o.customer_id JOIN users s ON s.id = o.seller_id ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           o.id, o.order_number AS "orderNumber",
           o.customer_id AS "customerId", c.full_name AS "customerName",
           o.seller_id AS "sellerId", s.full_name AS "sellerName",
           o.product_title AS "productTitle", o.quantity,
           o.total_price_etb::float AS "totalPriceEtb",
           o.payment_status AS "paymentStatus", o.order_status AS "orderStatus",
           o.payment_method AS "paymentMethod", o.internal_notes AS "internalNotes",
           o.created_at AS "createdAt"
         FROM orders o
         JOIN users c ON c.id = o.customer_id
         JOIN users s ON s.id = o.seller_id
         ${where}
         ORDER BY o.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id && method === "PATCH") {
      const nextOrderStatus = String(body.status || "confirmed");
      const ordRes = await dbQuery<{
        customer_id: string;
        seller_id: string;
        order_number: string;
        product_title: string;
      }>(
        `UPDATE orders SET order_status = $1, internal_notes = $2, updated_at = NOW()
         WHERE id = $3
         RETURNING customer_id, seller_id, order_number, product_title`,
        [nextOrderStatus, body.note ?? null, id]
      );
      await recordAdminAuditLog({
        admin,
        action: "order.update",
        targetType: "order",
        targetId: id,
        newValue: { status: nextOrderStatus },
        reason: body.note ? String(body.note) : undefined,
        ipAddress,
      });
      const ord = ordRes.rows[0];
      if (ord) {
        void dispatchUserNotification({
          userId: ord.customer_id,
          type: "order_update",
          category: "orders",
          priority: "high",
          title: `Order ${ord.order_number} ${nextOrderStatus}`,
          body: `Your order for "${ord.product_title}" is now ${nextOrderStatus}.`,
          targetType: "order",
          targetId: id,
          deepLink: `/orders/${id}`,
        });
      }
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- WALLETS ----------------
  if (resource === "wallets") {
    if (id === "overview" && method === "GET") {
      const res = await dbQuery<{
        liabilities: string;
        topups: string;
        deductions: string;
        pending: number;
        failed: number;
      }>(`
        SELECT
          COALESCE((SELECT SUM(wallet_balance_etb) FROM users), 0)::text AS liabilities,
          COALESCE((SELECT SUM(amount_etb) FROM wallet_transactions WHERE type = 'topup' AND status = 'successful'), 0)::text AS topups,
          COALESCE((SELECT SUM(amount_etb) FROM wallet_transactions WHERE type = 'post_deduction' AND status = 'successful'), 0)::text AS deductions,
          (SELECT COUNT(*)::int FROM wallet_transactions WHERE status = 'pending') AS pending,
          (SELECT COUNT(*)::int FROM wallet_transactions WHERE status = 'failed') AS failed
      `);
      const r = res.rows[0];
      return {
        status: 200,
        data: {
          totalLiabilitiesEtb: Number(r?.liabilities ?? 0),
          totalTopUpsEtb: Number(r?.topups ?? 0),
          totalDeductionsEtb: Number(r?.deductions ?? 0),
          pendingTransactionsCount: r?.pending ?? 0,
          failedTransactionsCount: r?.failed ?? 0,
        },
      };
    }

    if (id === "transactions" && method === "GET") {
      const where = search
        ? `WHERE u.full_name ILIKE $1 OR wt.id ILIKE $1 OR wt.description ILIKE $1`
        : "";
      const args = search ? [`%${search}%`] : [];
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM wallet_transactions wt JOIN users u ON u.id = wt.user_id ${where}`,
        args
      );
      const listRes = await dbQuery(
        `SELECT
           wt.id, wt.user_id AS "userId", u.full_name AS "userName",
           wt.type, wt.amount_etb::float AS "amountEtb", wt.status,
           wt.payment_method AS "paymentMethod", wt.provider_reference AS "providerReference",
           wt.description, wt.created_at AS "createdAt"
         FROM wallet_transactions wt
         JOIN users u ON u.id = wt.user_id
         ${where}
         ORDER BY wt.created_at DESC
         LIMIT $${args.length + 1} OFFSET $${args.length + 2}`,
        [...args, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id && sub === "adjust" && method === "POST") {
      const amount = Number(body.amountEtb || 0);
      const type = String(body.type || "manual_credit");
      const reason = String(body.reason || "");
      const idempotencyKey = body.idempotencyKey
        ? String(body.idempotencyKey)
        : `adj-${crypto.randomUUID()}`;
      if (amount <= 0 || reason.trim().length < 5) {
        return {
          status: 400,
          error: "Positive amount and clear audit reason are required.",
        };
      }

      const result = await withDbTransaction(async (client) => {
        const existing = await client.query(
          `SELECT id FROM wallet_transactions WHERE idempotency_key = $1`,
          [idempotencyKey]
        );
        if (existing.rows.length > 0) {
          return { ok: true, id: existing.rows[0].id };
        }
        const userRes = await client.query<{ wallet_balance_etb: string }>(
          `SELECT wallet_balance_etb FROM users WHERE id = $1 FOR UPDATE`,
          [id]
        );
        if (!userRes.rows[0]) {
          return { ok: false, error: "Target user not found.", status: 404 };
        }
        const currentBal = Number(userRes.rows[0].wallet_balance_etb);
        const delta = type === "manual_debit" ? -amount : amount;
        if (currentBal + delta < 0) {
          return {
            ok: false,
            error: "Insufficient wallet balance for debit.",
            status: 400,
          };
        }
        await client.query(
          `UPDATE users SET wallet_balance_etb = wallet_balance_etb + $1 WHERE id = $2`,
          [delta, id]
        );
        const txId = `wtx-${crypto.randomUUID().slice(0, 8)}`;
        await client.query(
          `INSERT INTO wallet_transactions (id, user_id, type, amount_etb, status, description, idempotency_key)
           VALUES ($1, $2, $3, $4, 'successful', $5, $6)`,
          [txId, id, type, amount, reason, idempotencyKey]
        );
        return { ok: true, id: txId, prevBal: currentBal, newBal: currentBal + delta };
      });

      if (!result.ok) {
        return { status: result.status ?? 400, error: result.error };
      }

      await recordAdminAuditLog({
        admin,
        action: "wallet.adjust",
        targetType: "user_wallet",
        targetId: id,
        previousValue: { balanceEtb: result.prevBal },
        newValue: { balanceEtb: result.newBal, type, amount },
        reason,
        ipAddress,
      });

      return { status: 200, data: { transactionId: result.id } };
    }
  }

  // ---------------- PAYMENTS ----------------
  if (resource === "payments") {
    if (id === "verifications") {
      if (!sub && method === "GET") {
        const statusFilter = (searchParams.get("status") || "").trim().toUpperCase();
        const providerFilter = (searchParams.get("provider") || "").trim().toLowerCase();
        const dateFrom = (searchParams.get("dateFrom") || "").trim();
        const dateTo = (searchParams.get("dateTo") || "").trim();
        const minAmount = searchParams.get("minAmount");
        const maxAmount = searchParams.get("maxAmount");

        const conds: string[] = [];
        const vals: unknown[] = [];

        if (search) {
          vals.push(`%${search}%`);
          conds.push(
            `(r.id ILIKE $${vals.length} OR u.full_name ILIKE $${vals.length} OR u.email ILIKE $${vals.length} OR COALESCE(r.transaction_reference, '') ILIKE $${vals.length} OR COALESCE(r.sender_name, '') ILIKE $${vals.length})`
          );
        }
        if (statusFilter && statusFilter !== "ALL") {
          vals.push(statusFilter);
          conds.push(`r.verification_status = $${vals.length}`);
        }
        if (providerFilter) {
          vals.push(providerFilter);
          conds.push(`r.payment_provider = $${vals.length}`);
        }
        if (dateFrom) {
          vals.push(dateFrom);
          conds.push(`r.created_at >= $${vals.length}::timestamptz`);
        }
        if (dateTo) {
          vals.push(dateTo);
          conds.push(`r.created_at <= $${vals.length}::timestamptz`);
        }
        if (minAmount && Number.isFinite(Number(minAmount))) {
          vals.push(Number(minAmount));
          conds.push(`r.requested_amount >= $${vals.length}`);
        }
        if (maxAmount && Number.isFinite(Number(maxAmount))) {
          vals.push(Number(maxAmount));
          conds.push(`r.requested_amount <= $${vals.length}`);
        }

        const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
        const [countRes, listRes, countsSummary] = await Promise.all([
          dbQuery<{ total: number }>(
            `SELECT COUNT(*)::int AS total FROM wallet_topup_requests r JOIN users u ON u.id = r.user_id ${where}`,
            vals
          ),
          dbQuery(
            `SELECT
               r.id,
               r.user_id AS "userId",
               u.full_name AS "userName",
               u.email AS "userEmail",
               u.phone AS "userPhone",
               r.payment_provider AS "paymentProvider",
               r.provider_name AS "providerName",
               r.requested_amount::float AS "requestedAmount",
               r.fee_amount::float AS "feeAmount",
               r.total_payable::float AS "totalPayable",
               r.currency,
               r.transaction_reference AS "transactionReference",
               r.extracted_amount::float AS "extractedAmount",
               r.sender_name AS "senderName",
               r.sender_phone AS "senderPhone",
               r.transaction_date AS "transactionDate",
               r.ocr_status AS "ocrStatus",
               r.ocr_confidence::float AS "ocrConfidence",
               r.duplicate_signals AS "duplicateSignals",
               r.suspicious_signals AS "suspiciousSignals",
               r.verification_status AS "verificationStatus",
               r.rejection_reason AS "rejectionReason",
               (r.receipt_storage_key IS NOT NULL) AS "hasReceipt",
               r.created_at AS "createdAt"
             FROM wallet_topup_requests r
             JOIN users u ON u.id = r.user_id
             ${where}
             ORDER BY r.created_at DESC
             LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
            [...vals, limit, offset]
          ),
          dbQuery<{ pending_review_count: number; flagged_count: number }>(`
            SELECT
              COUNT(*) FILTER (WHERE verification_status IN ('PENDING_REVIEW','UNDER_REVIEW','OCR_FAILED'))::int AS pending_review_count,
              COUNT(*) FILTER (WHERE verification_status IN ('DUPLICATE_DETECTED','SUSPICIOUS'))::int AS flagged_count
            FROM wallet_topup_requests
          `),
        ]);

        return {
          status: 200,
          data: {
            ...paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
            summary: {
              pendingReviewCount: countsSummary.rows[0]?.pending_review_count ?? 0,
              flaggedCount: countsSummary.rows[0]?.flagged_count ?? 0,
            },
          },
        };
      }

      if (sub && method === "GET") {
        const detailRes = await dbQuery<Record<string, unknown>>(
          `SELECT
             r.*,
             u.full_name AS "userName",
             u.email AS "userEmail",
             u.phone AS "userPhone",
             u.created_at AS "userCreatedAt",
             u.wallet_balance_etb::float AS "userWalletBalanceEtb"
           FROM wallet_topup_requests r
           JOIN users u ON u.id = r.user_id
           WHERE r.id = $1
           LIMIT 1`,
          [sub]
        );
        const row = detailRes.rows[0];
        if (!row) {
          return { status: 404, error: "Top-up verification request not found." };
        }

        const [auditRes, userRecentTx] = await Promise.all([
          dbQuery(
            `SELECT id, actor_type AS "actorType", actor_id AS "actorId", action,
                    previous_status AS "previousStatus", new_status AS "newStatus",
                    verification_method AS "verificationMethod", notes, created_at AS "createdAt"
             FROM payment_verification_audit_logs
             WHERE payment_request_id = $1
             ORDER BY created_at DESC`,
            [sub]
          ),
          dbQuery(
            `SELECT id, type, amount_etb::float AS "amountEtb", status, provider_reference AS "providerReference", created_at AS "createdAt"
             FROM wallet_transactions
             WHERE user_id = $1
             ORDER BY created_at DESC
             LIMIT 6`,
            [row.user_id]
          ),
        ]);

        return {
          status: 200,
          data: {
            id: row.id,
            userId: row.user_id,
            userName: row.userName,
            userEmail: row.userEmail,
            userPhone: row.userPhone,
            userCreatedAt: row.userCreatedAt,
            userWalletBalanceEtb: Number(row.userWalletBalanceEtb ?? 0),
            paymentProvider: row.payment_provider,
            providerName: row.provider_name,
            requestedAmount: Number(row.requested_amount ?? 0),
            feeAmount: Number(row.fee_amount ?? 0),
            totalPayable: Number(row.total_payable ?? 0),
            currency: row.currency ?? "ETB",
            transactionReference: row.transaction_reference ?? null,
            normalizedTransactionReference: row.normalized_transaction_reference ?? null,
            paymentId: row.payment_id ?? null,
            receiptNumber: row.receipt_number ?? null,
            extractedAmount:
              row.extracted_amount !== null && row.extracted_amount !== undefined
                ? Number(row.extracted_amount)
                : null,
            senderName: row.sender_name ?? null,
            senderPhone: row.sender_phone ?? null,
            receiverName: row.receiver_name ?? null,
            receiverIdentifier: row.receiver_identifier ?? null,
            transactionDate: row.transaction_date ?? null,
            transactionTime: row.transaction_time ?? null,
            receiptMimeType: row.receipt_mime_type ?? null,
            receiptSizeBytes: row.receipt_size_bytes ?? null,
            receiptFileHash: row.receipt_file_hash ?? null,
            receiptPreviewUrl: row.receipt_storage_key
              ? `/api/admin/topup-requests/${row.id}/receipt`
              : null,
            ocrEngine: row.ocr_engine ?? null,
            ocrStatus: row.ocr_status ?? "PENDING",
            ocrConfidence: Number(row.ocr_confidence ?? 0),
            ocrResult: row.ocr_result ?? null,
            ocrRawText: row.ocr_raw_text ?? null,
            duplicateSignals: row.duplicate_signals ?? [],
            suspiciousSignals: row.suspicious_signals ?? [],
            verificationStatus: row.verification_status,
            verificationMethod: row.verification_method ?? null,
            adminId: row.admin_id ?? null,
            adminNote: row.admin_note ?? null,
            rejectionReason: row.rejection_reason ?? null,
            walletTransactionId: row.wallet_transaction_id ?? null,
            approvedAt: row.approved_at ?? null,
            createdAt: row.created_at,
            updatedAt: row.updated_at,
            auditLogs: auditRes.rows,
            recentUserTransactions: userRecentTx.rows,
          },
        };
      }

      if (sub && slug[3] === "action" && method === "POST") {
        const action = String(body.action ?? "") as
          | "approve"
          | "reject"
          | "request_info"
          | "mark_suspicious"
          | "escalate";
        if (
          ![
            "approve",
            "reject",
            "request_info",
            "mark_suspicious",
            "escalate",
          ].includes(action)
        ) {
          return { status: 400, error: "Unsupported verification action." };
        }
        return executeAdminVerificationAction({
          requestId: sub,
          action,
          admin,
          note: body.note ? String(body.note) : undefined,
          rejectionReason: body.rejectionReason
            ? String(body.rejectionReason)
            : undefined,
          verificationMethod:
            body.verificationMethod === "provider_api" ||
            body.verificationMethod === "exception_override"
              ? body.verificationMethod
              : "manual_admin_review",
          allowDuplicateException: body.allowDuplicateException === true,
          ipAddress: ipAddress ?? "unknown",
        });
      }
    }

    if (id === "configs") {
      if (!sub && method === "GET") {
        const [items, limits] = await Promise.all([
          listAdminTopUpConfigs(),
          getFinancialTopUpLimits(),
        ]);
        return { status: 200, data: { items, limits } };
      }

      if (!sub && method === "POST") {
        const code = String(body.code ?? "")
          .trim()
          .toLowerCase()
          .replace(/[^a-z0-9_-]/g, "_");
        const name = String(body.name ?? "").trim();
        if (!code || !name) {
          return {
            status: 400,
            error: "Provider code and display name are required.",
          };
        }

        const dup = await dbQuery<{ id: string }>(
          `SELECT id FROM payment_topup_configs WHERE LOWER(code) = $1 LIMIT 1`,
          [code]
        );
        if (dup.rows[0]) {
          return {
            status: 409,
            error: `A payment method with code "${code}" already exists.`,
          };
        }

        const minAmount = Math.max(1, Number(body.minAmountEtb ?? 10));
        const maxAmount = Math.max(minAmount, Number(body.maxAmountEtb ?? 100000));
        const feePercent = Math.max(0, Number(body.feePercent ?? 0));
        const flatFee = Math.max(0, Number(body.flatFeeEtb ?? 0));
        const providerType = ["mobile_money", "gateway", "bank_transfer"].includes(
          String(body.providerType)
        )
          ? String(body.providerType)
          : "mobile_money";
        const environment =
          String(body.environment) === "production" ? "production" : "sandbox";
        const enabled = body.enabled !== false;
        const presets = normalizePresetAmounts(body.presetAmounts);
        const sortOrder = Math.max(0, Number(body.sortOrder ?? 10));

        const rawSecret = String(body.apiSecret ?? "").trim();
        const secretData = rawSecret ? encryptGatewaySecret(rawSecret) : null;

        const cfgId = `paycfg-${crypto.randomUUID().slice(0, 10)}`;
        await dbQuery(
          `INSERT INTO payment_topup_configs (
             id, code, name, provider_type, description, environment, enabled,
             min_amount_etb, max_amount_etb, fee_percent, flat_fee_etb, preset_amounts,
             merchant_id, short_code, account_name, account_number,
             checkout_base_url, callback_url, secret_key_hint, secret_key_encrypted,
             instructions, sort_order
           ) VALUES (
             $1, $2, $3, $4, $5, $6, $7,
             $8, $9, $10, $11, $12::jsonb,
             $13, $14, $15, $16,
             $17, $18, $19, $20,
             $21, $22
           )`,
          [
            cfgId,
            code,
            name,
            providerType,
            body.description ? String(body.description).trim() : null,
            environment,
            enabled,
            minAmount,
            maxAmount,
            feePercent,
            flatFee,
            JSON.stringify(presets),
            body.merchantId ? String(body.merchantId).trim() : null,
            body.shortCode ? String(body.shortCode).trim() : null,
            body.accountName ? String(body.accountName).trim() : null,
            body.accountNumber ? String(body.accountNumber).trim() : null,
            body.checkoutBaseUrl ? String(body.checkoutBaseUrl).trim() : null,
            body.callbackUrl ? String(body.callbackUrl).trim() : null,
            secretData?.hint ?? null,
            secretData?.encrypted ?? null,
            body.instructions ? String(body.instructions).trim() : null,
            sortOrder,
          ]
        );

        await recordAdminAuditLog({
          admin,
          action: "payment_config.create",
          targetType: "payment_topup_config",
          targetId: cfgId,
          newValue: { code, name, providerType, environment, enabled, minAmount, maxAmount },
          ipAddress,
        });

        const updated = await listAdminTopUpConfigs();
        return {
          status: 201,
          data: updated.find((item) => item.id === cfgId) ?? { id: cfgId },
        };
      }

      if (sub && method === "PATCH") {
        const existingRes = await dbQuery(
          `SELECT id, code, name, enabled, environment FROM payment_topup_configs WHERE id = $1 LIMIT 1`,
          [sub]
        );
        const existing = existingRes.rows[0];
        if (!existing) {
          return { status: 404, error: "Payment configuration not found." };
        }

        const minAmount =
          body.minAmountEtb !== undefined
            ? Math.max(1, Number(body.minAmountEtb))
            : null;
        const maxAmount =
          body.maxAmountEtb !== undefined
            ? Math.max(minAmount ?? 1, Number(body.maxAmountEtb))
            : null;
        const rawSecret = String(body.apiSecret ?? "").trim();
        const secretData = rawSecret ? encryptGatewaySecret(rawSecret) : null;

        await dbQuery(
          `UPDATE payment_topup_configs SET
             name = COALESCE($1, name),
             provider_type = COALESCE($2, provider_type),
             description = CASE WHEN $3::boolean THEN $4 ELSE description END,
             environment = COALESCE($5, environment),
             enabled = COALESCE($6, enabled),
             min_amount_etb = COALESCE($7, min_amount_etb),
             max_amount_etb = COALESCE($8, max_amount_etb),
             fee_percent = COALESCE($9, fee_percent),
             flat_fee_etb = COALESCE($10, flat_fee_etb),
             preset_amounts = COALESCE($11::jsonb, preset_amounts),
             merchant_id = CASE WHEN $12::boolean THEN $13 ELSE merchant_id END,
             short_code = CASE WHEN $14::boolean THEN $15 ELSE short_code END,
             account_name = CASE WHEN $16::boolean THEN $17 ELSE account_name END,
             account_number = CASE WHEN $18::boolean THEN $19 ELSE account_number END,
             checkout_base_url = CASE WHEN $20::boolean THEN $21 ELSE checkout_base_url END,
             callback_url = CASE WHEN $22::boolean THEN $23 ELSE callback_url END,
             instructions = CASE WHEN $24::boolean THEN $25 ELSE instructions END,
             sort_order = COALESCE($26, sort_order),
             secret_key_hint = COALESCE($27, secret_key_hint),
             secret_key_encrypted = COALESCE($28, secret_key_encrypted),
             updated_at = NOW()
           WHERE id = $29`,
          [
            body.name !== undefined ? String(body.name).trim() : null,
            body.providerType !== undefined &&
            ["mobile_money", "gateway", "bank_transfer"].includes(String(body.providerType))
              ? String(body.providerType)
              : null,
            body.description !== undefined,
            body.description ? String(body.description).trim() : null,
            body.environment === "production" || body.environment === "sandbox"
              ? String(body.environment)
              : null,
            typeof body.enabled === "boolean" ? body.enabled : null,
            minAmount,
            maxAmount,
            body.feePercent !== undefined ? Math.max(0, Number(body.feePercent)) : null,
            body.flatFeeEtb !== undefined ? Math.max(0, Number(body.flatFeeEtb)) : null,
            body.presetAmounts !== undefined
              ? JSON.stringify(normalizePresetAmounts(body.presetAmounts))
              : null,
            body.merchantId !== undefined,
            body.merchantId ? String(body.merchantId).trim() : null,
            body.shortCode !== undefined,
            body.shortCode ? String(body.shortCode).trim() : null,
            body.accountName !== undefined,
            body.accountName ? String(body.accountName).trim() : null,
            body.accountNumber !== undefined,
            body.accountNumber ? String(body.accountNumber).trim() : null,
            body.checkoutBaseUrl !== undefined,
            body.checkoutBaseUrl ? String(body.checkoutBaseUrl).trim() : null,
            body.callbackUrl !== undefined,
            body.callbackUrl ? String(body.callbackUrl).trim() : null,
            body.instructions !== undefined,
            body.instructions ? String(body.instructions).trim() : null,
            body.sortOrder !== undefined ? Math.max(0, Number(body.sortOrder)) : null,
            secretData?.hint ?? null,
            secretData?.encrypted ?? null,
            sub,
          ]
        );

        await recordAdminAuditLog({
          admin,
          action: "payment_config.update",
          targetType: "payment_topup_config",
          targetId: sub,
          previousValue: existing,
          newValue: {
            name: body.name ?? existing.name,
            enabled: body.enabled ?? existing.enabled,
            environment: body.environment ?? existing.environment,
          },
          ipAddress,
        });

        const updated = await listAdminTopUpConfigs();
        return {
          status: 200,
          data: updated.find((item) => item.id === sub) ?? { updated: true },
        };
      }

      if (sub && method === "DELETE") {
        const del = await dbQuery<{ id: string; code: string; name: string }>(
          `DELETE FROM payment_topup_configs WHERE id = $1 RETURNING id, code, name`,
          [sub]
        );
        if (!del.rows[0]) {
          return { status: 404, error: "Payment configuration not found." };
        }
        await recordAdminAuditLog({
          admin,
          action: "payment_config.delete",
          targetType: "payment_topup_config",
          targetId: sub,
          previousValue: del.rows[0],
          ipAddress,
        });
        return { status: 200, data: { deleted: true } };
      }
    }

    if (id === "limits" && method === "PUT") {
      const current = await getFinancialTopUpLimits();
      const minTopUpEtb = Math.max(1, Number(body.minTopUpEtb ?? current.minTopUpEtb));
      const maxTopUpEtb = Math.max(minTopUpEtb, Number(body.maxTopUpEtb ?? current.maxTopUpEtb));
      const nextFinancial = {
        currency: String(body.currency ?? current.currency).trim() || "ETB",
        minTopUpEtb,
        maxTopUpEtb,
        telebirrEnabled:
          typeof body.telebirrEnabled === "boolean"
            ? body.telebirrEnabled
            : current.telebirrEnabled,
      };
      await dbQuery(
        `UPDATE system_settings SET financial = $1::jsonb, updated_at = NOW() WHERE id = 'default'`,
        [JSON.stringify(nextFinancial)]
      );
      await recordAdminAuditLog({
        admin,
        action: "settings.update",
        targetType: "system_settings",
        targetId: "financial_topup_limits",
        previousValue: current,
        newValue: nextFinancial,
        ipAddress,
      });
      return { status: 200, data: nextFinancial };
    }

    if (!id && method === "GET") {
      const status = searchParams.get("status") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(pt.id ILIKE $${vals.length} OR u.full_name ILIKE $${vals.length} OR pt.provider_reference ILIKE $${vals.length})`
        );
      }
      if (status) {
        vals.push(status);
        conds.push(`pt.status = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM payment_transactions pt JOIN users u ON u.id = pt.user_id ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           pt.id, pt.user_id AS "userId", u.full_name AS "userName",
           pt.amount_etb::float AS "amountEtb", pt.payment_method AS "paymentMethod",
           pt.provider_reference AS "providerReference", pt.status,
           pt.safe_provider_payload AS "safeProviderPayload",
           pt.created_at AS "createdAt"
         FROM payment_transactions pt
         JOIN users u ON u.id = pt.user_id
         ${where}
         ORDER BY pt.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id && sub === "verify" && method === "POST") {
      const row = await dbQuery(
        `SELECT id, status FROM payment_transactions WHERE id = $1`,
        [id]
      );
      if (!row.rows[0]) return { status: 404, error: "Payment record not found." };
      return { status: 200, data: row.rows[0] };
    }
  }

  // ---------------- POSTING FEES ----------------
  if (resource === "posting-fees") {
    if (method === "GET") {
      const [polRes, statsRes] = await Promise.all([
        dbQuery(
          `SELECT daily_free_limit AS "dailyFreeLimit", additional_post_fee_etb::float AS "additionalPostFeeEtb", currency, effective_date::text AS "effectiveDate", applicable_listing_types AS "applicableListingTypes"
           FROM posting_fee_policies WHERE id = 'default' LIMIT 1`
        ),
        dbQuery<{ used_today: number; paid_count: number; revenue: string }>(`
          SELECT
            (SELECT COUNT(*)::int FROM products WHERE created_at::date = CURRENT_DATE) AS used_today,
            (SELECT COUNT(*)::int FROM wallet_transactions WHERE type = 'post_deduction' AND status = 'successful') AS paid_count,
            COALESCE((SELECT SUM(amount_etb) FROM wallet_transactions WHERE type = 'post_deduction' AND status = 'successful'), 0)::text AS revenue
        `),
      ]);
      const p = polRes.rows[0] ?? {
        dailyFreeLimit: 2,
        additionalPostFeeEtb: 25,
        currency: "ETB",
        applicableListingTypes: ["buy", "rent"],
      };
      const s = statsRes.rows[0];
      return {
        status: 200,
        data: {
          ...p,
          stats: {
            dailyFreePostsUsedToday: s?.used_today ?? 0,
            remainingFreePostsAggregate: 0,
            paidPostingCount: s?.paid_count ?? 0,
            totalPostingRevenueEtb: Number(s?.revenue ?? 0),
          },
        },
      };
    }

    if (method === "PUT") {
      await dbQuery(
        `UPDATE posting_fee_policies SET
           daily_free_limit = $1,
           additional_post_fee_etb = $2,
           currency = $3,
           effective_date = COALESCE($4::date, effective_date),
           updated_at = NOW()
         WHERE id = 'default'`,
        [
          Number(body.dailyFreeLimit ?? 2),
          Number(body.additionalPostFeeEtb ?? 25),
          String(body.currency || "ETB"),
          body.effectiveDate || null,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "settings.update",
        targetType: "posting_fee_policy",
        targetId: "default",
        newValue: body,
        ipAddress,
      });
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- LOCATIONS ----------------
  if (resource === "locations") {
    if (!id && method === "GET") {
      const level = searchParams.get("level") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(`l.name ILIKE $${vals.length}`);
      }
      if (level) {
        vals.push(level);
        conds.push(`l.level = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM locations l ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           l.id, l.name, l.level, l.parent_id AS "parentId",
           p.name AS "parentName", l.is_active AS "isActive",
           (SELECT COUNT(*)::int FROM products pr WHERE pr.location ILIKE '%' || l.name || '%' OR pr.region = l.name) AS "productCount"
         FROM locations l
         LEFT JOIN locations p ON p.id = l.parent_id
         ${where}
         ORDER BY l.level ASC, l.name ASC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "POST") {
      const locId = `loc-${crypto.randomUUID().slice(0, 8)}`;
      await dbQuery(
        `INSERT INTO locations (id, name, level, parent_id, is_active) VALUES ($1, $2, $3, $4, $5)`,
        [
          locId,
          String(body.name || ""),
          String(body.level || "region"),
          body.parentId || null,
          body.isActive !== false,
        ]
      );
      return { status: 201, data: { id: locId } };
    }

    if (id && method === "PATCH") {
      await dbQuery(
        `UPDATE locations SET name = COALESCE($1, name), level = COALESCE($2, level), parent_id = $3, is_active = COALESCE($4, is_active) WHERE id = $5`,
        [
          body.name ?? null,
          body.level ?? null,
          body.parentId ?? null,
          body.isActive ?? null,
          id,
        ]
      );
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- MESSAGING MODERATION ----------------
  if (resource === "messaging") {
    if (id === "overview" && method === "GET") {
      const res = await dbQuery<{
        conversations: number;
        messages: number;
        messages_24h: number;
        open_reports: number;
      }>(`
        SELECT
          (SELECT COUNT(*)::int FROM conversations) AS conversations,
          (SELECT COUNT(*)::int FROM messages WHERE deleted_at IS NULL) AS messages,
          (SELECT COUNT(*)::int FROM messages WHERE deleted_at IS NULL AND created_at > NOW() - INTERVAL '24 hours') AS messages_24h,
          (SELECT COUNT(*)::int FROM message_reports WHERE status = 'open') AS open_reports
      `);
      const r = res.rows[0];
      return {
        status: 200,
        data: {
          totalConversations: r?.conversations ?? 0,
          totalMessages: r?.messages ?? 0,
          messagesLast24h: r?.messages_24h ?? 0,
          openReports: r?.open_reports ?? 0,
        },
      };
    }

    if (id === "conversations" && !sub && method === "GET") {
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(b.full_name ILIKE $${vals.length} OR b.email ILIKE $${vals.length} OR v.full_name ILIKE $${vals.length} OR v.email ILIKE $${vals.length} OR COALESCE(p.title, '') ILIKE $${vals.length})`
        );
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const [countRes, listRes] = await Promise.all([
        dbQuery<{ total: number }>(
          `SELECT COUNT(*)::int AS total
           FROM conversations c
           JOIN users b ON b.id = c.buyer_id
           JOIN users v ON v.id = c.vendor_id
           LEFT JOIN products p ON p.id = c.product_id
           ${where}`,
          vals
        ),
        dbQuery(
          `SELECT
             c.id,
             b.full_name AS "buyerName",
             v.full_name AS "vendorName",
             p.title AS "productTitle",
             p.listing_type AS "listingType",
             (SELECT COUNT(*)::int FROM messages m WHERE m.conversation_id = c.id AND m.deleted_at IS NULL) AS "messageCount",
             EXISTS (
               SELECT 1 FROM user_blocks ub
               WHERE (ub.blocker_id = c.buyer_id AND ub.blocked_id = c.vendor_id)
                  OR (ub.blocker_id = c.vendor_id AND ub.blocked_id = c.buyer_id)
             ) AS "isBlocked",
             c.last_message_at AS "lastMessageAt"
           FROM conversations c
           JOIN users b ON b.id = c.buyer_id
           JOIN users v ON v.id = c.vendor_id
           LEFT JOIN products p ON p.id = c.product_id
           ${where}
           ORDER BY c.last_message_at DESC
           LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
          [...vals, limit, offset]
        ),
      ]);
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id === "reports" && !sub && method === "GET") {
      const status = searchParams.get("status") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(mr.reason ILIKE $${vals.length} OR ru.full_name ILIKE $${vals.length} OR rep.full_name ILIKE $${vals.length})`
        );
      }
      if (status) {
        vals.push(status);
        conds.push(`mr.status = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total
         FROM message_reports mr
         JOIN users rep ON rep.id = mr.reporter_id
         JOIN users ru ON ru.id = mr.reported_user_id
         ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           mr.id, mr.conversation_id AS "conversationId",
           mr.message_id AS "messageId", mr.reported_user_id AS "reportedUserId",
           ru.full_name AS "reportedUserName", rep.full_name AS "reporterName",
           mr.reason, mr.details, mr.status,
           mr.resolution_notes AS "resolutionNotes",
           mr.created_at AS "createdAt"
         FROM message_reports mr
         JOIN users rep ON rep.id = mr.reporter_id
         JOIN users ru ON ru.id = mr.reported_user_id
         ${where}
         ORDER BY mr.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    const reportId = slug[2];
    const reportAction = slug[3];

    if (id === "reports" && reportId && reportAction === "inspect" && method === "GET") {
      // Strictly scoped: admin may only view the specific reported message (never unrestricted chat history) and access is audited.
      const repRes = await dbQuery(
        `SELECT
           mr.id, mr.reason, mr.details, mr.message_id AS "messageId",
           mr.conversation_id AS "conversationId",
           m.message_text AS "reportedMessageText",
           m.created_at AS "reportedMessageAt",
           m.deleted_at IS NOT NULL AS "messageDeleted",
           p.title AS "productTitle"
         FROM message_reports mr
         LEFT JOIN messages m ON m.id = mr.message_id
         LEFT JOIN conversations c ON c.id = mr.conversation_id
         LEFT JOIN products p ON p.id = c.product_id
         WHERE mr.id = $1 LIMIT 1`,
        [reportId]
      );
      if (!repRes.rows[0]) {
        return { status: 404, error: "Message report not found." };
      }
      await recordAdminAuditLog({
        admin,
        action: "messaging.moderation_inspect",
        targetType: "message_report",
        targetId: reportId,
        reason: `Authorized moderation review of report: ${repRes.rows[0].reason}`,
        ipAddress,
      });
      return { status: 200, data: repRes.rows[0] };
    }

    if (id === "reports" && reportId && method === "PATCH") {
      const action = String(body.action || "resolved");
      const notes = body.resolutionNotes ? String(body.resolutionNotes) : null;
      const repRow = await dbQuery<{
        message_id: string | null;
        reported_user_id: string;
      }>(
        `SELECT message_id, reported_user_id FROM message_reports WHERE id = $1 LIMIT 1`,
        [reportId]
      );
      if (!repRow.rows[0]) {
        return { status: 404, error: "Message report not found." };
      }

      if (action === "delete_message" && repRow.rows[0].message_id) {
        await dbQuery(`UPDATE messages SET deleted_at = NOW() WHERE id = $1`, [
          repRow.rows[0].message_id,
        ]);
      } else if (action === "suspend_user") {
        await dbQuery(`UPDATE users SET status = 'suspended' WHERE id = $1`, [
          repRow.rows[0].reported_user_id,
        ]);
      }

      const nextStatus =
        action === "investigating"
          ? "investigating"
          : action === "dismissed"
            ? "dismissed"
            : "resolved";

      await dbQuery(
        `UPDATE message_reports
         SET status = $1, reviewed_by_admin_id = $2, resolution_notes = $3
         WHERE id = $4`,
        [nextStatus, admin.id, notes, reportId]
      );

      await recordAdminAuditLog({
        admin,
        action: "messaging.moderation_action",
        targetType: "message_report",
        targetId: reportId,
        newValue: { action, nextStatus },
        reason: notes ?? undefined,
        ipAddress,
      });

      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- REPORTS ----------------
  if (resource === "reports") {
    if (!id && method === "GET") {
      const status = searchParams.get("status") || "";
      const conds: string[] = [];
      const vals: unknown[] = [];
      if (search) {
        vals.push(`%${search}%`);
        conds.push(`(target_title ILIKE $${vals.length} OR reason ILIKE $${vals.length})`);
      }
      if (status) {
        vals.push(status);
        conds.push(`status = $${vals.length}`);
      }
      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM moderation_reports ${where}`,
        vals
      );
      const listRes = await dbQuery(
        `SELECT
           id, target_type AS "targetType", target_id AS "targetId",
           target_title AS "targetTitle", reporter_name AS "reporterName",
           reason, details, status, internal_notes AS "internalNotes",
           created_at AS "createdAt"
         FROM moderation_reports ${where}
         ORDER BY created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id && method === "PATCH") {
      const action = String(body.action || "resolved");
      const nextStatus =
        action === "investigating"
          ? "investigating"
          : action === "dismissed"
            ? "dismissed"
            : "resolved";
      await dbQuery(
        `UPDATE moderation_reports SET status = $1, internal_notes = $2, assigned_admin_id = $3 WHERE id = $4`,
        [nextStatus, body.resolutionNotes ?? null, admin.id, id]
      );
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- NOTIFICATIONS ----------------
  if (resource === "notifications") {
    if (id === "overview" && method === "GET") {
      const [notifStats, logStats, devStats, promoStats] = await Promise.all([
        dbQuery<{ total_sent: number; unread_count: number; opened_count: number }>(`
          SELECT
            COUNT(*)::int AS total_sent,
            COUNT(*) FILTER (WHERE is_read = FALSE)::int AS unread_count,
            COUNT(*) FILTER (WHERE opened_at IS NOT NULL OR is_read = TRUE)::int AS opened_count
          FROM user_notifications
        `),
        dbQuery<{ sent_push: number; failed_push: number }>(`
          SELECT
            COUNT(*) FILTER (WHERE delivery_status = 'sent')::int AS sent_push,
            COUNT(*) FILTER (WHERE delivery_status IN ('failed','invalid_token'))::int AS failed_push
          FROM notification_delivery_logs
        `),
        dbQuery<{ active_devices: number }>(`
          SELECT COUNT(*)::int AS active_devices FROM user_devices WHERE is_active = TRUE
        `),
        dbQuery<{ promo_campaigns: number; scheduled_count: number; pending_count: number }>(`
          SELECT
            COUNT(*) FILTER (WHERE type = 'promotional')::int AS promo_campaigns,
            COUNT(*) FILTER (WHERE delivery_status = 'scheduled')::int AS scheduled_count,
            COUNT(*) FILTER (WHERE delivery_status IN ('scheduled','queued','processing'))::int AS pending_count
          FROM notification_campaigns
        `),
      ]);

      const sentPush = logStats.rows[0]?.sent_push ?? 0;
      const failedPush = logStats.rows[0]?.failed_push ?? 0;
      const totalPushAttempts = sentPush + failedPush;
      const deliveryRate =
        totalPushAttempts > 0
          ? Math.round((sentPush / totalPushAttempts) * 1000) / 10
          : 100;

      return {
        status: 200,
        data: {
          totalNotificationsSent: notifStats.rows[0]?.total_sent ?? 0,
          successfulDeliveries: sentPush,
          failedDeliveries: failedPush,
          totalUnreadNotifications: notifStats.rows[0]?.unread_count ?? 0,
          totalOpenedNotifications: notifStats.rows[0]?.opened_count ?? 0,
          pendingCampaignsCount: promoStats.rows[0]?.pending_count ?? 0,
          activeDevices: devStats.rows[0]?.active_devices ?? 0,
          pushDeliveryRatePercent: deliveryRate,
          promotionalCampaignsCount: promoStats.rows[0]?.promo_campaigns ?? 0,
          scheduledCampaignsCount: promoStats.rows[0]?.scheduled_count ?? 0,
        },
      };
    }

    if (id === "process-scheduled" && method === "POST") {
      const processed = await processDueScheduledCampaigns();
      await recordAdminAuditLog({
        admin,
        action: "notifications.process_scheduled",
        targetType: "notification_campaign",
        targetId: "batch",
        newValue: processed,
        ipAddress,
      });
      return { status: 200, data: processed };
    }

    if (id === "records" && method === "GET") {
      const search = String(searchParams.get("search") || "").trim();
      const cat = String(searchParams.get("category") || "").trim().toLowerCase();
      const conds: string[] = [];
      const vals: unknown[] = [];

      if (cat && cat !== "all") {
        vals.push(cat);
        conds.push(`n.category = $${vals.length}`);
      }
      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(n.title ILIKE $${vals.length} OR n.body ILIKE $${vals.length} OR u.email ILIKE $${vals.length} OR u.full_name ILIKE $${vals.length})`
        );
      }

      const where = conds.length > 0 ? `WHERE ${conds.join(" AND ")}` : "";
      const [countRes, rowsRes] = await Promise.all([
        dbQuery<{ total: number }>(
          `SELECT COUNT(*)::int AS total
           FROM user_notifications n
           JOIN users u ON u.id = n.user_id
           ${where}`,
          vals
        ),
        dbQuery(
          `SELECT
             n.id,
             n.user_id AS "userId",
             u.full_name AS "userName",
             u.email AS "userEmail",
             n.type,
             n.category,
             n.priority,
             n.title,
             n.body,
             n.is_read AS "isRead",
             n.deep_link AS "deepLink",
             n.created_at AS "createdAt",
             COALESCE(
               (SELECT dl.delivery_status
                FROM notification_delivery_logs dl
                WHERE dl.notification_id = n.id
                ORDER BY dl.attempted_at DESC
                LIMIT 1),
               'in_app_only'
             ) AS "pushDeliveryStatus"
           FROM user_notifications n
           JOIN users u ON u.id = n.user_id
           ${where}
           ORDER BY n.created_at DESC
           LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
          [...vals, limit, offset]
        ),
      ]);

      return {
        status: 200,
        data: paginate(rowsRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "GET") {
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM notification_campaigns`
      );
      const listRes = await dbQuery(
        `SELECT
           id,
           title,
           message,
           type,
           audience,
           target_user_ids AS "targetUserIds",
           audience_config AS "audienceConfig",
           deep_link AS "deepLink",
           image_url AS "imageUrl",
           priority,
           channels,
           scheduled_at AS "scheduledAt",
           expires_at AS "expiresAt",
           COALESCE(recurrence_rule, 'none') AS "recurrenceRule",
           opened_count AS "openedCount",
           delivery_status AS "deliveryStatus",
           sent_count AS "sentCount",
           failed_count AS "failedCount",
           dispatched_at AS "dispatchedAt",
           created_at AS "createdAt"
         FROM notification_campaigns
         ORDER BY created_at DESC
         LIMIT $1 OFFSET $2`,
        [limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "POST") {
      const title = String(body.title || "").trim();
      const message = String(body.message || "").trim();
      if (!title || !message) {
        return { status: 400, error: "Title and message are required." };
      }

      const cmpId = `ntf-${crypto.randomUUID().slice(0, 8)}`;
      const isScheduled = Boolean(body.scheduledAt);
      const initialStatus = isScheduled ? "scheduled" : "queued";
      const channels = Array.isArray(body.channels) && body.channels.length > 0
        ? body.channels
        : ["in_app", "push"];
      const audienceConfig = {
        location: body.locationFilter ? String(body.locationFilter).trim() : "",
        accountStatus: body.accountStatusFilter
          ? String(body.accountStatusFilter)
          : "active",
      };

      const recurrenceRule = ["daily", "weekly", "monthly"].includes(
        String(body.recurrenceRule || "").toLowerCase()
      )
        ? String(body.recurrenceRule).toLowerCase()
        : "none";

      await dbQuery(
        `INSERT INTO notification_campaigns (
           id, title, message, type, audience, target_user_ids, audience_config,
           deep_link, image_url, priority, channels, scheduled_at, expires_at,
           recurrence_rule, delivery_status, created_by
         ) VALUES (
           $1, $2, $3, $4, $5, $6::jsonb, $7::jsonb,
           $8, $9, $10, $11::jsonb, $12, $13, $14, $15, $16
         )`,
        [
          cmpId,
          title,
          message,
          String(body.type || "announcement"),
          String(body.audience || "all_users"),
          JSON.stringify(Array.isArray(body.targetUserIds) ? body.targetUserIds : []),
          JSON.stringify(audienceConfig),
          body.deepLink ? String(body.deepLink).trim() : null,
          body.imageUrl ? String(body.imageUrl).trim() : null,
          String(body.priority || "normal"),
          JSON.stringify(channels),
          body.scheduledAt || null,
          body.expiresAt || null,
          recurrenceRule,
          initialStatus,
          admin.id,
        ]
      );

      let dispatchSummary: unknown = null;
      if (!isScheduled) {
        dispatchSummary = await dispatchCampaignById(cmpId);
      }

      await recordAdminAuditLog({
        admin,
        action: isScheduled ? "notifications.schedule" : "notifications.dispatch",
        targetType: "notification_campaign",
        targetId: cmpId,
        newValue: { title, audience: body.audience, type: body.type, dispatchSummary },
        ipAddress,
      });

      return { status: 201, data: { id: cmpId, dispatchSummary } };
    }

    if (id && sub === "retry" && method === "POST") {
      const res = await dispatchCampaignById(id, { retryFailedOnly: true });
      await recordAdminAuditLog({
        admin,
        action: "notifications.retry_failed",
        targetType: "notification_campaign",
        targetId: id,
        newValue: res,
        ipAddress,
      });
      return { status: res.ok ? 200 : 400, data: res, error: res.error };
    }

    if (id && !sub && method === "PATCH") {
      const curRes = await dbQuery<{ delivery_status: string }>(
        `SELECT delivery_status FROM notification_campaigns WHERE id = $1 LIMIT 1`,
        [id]
      );
      const cur = curRes.rows[0];
      if (!cur) return { status: 404, error: "Campaign not found." };

      if (body.action === "cancel") {
        if (cur.delivery_status === "sent") {
          return { status: 409, error: "Already sent campaigns cannot be cancelled." };
        }
        await dbQuery(
          `UPDATE notification_campaigns SET delivery_status = 'cancelled' WHERE id = $1`,
          [id]
        );
        await recordAdminAuditLog({
          admin,
          action: "notifications.cancel",
          targetType: "notification_campaign",
          targetId: id,
          ipAddress,
        });
        return { status: 200, data: { cancelled: true } };
      }

      if (body.action === "send_now") {
        if (cur.delivery_status === "sent") {
          return { status: 409, error: "Campaign has already been dispatched." };
        }
        const res = await dispatchCampaignById(id);
        await recordAdminAuditLog({
          admin,
          action: "notifications.send_now",
          targetType: "notification_campaign",
          targetId: id,
          newValue: res,
          ipAddress,
        });
        return { status: res.ok ? 200 : 400, data: res, error: res.error };
      }

      if (cur.delivery_status !== "scheduled" && cur.delivery_status !== "queued") {
        return { status: 409, error: "Only unsent scheduled campaigns can be edited." };
      }

      const nextRecurrence =
        body.recurrenceRule !== undefined
          ? ["daily", "weekly", "monthly"].includes(String(body.recurrenceRule).toLowerCase())
            ? String(body.recurrenceRule).toLowerCase()
            : "none"
          : null;

      await dbQuery(
        `UPDATE notification_campaigns
         SET title = COALESCE($1, title),
             message = COALESCE($2, message),
             deep_link = COALESCE($3, deep_link),
             image_url = COALESCE($4, image_url),
             priority = COALESCE($5, priority),
             scheduled_at = COALESCE($6, scheduled_at),
             recurrence_rule = COALESCE($7, recurrence_rule)
         WHERE id = $8`,
        [
          body.title ? String(body.title).trim() : null,
          body.message ? String(body.message).trim() : null,
          body.deepLink !== undefined ? String(body.deepLink).trim() || null : null,
          body.imageUrl !== undefined ? String(body.imageUrl).trim() || null : null,
          body.priority ? String(body.priority) : null,
          body.scheduledAt ?? null,
          nextRecurrence,
          id,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "notifications.edit_scheduled",
        targetType: "notification_campaign",
        targetId: id,
        newValue: body,
        ipAddress,
      });
      return { status: 200, data: { updated: true } };
    }

    if (id && !sub && method === "DELETE") {
      await dbQuery(`DELETE FROM notification_campaigns WHERE id = $1`, [id]);
      await recordAdminAuditLog({
        admin,
        action: "notifications.delete",
        targetType: "notification_campaign",
        targetId: id,
        ipAddress,
      });
      return { status: 200, data: { deleted: true } };
    }
  }

  // ---------------- CONTENT MANAGEMENT ----------------
  if (resource === "content") {
    if (method === "GET") {
      const res = await dbQuery(
        `SELECT
           banners, featured_product_ids AS "featuredProductIds",
           featured_category_ids AS "featuredCategoryIds",
           about_text AS "aboutText", privacy_policy_text AS "privacyPolicyText",
           terms_text AS "termsText", help_content_text AS "helpContentText", faqs
         FROM cms_content WHERE id = 'default' LIMIT 1`
      );
      return { status: 200, data: res.rows[0] ?? {} };
    }

    if (method === "PUT") {
      await dbQuery(
        `UPDATE cms_content SET
           banners = COALESCE($1::jsonb, banners),
           faqs = COALESCE($2::jsonb, faqs),
           about_text = COALESCE($3, about_text),
           privacy_policy_text = COALESCE($4, privacy_policy_text),
           terms_text = COALESCE($5, terms_text),
           updated_at = NOW()
         WHERE id = 'default'`,
        [
          body.banners ? JSON.stringify(body.banners) : null,
          body.faqs ? JSON.stringify(body.faqs) : null,
          body.aboutText ?? null,
          body.privacyPolicyText ?? null,
          body.termsText ?? null,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "content.update",
        targetType: "cms_content",
        targetId: "default",
        ipAddress,
      });
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- ADMINISTRATORS & RBAC ----------------
  if (resource === "administrators") {
    if (!id && method === "GET") {
      const where = search ? `WHERE full_name ILIKE $1 OR email ILIKE $1` : "";
      const args = search ? [`%${search}%`] : [];
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM admin_users ${where}`,
        args
      );
      const listRes = await dbQuery(
        `SELECT
           id, full_name AS "fullName", email, role, permissions, status,
           avatar_url AS "avatarUrl", last_login_at AS "lastLoginAt", created_at AS "createdAt"
         FROM admin_users ${where}
         ORDER BY created_at DESC
         LIMIT $${args.length + 1} OFFSET $${args.length + 2}`,
        [...args, limit, offset]
      );
      return {
        status: 200,
        data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (!id && method === "POST") {
      const newId = `adm-${crypto.randomUUID().slice(0, 8)}`;
      const role = (body.role || "customer_support") as AdminRole;
      const hash = await bcrypt.hash(String(body.password || "ChangeMe@123!"), 12);
      const perms = Array.isArray(body.permissions)
        ? body.permissions
        : ROLE_DEFAULT_PERMISSIONS[role];
      await dbQuery(
        `INSERT INTO admin_users (id, full_name, email, password_hash, role, permissions, status)
         VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7)`,
        [
          newId,
          String(body.fullName || ""),
          String(body.email || "").toLowerCase(),
          hash,
          role,
          JSON.stringify(perms),
          String(body.status || "active"),
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "admin.role_update",
        targetType: "admin_user",
        targetId: newId,
        newValue: { email: body.email, role },
        ipAddress,
      });
      return { status: 201, data: { id: newId } };
    }

    if (id && method === "PATCH") {
      const role = body.role as AdminRole | undefined;
      const hash =
        body.password && String(body.password).length >= 10
          ? await bcrypt.hash(String(body.password), 12)
          : null;
      await dbQuery(
        `UPDATE admin_users SET
           full_name = COALESCE($1, full_name),
           role = COALESCE($2, role),
           permissions = COALESCE($3::jsonb, permissions),
           status = COALESCE($4, status),
           password_hash = COALESCE($5, password_hash)
         WHERE id = $6`,
        [
          body.fullName ?? null,
          role ?? null,
          role ? JSON.stringify(ROLE_DEFAULT_PERMISSIONS[role]) : null,
          body.status ?? null,
          hash,
          id,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "admin.role_update",
        targetType: "admin_user",
        targetId: id,
        newValue: { role: body.role, status: body.status },
        ipAddress,
      });
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- AUDIT LOGS ----------------
  if (resource === "audit-logs" && method === "GET") {
    const action = searchParams.get("action") || "";
    const conds: string[] = [];
    const vals: unknown[] = [];
    if (search) {
      vals.push(`%${search}%`);
      conds.push(
        `(admin_name ILIKE $${vals.length} OR target_id ILIKE $${vals.length} OR COALESCE(reason, '') ILIKE $${vals.length})`
      );
    }
    if (action) {
      vals.push(action);
      conds.push(`action = $${vals.length}`);
    }
    const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
    const countRes = await dbQuery<{ total: number }>(
      `SELECT COUNT(*)::int AS total FROM audit_logs ${where}`,
      vals
    );
    const listRes = await dbQuery(
      `SELECT
         id, admin_id AS "adminId", admin_name AS "adminName",
         admin_role AS "adminRole", action, target_type AS "targetType",
         target_id AS "targetId", previous_value AS "previousValue",
         new_value AS "newValue", reason, ip_address AS "ipAddress",
         created_at AS "timestamp"
       FROM audit_logs ${where}
       ORDER BY created_at DESC
       LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
      [...vals, limit, offset]
    );
    return {
      status: 200,
      data: paginate(listRes.rows, page, limit, countRes.rows[0]?.total ?? 0),
    };
  }

  // ---------------- SYSTEM SETTINGS ----------------
  if (resource === "settings") {
    if (method === "GET") {
      const res = await dbQuery(
        `SELECT brand, marketplace, financial, application, security
         FROM system_settings WHERE id = 'default' LIMIT 1`
      );
      return { status: 200, data: res.rows[0] ?? {} };
    }

    if (method === "PUT") {
      await dbQuery(
        `UPDATE system_settings SET
           brand = COALESCE($1::jsonb, brand),
           marketplace = COALESCE($2::jsonb, marketplace),
           financial = COALESCE($3::jsonb, financial),
           application = COALESCE($4::jsonb, application),
           security = COALESCE($5::jsonb, security),
           updated_at = NOW()
         WHERE id = 'default'`,
        [
          body.brand ? JSON.stringify(body.brand) : null,
          body.marketplace ? JSON.stringify(body.marketplace) : null,
          body.financial ? JSON.stringify(body.financial) : null,
          body.application ? JSON.stringify(body.application) : null,
          body.security ? JSON.stringify(body.security) : null,
        ]
      );
      await recordAdminAuditLog({
        admin,
        action: "settings.update",
        targetType: "system_settings",
        targetId: "default",
        ipAddress,
      });
      return { status: 200, data: { updated: true } };
    }
  }

  // ---------------- ADVERTISEMENTS ----------------
  if (resource === "advertisements") {
    if (id === "analytics" && method === "GET") {
      const dateFrom = searchParams.get("dateFrom") || undefined;
      const dateTo = searchParams.get("dateTo") || undefined;
      const analytics = await getAdvertisementAnalytics({ dateFrom, dateTo });
      return { status: 200, data: analytics };
    }

    if (id === "settings") {
      if (method === "GET") {
        const settings = await getAdvertisementSettings();
        return { status: 200, data: settings };
      }
      if (method === "PUT" || method === "PATCH") {
        const updated = await updateAdvertisementSettings(body);
        await recordAdminAuditLog({
          admin,
          action: "advertisements.settings_update",
          targetType: "advertisement_settings",
          targetId: "default",
          newValue: updated,
          ipAddress,
        });
        return { status: 200, data: updated };
      }
    }

    if (id === "process-scheduled" && method === "POST") {
      const synced = await syncScheduledAndExpiredAds();
      return { status: 200, data: synced };
    }

    if (!id && method === "GET") {
      await syncScheduledAndExpiredAds();
      const status = (searchParams.get("status") || "").trim();
      const placement = (searchParams.get("placement") || "").trim();
      const displayStyle = (searchParams.get("displayStyle") || "").trim();

      const conds: string[] = [];
      const vals: unknown[] = [];

      if (search) {
        vals.push(`%${search}%`);
        conds.push(
          `(a.title ILIKE $${vals.length} OR a.slogan ILIKE $${vals.length} OR a.description ILIKE $${vals.length})`
        );
      }
      if (status && status !== "all") {
        vals.push(status);
        conds.push(`a.status = $${vals.length}`);
      }
      if (placement && placement !== "all") {
        vals.push(placement);
        conds.push(`a.placement = $${vals.length}`);
      }
      if (displayStyle && displayStyle !== "all") {
        vals.push(displayStyle);
        conds.push(`a.display_style = $${vals.length}`);
      }

      const where = conds.length ? `WHERE ${conds.join(" AND ")}` : "";
      const countRes = await dbQuery<{ total: number }>(
        `SELECT COUNT(*)::int AS total FROM advertisements a ${where}`,
        vals
      );
      const listRes = await dbQuery<{
        id: string;
        title: string;
        slogan: string;
        description: string;
        imageUrl: string;
        mobileImageUrl: string | null;
        destinationUrl: string;
        buttonText: string;
        displayStyle: string;
        designConfig: Record<string, unknown>;
        placement: string;
        targetAudience: Record<string, unknown>;
        status: string;
        priority: number;
        displayOrder: number;
        startAt: string | null;
        endAt: string | null;
        timezone: string;
        createdAt: string;
        updatedAt: string;
        impressions: number;
        uniqueImpressions: number;
        clicks: number;
      }>(
        `SELECT
           a.id, a.title, a.slogan, a.description,
           a.image_url AS "imageUrl",
           a.mobile_image_url AS "mobileImageUrl",
           a.destination_url AS "destinationUrl",
           a.button_text AS "buttonText",
           a.display_style AS "displayStyle",
           a.design_config AS "designConfig",
           a.placement,
           a.target_audience AS "targetAudience",
           a.status, a.priority,
           a.display_order AS "displayOrder",
           a.start_at AS "startAt",
           a.end_at AS "endAt",
           a.timezone,
           a.created_at AS "createdAt",
           a.updated_at AS "updatedAt",
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(DISTINCT CASE WHEN aa.event_type = 'impression' THEN COALESCE(aa.user_id, aa.session_id) END)::int AS "uniqueImpressions",
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisements a
         LEFT JOIN advertisement_analytics aa ON aa.advertisement_id = a.id
         ${where}
         GROUP BY a.id
         ORDER BY a.priority DESC, a.display_order ASC, a.created_at DESC
         LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
        [...vals, limit, offset]
      );

      const enriched = listRes.rows.map((r) => ({
        ...r,
        ctr: r.impressions > 0 ? Number(((r.clicks / r.impressions) * 100).toFixed(2)) : 0,
      }));
      return {
        status: 200,
        data: paginate(enriched, page, limit, countRes.rows[0]?.total ?? 0),
      };
    }

    if (id && !sub && method === "GET") {
      const res = await dbQuery(
        `SELECT
           id, title, slogan, description,
           image_url AS "imageUrl",
           mobile_image_url AS "mobileImageUrl",
           destination_url AS "destinationUrl",
           button_text AS "buttonText",
           display_style AS "displayStyle",
           design_config AS "designConfig",
           placement,
           target_audience AS "targetAudience",
           status, priority,
           display_order AS "displayOrder",
           start_at AS "startAt",
           end_at AS "endAt",
           timezone,
           created_at AS "createdAt",
           updated_at AS "updatedAt"
         FROM advertisements WHERE id = $1 LIMIT 1`,
        [id]
      );
      if (!res.rows[0]) {
        return { status: 404, error: "Advertisement not found" };
      }
      return { status: 200, data: res.rows[0] };
    }

    if (!id && method === "POST") {
      const title = String(body.title ?? "").trim();
      const imageUrl = String(body.imageUrl ?? "").trim();
      const displayStyle = String(body.displayStyle ?? "hero_banner");
      const placement = String(body.placement ?? "HOME_TOP");

      if (!title) {
        return { status: 400, error: "Advertisement title is required." };
      }
      if (!imageUrl) {
        return { status: 400, error: "Advertisement image URL is required." };
      }
      if (!(AD_DISPLAY_STYLES as readonly string[]).includes(displayStyle)) {
        return { status: 400, error: "Unsupported display style." };
      }
      if (!(AD_PLACEMENTS as readonly string[]).includes(placement)) {
        return { status: 400, error: "Unsupported placement." };
      }

      const urlCheck = validateDestinationUrl(String(body.destinationUrl ?? "/discover"));
      if (!urlCheck.ok) {
        return { status: 400, error: urlCheck.error };
      }

      const designCheck = sanitizeDesignConfig(
        (body.designConfig as Record<string, unknown> | undefined) ?? undefined
      );
      if (!designCheck.ok) {
        return { status: 400, error: designCheck.error };
      }

      const startAt = body.startAt ? new Date(String(body.startAt)) : null;
      const endAt = body.endAt ? new Date(String(body.endAt)) : null;
      if (startAt && Number.isNaN(startAt.getTime())) {
        return { status: 400, error: "Invalid start date/time." };
      }
      if (endAt && Number.isNaN(endAt.getTime())) {
        return { status: 400, error: "Invalid end date/time." };
      }
      if (startAt && endAt && endAt <= startAt) {
        return { status: 400, error: "End time must be after start time." };
      }

      const settings = await getAdvertisementSettings();
      let status = String(body.status ?? "draft");
      if (!(AD_STATUSES as readonly string[]).includes(status)) {
        status = "draft";
      }
      if (status === "active" || status === "scheduled") {
        if (settings.requireApproval && admin.role !== "super_admin") {
          status = "pending_approval";
        } else if (startAt && startAt.getTime() > Date.now()) {
          status = "scheduled";
        } else if (endAt && endAt.getTime() <= Date.now()) {
          status = "expired";
        } else {
          status = "active";
        }
      }

      const adId = `ad_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`;
      const targetAudience =
        body.targetAudience && typeof body.targetAudience === "object"
          ? body.targetAudience
          : { audience: "all", locations: [], categories: [] };

      const inserted = await dbQuery(
        `INSERT INTO advertisements (
           id, title, slogan, description, image_url, mobile_image_url,
           destination_url, button_text, display_style, design_config,
           placement, target_audience, status, priority, display_order,
           start_at, end_at, timezone, created_by, updated_by
         ) VALUES (
           $1, $2, $3, $4, $5, $6,
           $7, $8, $9, $10::jsonb,
           $11, $12::jsonb, $13, $14, $15,
           $16, $17, $18, $19, $19
         )
         RETURNING
           id, title, slogan, description,
           image_url AS "imageUrl",
           mobile_image_url AS "mobileImageUrl",
           destination_url AS "destinationUrl",
           button_text AS "buttonText",
           display_style AS "displayStyle",
           design_config AS "designConfig",
           placement,
           target_audience AS "targetAudience",
           status, priority,
           display_order AS "displayOrder",
           start_at AS "startAt",
           end_at AS "endAt",
           timezone,
           created_at AS "createdAt",
           updated_at AS "updatedAt"`,
        [
          adId,
          title,
          String(body.slogan ?? "").trim(),
          String(body.description ?? "").trim(),
          imageUrl,
          body.mobileImageUrl ? String(body.mobileImageUrl).trim() : null,
          urlCheck.value,
          String(body.buttonText ?? "Explore Now").trim() || "Explore Now",
          displayStyle,
          JSON.stringify(designCheck.config),
          placement,
          JSON.stringify(targetAudience),
          status,
          Math.min(100, Math.max(0, Number(body.priority ?? 5))),
          Math.min(1000, Math.max(0, Number(body.displayOrder ?? 0))),
          startAt ? startAt.toISOString() : null,
          endAt ? endAt.toISOString() : null,
          String(body.timezone ?? "Africa/Addis_Ababa"),
          admin.id,
        ]
      );

      await recordAdminAuditLog({
        admin,
        action: "advertisements.create",
        targetType: "advertisement",
        targetId: adId,
        newValue: { title, status, placement, displayStyle },
        ipAddress,
      });

      return { status: 201, data: inserted.rows[0] };
    }

    if (id && (method === "PATCH" || method === "PUT")) {
      const existingRes = await dbQuery<{
        id: string;
        status: string;
        title: string;
        slogan: string;
        description: string;
        image_url: string;
        mobile_image_url: string | null;
        destination_url: string;
        button_text: string;
        display_style: string;
        design_config: Record<string, unknown>;
        placement: string;
        target_audience: Record<string, unknown>;
        priority: number;
        display_order: number;
        start_at: string | null;
        end_at: string | null;
        timezone: string;
      }>(`SELECT * FROM advertisements WHERE id = $1 LIMIT 1`, [id]);

      const current = existingRes.rows[0];
      if (!current) {
        return { status: 404, error: "Advertisement not found" };
      }

      if (sub && ["publish", "pause", "archive", "approve", "draft"].includes(sub)) {
        const nextStatusMap: Record<string, string> = {
          publish:
            current.start_at && new Date(current.start_at).getTime() > Date.now()
              ? "scheduled"
              : "active",
          approve:
            current.start_at && new Date(current.start_at).getTime() > Date.now()
              ? "scheduled"
              : "active",
          pause: "paused",
          archive: "archived",
          draft: "draft",
        };
        const nextStatus = nextStatusMap[sub];
        const updated = await dbQuery(
          `UPDATE advertisements
           SET status = $2, updated_by = $3, updated_at = NOW()
           WHERE id = $1
           RETURNING id, status, updated_at AS "updatedAt"`,
          [id, nextStatus, admin.id]
        );
        await recordAdminAuditLog({
          admin,
          action: `advertisements.${sub}`,
          targetType: "advertisement",
          targetId: id,
          previousValue: { status: current.status },
          newValue: { status: nextStatus },
          ipAddress,
        });
        return { status: 200, data: updated.rows[0] };
      }

      const urlCheck = validateDestinationUrl(
        body.destinationUrl !== undefined
          ? String(body.destinationUrl)
          : current.destination_url
      );
      if (!urlCheck.ok) {
        return { status: 400, error: urlCheck.error };
      }

      const mergedDesign = {
        ...(current.design_config ?? {}),
        ...((body.designConfig as Record<string, unknown> | undefined) ?? {}),
      };
      const designCheck = sanitizeDesignConfig(mergedDesign);
      if (!designCheck.ok) {
        return { status: 400, error: designCheck.error };
      }

      const nextStatus =
        body.status && (AD_STATUSES as readonly string[]).includes(String(body.status))
          ? String(body.status)
          : current.status;

      const updated = await dbQuery(
        `UPDATE advertisements SET
           title = $2,
           slogan = $3,
           description = $4,
           image_url = $5,
           mobile_image_url = $6,
           destination_url = $7,
           button_text = $8,
           display_style = $9,
           design_config = $10::jsonb,
           placement = $11,
           target_audience = $12::jsonb,
           status = $13,
           priority = $14,
           display_order = $15,
           start_at = $16,
           end_at = $17,
           timezone = $18,
           updated_by = $19,
           updated_at = NOW()
         WHERE id = $1
         RETURNING
           id, title, slogan, description,
           image_url AS "imageUrl",
           mobile_image_url AS "mobileImageUrl",
           destination_url AS "destinationUrl",
           button_text AS "buttonText",
           display_style AS "displayStyle",
           design_config AS "designConfig",
           placement,
           target_audience AS "targetAudience",
           status, priority,
           display_order AS "displayOrder",
           start_at AS "startAt",
           end_at AS "endAt",
           timezone,
           created_at AS "createdAt",
           updated_at AS "updatedAt"`,
        [
          id,
          body.title !== undefined ? String(body.title).trim() : current.title,
          body.slogan !== undefined ? String(body.slogan).trim() : current.slogan,
          body.description !== undefined ? String(body.description).trim() : current.description,
          body.imageUrl !== undefined ? String(body.imageUrl).trim() : current.image_url,
          body.mobileImageUrl !== undefined
            ? (body.mobileImageUrl ? String(body.mobileImageUrl).trim() : null)
            : current.mobile_image_url,
          urlCheck.value,
          body.buttonText !== undefined
            ? String(body.buttonText).trim() || "Explore Now"
            : current.button_text,
          body.displayStyle !== undefined ? String(body.displayStyle) : current.display_style,
          JSON.stringify(designCheck.config),
          body.placement !== undefined ? String(body.placement) : current.placement,
          JSON.stringify(
            body.targetAudience !== undefined ? body.targetAudience : current.target_audience
          ),
          nextStatus,
          body.priority !== undefined ? Number(body.priority) : current.priority,
          body.displayOrder !== undefined ? Number(body.displayOrder) : current.display_order,
          body.startAt !== undefined
            ? (body.startAt ? new Date(String(body.startAt)).toISOString() : null)
            : current.start_at,
          body.endAt !== undefined
            ? (body.endAt ? new Date(String(body.endAt)).toISOString() : null)
            : current.end_at,
          body.timezone !== undefined ? String(body.timezone) : current.timezone,
          admin.id,
        ]
      );

      await recordAdminAuditLog({
        admin,
        action: "advertisements.update",
        targetType: "advertisement",
        targetId: id,
        previousValue: { title: current.title, status: current.status, placement: current.placement },
        newValue: { status: nextStatus },
        ipAddress,
      });

      return { status: 200, data: updated.rows[0] };
    }

    if (id && method === "DELETE") {
      const delRes = await dbQuery<{ id: string; title: string }>(
        `DELETE FROM advertisements WHERE id = $1 RETURNING id, title`,
        [id]
      );
      if (!delRes.rows[0]) {
        return { status: 404, error: "Advertisement not found" };
      }
      await recordAdminAuditLog({
        admin,
        action: "advertisements.delete",
        targetType: "advertisement",
        targetId: id,
        previousValue: delRes.rows[0],
        ipAddress,
      });
      return { status: 200, data: { deleted: true, id } };
    }
  }

  return {
    status: 404,
    error: `Endpoint /api/admin/${slug.join("/")} is not implemented.`,
  };
}
