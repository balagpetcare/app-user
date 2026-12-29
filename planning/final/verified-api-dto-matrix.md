# Feature, API and DTO status matrix

See `functional-specification.md` for detailed user journeys, screen inventory, permission rules, UI states and blockers.

## Status legend

- **VERIFIED**: directly supported by inspected backend source/tests.
- **PARTIAL**: route exists; one or more schemas, role guards, transitions, deployment, or staging behavior remain unchecked.
- **NOT IMPLEMENTED**: no confirmed supported backend contract.
- **UNVERIFIED**: evidence incomplete; keep hidden/disabled.

## Transport contract

Backend envelope: success `{ "ok": true, "data": ... }`; error `{ "ok": false, "error": { "code": ..., "message": ..., "details?": ... } }`. Backend route handlers define supported methods; OpenAPI has broad method mismatches and cannot generate authoritative DTOs. Exact field mappings require matching build and redacted fixtures. No staging access supplied; no API call is claimed verified.

## API family mapping

| Status | Capability | Source path/family | Contract note |
|---|---|---|---|
| **PARTIAL** | Auth | `/api/mobile/auth/otp/request`, `/otp/verify`, `/login`, `/register`, `/refresh`, `/logout` | DTO and deployed behavior pending. |
| **PARTIAL** | Profile/settings | `/api/mobile/me`, `/settings` | Auth contract tests exist; account response fixture pending. |
| **PARTIAL** | Farm/animal/livestock | `/api/mobile/farms`, `/animals`, `/livestock`, `/batches` | Ownership and full DTOs pending. |
| **PARTIAL** | Care | `/api/mobile/health`, `/vaccines`, `/vaccination/*`, `/deworming/*`, `/treatments` | Clinical states and role rules pending. |
| **PARTIAL** | Providers/bookings | `/api/mobile/providers/doctors`, `/technicians`, `/bookings`, `/service-requests` | Booking guards and transitions verified partially in service source; complete fixture pending. |
| **PARTIAL** | AI | `/api/ai/*` | Mobile customer auth and AI consent guards observed. |
| **UNVERIFIED** | Voice | `/api/voice/*` | Not confirmed by inspected route source. |
| **PARTIAL** | Feed | `/api/mobile/feed-*`, `/feed/*`, `/feed-consumption` | Overlap/deployment contract unresolved. |
| **PARTIAL** | Notifications | `/api/mobile/notifications/*` | Compat/module path overlap requires precedence test. |
| **NOT IMPLEMENTED** | General commerce/membership | No verified general contract | Hide. |
| **PARTIAL** | Offline/sync | `/api/sync`, `/api/offline/queue` references | Idempotency/replay/conflicts unverified; no queued writes. |

## DTO inventory

No generated DTO is approved for wire use yet. Auth, profile, farm, animal, booking, job, care record, notification, upload, capability and error field-level mappings require redacted fixtures from backend build matching the target staging service. Preserve unknown response fields; do not infer enums or action payloads. Validate server errors via `error.code` and retain `details` only in safe debug diagnostics.

## Deworming owner-app Phase 0

The following endpoints are **contract-tested** using real exported handlers and mocked service boundaries. Evidence is local handler verification, with live deployment and database behavior still unverified.

| Status | Method and endpoint | Fixture paths |
|---|---|---|
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/setup | `app-user/test/fixtures/deworming/setup.json` |
| contract-tested | PUT /api/mobile/deworming/{kind}/{id}/setup | `app-user/test/fixtures/deworming/setup-put.json` |
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/plan | `app-user/test/fixtures/deworming/plan.json` |
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/products | `app-user/test/fixtures/deworming/products.json` |
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/withdrawal | `app-user/test/fixtures/deworming/withdrawal.json` |
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/events | `app-user/test/fixtures/deworming/events-get.json` |
| contract-tested | POST /api/mobile/deworming/{kind}/{id}/events | `app-user/test/fixtures/deworming/events-post.json` |
| contract-tested | GET /api/mobile/deworming/{kind}/{id}/history | `app-user/test/fixtures/deworming/history.json` |
| contract-tested | POST /api/mobile/deworming/{kind}/{id}/history | `app-user/test/fixtures/deworming/history-post.json` |
| contract-tested | GET /api/mobile/care/animals/{id} (DEWORM tasks) | `app-user/test/fixtures/deworming/care-get.json` |
| contract-tested | POST /api/mobile/care/animals/{id}/tasks/complete | `app-user/test/fixtures/deworming/care-task.json`, `app-user/test/fixtures/deworming/care-proof-required.json` |

All rows use `pranidoctor-backend/src/modules/auth/compat/deworming-app.contract.test.ts`. Fixtures are generated from the handler responses and checked on normal test runs. Record details come from the events list. The owner price fields are `priceBdt` and `priceAsOfKey`, from the same server-selected MRP row.

## Farm planning source review

The farm site, section, profile, identifier and care schedule contracts were checked against source and covered by focused tests. Live authenticated DTO and database verification remains pending. See [API mapping](../07-api-mapping.md) and [progress](../cattle-profile-farm-planning-progress.md).
