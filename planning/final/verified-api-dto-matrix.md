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

## Farm planning source review

The farm site, section, profile, identifier and care schedule contracts were checked against source and covered by focused tests. Live authenticated DTO and database verification remains pending. See [API mapping](../07-api-mapping.md) and [progress](../cattle-profile-farm-planning-progress.md).
