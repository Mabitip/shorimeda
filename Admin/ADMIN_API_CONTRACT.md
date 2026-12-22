# Shiromeda Admin Backend API Contract

This document specifies the Next.js REST API endpoints expected by the `Admin/` dashboard application (`SHIROMEDA_BACKEND_URL`).
All `/api/admin/*` routes are proxied server-side through `Admin/app/api/admin/` using HTTP-only session cookies, CSRF origin validation, rate limiting, and RBAC permission checks.

> Note: Existing public/mobile marketplace endpoints are documented in `../API_CONTRACT.md`. Any `/api/admin/*` endpoint returning HTTP `404` or `501` surfaces a clear missing-endpoint banner in the Admin UI rather than showing mock data.

## 1. Admin Authentication & Session

| Method | Backend Path | Description | Auth |
|---|---|---|---|
| `POST` | `/api/admin/auth/login` | Authenticate admin (`{ email, password }`) -> returns `{ token, admin: AdminUser }` | Public (rate-limited) |
| `POST` | `/api/admin/auth/logout` | Invalidate current admin token/session | Bearer Admin Token |
| `GET` | `/api/admin/auth/me` | Return fresh `AdminUser` identity, role & permissions | Bearer Admin Token |
| `POST` | `/api/admin/auth/forgot-password` | Send 6-digit OTP to admin email | Public |
| `POST` | `/api/admin/auth/verify-otp` | Verify 6-digit OTP (`{ email, otp }`) | Public |
| `POST` | `/api/admin/auth/reset-password` | Reset password (`{ email, otp, newPassword }`) | Public |

## 2. Dashboard Overview

- `GET /api/admin/dashboard/overview?range=today|7d|30d|90d|custom&from=&to=`
  - Permission: `dashboard.view`
  - Returns `DashboardOverview`: `kpis`, `charts` (`userGrowth`, `productTrends`, `orderTrends`, `categoryDistribution`, `walletRevenueTrends`), `recentActivities`.

## 3. Users Management (`users.*`)

- `GET /api/admin/users?page=&limit=&search=&status=` -> `PaginatedResponse<MarketplaceUser>` (`users.read`)
- `POST /api/admin/users` -> Create user (`users.write`)
- `GET /api/admin/users/:id` -> `{ user, notes, activities }` (`users.read`)
- `PATCH /api/admin/users/:id` -> Update profile/status (`users.write`)
- `PATCH /api/admin/users/:id/status` -> Suspend or reactivate (`users.write`)
- `POST /api/admin/users/:id/notes` -> Add administrative note (`users.write`)
- `DELETE /api/admin/users/:id` -> Deactivate/delete user per retention policy (`users.delete`)

## 4. Products & Approvals (`products.*`, `approvals.*`)

- `GET /api/admin/products?page=&limit=&search=&status=&categoryId=&location=&minPrice=&maxPrice=` (`products.read`)
- `POST /api/admin/products` (`products.write`)
- `PATCH /api/admin/products/:id` (`products.write`)
- `POST /api/admin/products/bulk-status` (`products.write`)
- `DELETE /api/admin/products/:id` (`products.delete`)
- `POST /api/uploads/images` (reused from mobile backend contract, `products.write`)
- `GET /api/admin/approvals?status=pending&limit=` (`approvals.read`)
- `POST /api/admin/approvals/:id/approve` (`approvals.write`)
- `POST /api/admin/approvals/:id/reject` (`{ reason }`, notifies seller, `approvals.write`)

## 5. Categories (`categories.*`)

- `GET /api/admin/categories?page=&limit=&search=` (`categories.read`)
- `POST /api/admin/categories` (`categories.write`)
- `PATCH /api/admin/categories/:id` (`categories.write`)
- `DELETE /api/admin/categories/:id` (must reject if `productCount > 0`, `categories.write`)

## 6. Orders (`orders.*`)

- `GET /api/admin/orders?page=&limit=&search=&status=` (`orders.read`)
- `PATCH /api/admin/orders/:id` (`{ status, note }`, writes audit log, `orders.write`)

## 7. Wallets & Payments (`wallets.*`, `payments.*`)

- `GET /api/admin/wallets/overview` (`wallets.read`)
- `GET /api/admin/wallets/transactions?page=&limit=&search=` (`wallets.read`)
- `POST /api/admin/wallets/:userId/adjust` (`{ type: "credit"|"debit", amountEtb, reason, idempotencyKey }`, atomic DB transaction + audit log, `wallets.adjust`)
- `GET /api/admin/payments?page=&limit=&search=&status=` (`payments.read`)
- `POST /api/admin/payments/:id/verify` (server-side provider status check, `payments.write`)

## 8. Posting Fees, Locations, Reports, Notifications, Content

- `GET /api/admin/posting-fees` & `PUT /api/admin/posting-fees` (`posting_fees.read` / `posting_fees.write`)
- `GET /api/admin/locations`, `POST /api/admin/locations`, `PATCH /api/admin/locations/:id` (`locations.*`)
- `GET /api/admin/reports`, `PATCH /api/admin/reports/:id` (`reports.*`)
- `GET /api/admin/notifications`, `POST /api/admin/notifications` (`notifications.*`)
- `GET /api/admin/content`, `PUT /api/admin/content` (`content.*`)

## 9. Administrators, Audit Logs & System Settings

- `GET /api/admin/administrators`, `POST /api/admin/administrators`, `PATCH /api/admin/administrators/:id` (`administrators.read` / `administrators.write`, Super Admin only)
- `GET /api/admin/audit-logs?page=&limit=&search=&action=` (`audit_logs.read`, immutable append-only log)
- `GET /api/admin/settings`, `PUT /api/admin/settings` (`settings.read` / `settings.write`)

## 10. RBAC Roles

Supported roles (`AdminRole`):
- `super_admin`
- `administrator`
- `product_manager`
- `customer_support`
- `finance_manager`
- `content_manager`

The Next.js backend MUST enforce all role and permission checks server-side on every endpoint.
