# Shiromeda Admin Dashboard

Independent Next.js (App Router + TypeScript + Tailwind CSS v4) administration console for the Shiromeda Ethiopian cultural fashion marketplace.

## Key Highlights

- **Brand & Theme**: Light/White default design (`#FFFFFF` / `#F8F9F7`), Deep Green (`#0E4B30`) primary actions, Ethiopian Gold (`#D99B26`) subtle accents, official Shiromeda logos in `public/logos/`.
- **Security**: Server-side BFF proxy (`app/api/admin/`), HTTP-only `shiromeda_admin_token` cookie, CSRF origin verification, login rate limiting, Zod validation, and backend-enforced RBAC across 6 roles (`super_admin`, `administrator`, `product_manager`, `customer_support`, `finance_manager`, `content_manager`).
- **Real Data Only**: Zero hardcoded KPIs, mock users, or simulated transactions. Missing backend endpoints are documented in [`ADMIN_API_CONTRACT.md`](./ADMIN_API_CONTRACT.md).

## Environment Setup

Copy `.env.example` to `.env.local`:

```bash
cp .env.example .env.local
```

Configure `SHIROMEDA_BACKEND_URL` (server-side only):

```env
SHIROMEDA_BACKEND_URL=https://shiromeda.et
```

## Development & Verification

```bash
npm install
npm run dev
```

Verify static types, linting, and production build:

```bash
npm run typecheck
npm run lint
npm run build
```

## Production Deployment

1. Provision environment variables (`SHIROMEDA_BACKEND_URL`) in your hosting provider (Vercel, Docker, or Node server). Never place secrets in `NEXT_PUBLIC_*` variables.
2. Build and start:

```bash
npm run build
npm run start
```
