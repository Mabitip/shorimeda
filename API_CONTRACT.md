# Shiromeda Next.js REST API Contract

Configure the Flutter app to point at your Next.js backend via:

```bash
flutter run --dart-define=API_BASE_URL=https://your-nextjs-domain.com
flutter build apk --release --dart-define=API_BASE_URL=https://your-nextjs-domain.com
flutter build appbundle --release --dart-define=API_BASE_URL=https://your-nextjs-domain.com
```

All endpoints accept and return JSON (`Content-Type: application/json`), except image/profile uploads (`multipart/form-data`).
Responses may either return fields directly or wrap them inside `{ "data": ... }`.

---

## 1. Authentication & Session

| Endpoint | Method | Auth | Request Body | Expected Response |
|---|---|---|---|---|
| `/api/auth/register` | `POST` | No | `fullName`, `phone`, `email`, `password`, optional `profileImage` (`multipart/form-data` when image included) | `{ accessToken, refreshToken?, user, requiresOtp?, otpReference? }`. Return `409` on duplicate email/phone. |
| `/api/auth/login` | `POST` | No | `identifier` (email or phone), `password` | `{ accessToken, refreshToken?, user, requiresOtp?, otpReference? }`. Error codes: `INVALID_CREDENTIALS`, `USER_NOT_FOUND`, `ACCOUNT_DISABLED`, `ACCOUNT_UNVERIFIED`. |
| `/api/auth/verify-otp` | `POST` | No | `code`, `identifier?`, `otpReference?`, `purpose?` (`registration\|login\|password_reset\|contact_change`) | `{ accessToken?, refreshToken?, user?, resetToken? }`. Error codes: `OTP_EXPIRED`, `OTP_INVALID`, `OTP_MAX_ATTEMPTS`, `429`. |
| `/api/auth/resend-otp` | `POST` | No | `identifier?`, `otpReference?`, `purpose?` | `200 OK` (rate limited with `429` on abuse) |
| `/api/auth/forgot-password` | `POST` | No | `identifier` | `{ message, otpReference? }` (never leak account existence) |
| `/api/auth/reset-password` | `POST` | No | `{ newPassword, identifier?, otpReference?, code?, resetToken? }` | `{ message }` |
| `/api/auth/change-password` | `POST` | Bearer | `{ currentPassword, newPassword }` | `{ message, accessToken?, refreshToken? }` |
| `/api/auth/refresh` | `POST` | No | `{ refreshToken }` | `{ accessToken, refreshToken? }` |
| `/api/auth/logout` | `POST` | Bearer | `{}` | `200 OK` |

---

## 2. User Profile, Security, Settings & Creators

| Endpoint | Method | Auth | Notes |
|---|---|---|---|
| `/api/users/me` | `GET` | Bearer | Returns `UserModel` (`id, fullName, username, email, phone, avatarUrl, location, bio, isVerified, emailVerified, phoneVerified, rating, listingsCount, salesAndRentalsCount, walletBalance, createdAt`) |
| `/api/users/me` | `PATCH` / `POST` | Bearer | Updates profile (`fullName, phone, email, location, username, bio`, or `multipart/form-data` with `profileImage`). Returns `{ user, requiresVerification?, otpReference?, pendingIdentifier?, message? }` |
| `/api/users/me/verify-contact` | `POST` | Bearer | `{ code, identifier?, otpReference? }` -> returns updated `UserModel` |
| `/api/users/me` | `DELETE` | Bearer | Account deletion. Body: `{ password?, reason?, otpCode? }` -> `{ message }` |
| `/api/users/me/settings` | `GET` / `PATCH` | Bearer | `{ pushNotifications, promotionalNotifications, generalAnnouncements, orderNotifications, walletNotifications, productApprovedNotifications, productRejectedNotifications, productStatusNotifications, profileVisibility, showPhoneOnListings, showLocationOnProfile, notificationPrivacy, allowPersonalizedRecommendations, preferredLanguage }` |
| `/api/users/me/sessions` | `GET` | Bearer | List of active sessions `[{ id, deviceName, platform, location, lastActiveAt, isCurrent }]` |
| `/api/users/me/sessions/:id` | `DELETE` | Bearer | Revoke an active device session |
| `/api/users/me/recently-viewed` | `GET` / `POST` | Bearer | `GET` returns recently viewed `ProductModel[]`; `POST` records `{ productId }` |
| `/api/users/me/device-token` | `POST` | Bearer | `{ token, platform: "android" }` for FCM push notifications |
| `/api/creators/featured` | `GET` | Optional | Returns list of `CreatorSpotlight` |
| `/api/creators/:id/follow` | `POST` | Bearer | Toggles following state |
| `/api/sellers/:id/products` | `GET` | Optional | Paginated products for seller (`?page=1&limit=14`) |

---

## 3. Home, Discovery, Categories & Products

| Endpoint | Method | Auth | Query / Body |
|---|---|---|---|
| `/api/home` | `GET` | Optional | `?location=Addis Ababa` -> `{ banners, categories, featuredKemis, trendingProducts, newArrivals, recommendedProducts, recentProducts, nearbyProducts }` |
| `/api/categories` | `GET` | Optional | List of `{ id, slug, name, imageUrl, productCount }` |
| `/api/products` | `GET` | Optional | `?page=1&limit=14&q=&category=&occasion=&region=&listingType=buy|rent&location=&minPrice=&maxPrice=&sort=newest|popular|price_asc|price_desc` |
| `/api/products/:id` | `GET` | Optional | Full `ProductModel` with `seller` object and `viewsCount` |
| `/api/products/:id/report` | `POST` | Bearer | `{ reason, details? }` |
| `/api/search/suggestions` | `GET` | Optional | `?q=habesha` -> `{ suggestions: string[] }` |

---

## 4. Seller Daily Free Posting Policy & Creation (Backend-Authoritative)

> **Security Requirement:** The Next.js backend must enforce the 2-free-posts-per-calendar-day limit and wallet deductions atomically server-side. Never trust client-provided counts.

| Endpoint | Method | Auth | Request / Response |
|---|---|---|---|
| `/api/listings/posting-allowance` | `GET` | Bearer | `{ dailyFreeLimit: 2, usedFreeToday, remainingFreeToday, paidPostFeeEtb, walletBalanceEtb, resetsAt }` |
| `/api/uploads/images` | `POST` | Bearer | `multipart/form-data` (`images[]`) -> `{ urls: string[] }` |
| `/api/products` | `POST` | Bearer | Header: `Idempotency-Key: <uuid>`. Body: `{ title, description, categoryId, price, listingType, rentPeriod?, images, thumbnailUrl?, sizes, colors, condition, location, region?, city?, locationDetails?, brand?, material?, quantity?, targetAudience?, productType?, sellerPhone?, status?, confirmWalletDeduction }`. Return `402` or `{ code: "INSUFFICIENT_WALLET_BALANCE" }` when wallet funds are insufficient. |
| `/api/products/:id` | `PATCH` / `DELETE` | Bearer | Edit or delete seller's own listing (backend must verify ownership and reject non-owners with `403`) |
| `/api/products/:id/status` | `PATCH` | Bearer | `{ status: "draft\|pending\|active\|sold\|rejected\|expired\|suspended" }` (owner-only) |
| `/api/products/:id/mark-sold` | `POST` | Bearer | Marks seller's active product as `sold` (`Sold Out`) and removes it from active shopping feeds |
| `/api/products/:id/mark-available` | `POST` | Bearer | Reactivates a `sold` product back to `active` (or `pending` per backend moderation policy) |
| `/api/products/:id/quantity` | `PATCH` | Bearer | `{ quantity: number }` — updates available stock (sets unavailable when 0 if backend rules enforce) |
| `/api/products/:id/images` | `DELETE` | Bearer | `{ imageUrl }` — removes image from seller's listing |
| `/api/products/:id/repost` | `POST` | Bearer | Header: `Idempotency-Key: <uuid>`. Body: `{ confirmWalletDeduction }`. Reposts an expired product subject to daily free allowance & wallet deduction rules. |
| `/api/users/me/products` | `GET` | Bearer | `?page=1&status=draft|active|pending|rejected|sold|expired|suspended` |
| `/api/users/me/products/stats` | `GET` | Bearer | `{ totalProducts, activeProducts, pendingApproval, soldOutProducts, rejectedProducts, expiredProducts, draftProducts, suspendedProducts }` |
| `/api/locations/regions` | `GET` | Optional | Ethiopian administrative regions & cities `[{ name, cities, centerLat, centerLng }]` |
| `/api/locations/reverse-geocode` | `GET` | Optional | `?lat=&lng=` -> `{ region, city, subCity }` |

---

## 5. Wallet & Ethiopian Payments (Telebirr, etc.)

| Endpoint | Method | Auth | Notes |
|---|---|---|---|
| `/api/wallet` | `GET` | Bearer | `{ balance, totalTopUps, totalPostingDeductions, pendingAmount, currency: "ETB" }` |
| `/api/wallet/transactions` | `GET` | Bearer | Query: `?page=1&limit=14&type=&status=&from=&to=`. Paginated `{ items: WalletTransaction[], page, limit, total, hasMore }` |
| `/api/wallet/transactions/:id` | `GET` | Bearer | Single `WalletTransaction` detail |
| `/api/payments/methods` | `GET` | Bearer | Active providers e.g. `[{ id, code: "telebirr", name: "Telebirr", description, minAmount, maxAmount, enabled }]` |
| `/api/wallet/topup/initiate` | `POST` | Bearer | Header: `Idempotency-Key`. Body: `{ amount, paymentMethod, currency: "ETB" }` -> `{ reference, checkoutUrl, transactionId, status }` |
| `/api/wallet/topup/verify/:reference` | `GET` | Bearer | Verifies transaction directly with Telebirr/payment gateway and credits wallet atomically -> `{ reference, verified, status, newBalance, message }` |

---

## 6. Orders, Wishlist, Notifications & Support

| Endpoint | Method | Auth | Notes |
|---|---|---|---|
| `/api/orders` | `GET` | Bearer | Query: `?page=1&limit=14&status=pending|confirmed|processing|shipped|delivered|cancelled`. Paginated `{ items: OrderModel[], page, limit, total, hasMore }` |
| `/api/orders/:id` | `GET` | Bearer | Full `OrderModel` including `trackingSteps` if available |
| `/api/orders/:id/tracking` | `GET` | Bearer | Returns `{ steps: OrderTrackingStep[] }` |
| `/api/wishlist` | `GET` | Bearer | Paginated wishlist products |
| `/api/wishlist/:productId` | `POST` / `DELETE` | Bearer | Add or remove product from wishlist |
| `/api/notifications` | `GET` | Bearer | Paginated notifications (`wallet_topup`, `wallet_topup_pending`, `product_approved`, `product_rejected`, `product_sold`, `new_order`, `order_update`, `security_alert`, `announcement`) |
| `/api/notifications/:id/read` | `PATCH` | Bearer | Mark single notification read |
| `/api/notifications/read-all` | `POST` | Bearer | Mark all notifications read |
| `/api/notifications/:id` | `DELETE` | Bearer | Delete a notification |
| `/api/support/config` | `GET` | Optional | `{ channels: SupportChannel[], faqs: SupportFaqItem[] }` |
| `/api/support/tickets` | `POST` | Bearer | `{ category, subject, description, referenceId? }` -> `{ ticketId, message }` |
