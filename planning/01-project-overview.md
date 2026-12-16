# Project overview

## Scope
Phase 1 planning and visual design only. New Flutter customer app. No production implementation, backend changes, migrations, or reference-project edits.

## Source of truth
- Backend: `pranidoctor-backend/src`, `prisma/schema.prisma`, legacy routes under `src/legacy/web/routes`.
- Recovered customer reference: `PHONE_RECOVERY/LATEST_USER_SOURCE/pranidoctor_user`.
- Backend origin: `PORT` default `3000`; mobile base is origin plus `/api` route paths. Existing Flutter uses `API_BASE_URL` dart-define and recovered dev default `192.168.10.111:3000`.

## Architecture found
Backend Express 5 + Prisma 7, canonical modules plus 600+ legacy compat route files. Customer reference uses feature-first Flutter, Riverpod 2.6.1, GoRouter 14.6.2, Dio 5.7.0, Hive, secure storage, FCM, Sentry/Crashlytics. New app should retain useful boundaries, not copy implementation.

## Product stance
Farmer-first livestock health, care, feed, service discovery, AI assistance, and commerce surfaces only where backend support exists. Bengali-first readiness, low-bandwidth resilience, accessible touch targets.

## Gaps tracked
Shop/cart/orders/product details and membership card have no confirmed complete mobile API inventory in audited routes. Treat as design placeholders and backend gaps, not committed functionality.
