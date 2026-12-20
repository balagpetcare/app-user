# Final functional specification — User App

Status vocabulary: **VERIFIED** = source-confirmed; **PARTIAL** = route/feature exists but behavior, methods, schema, policy, or deployment needs validation; **NOT IMPLEMENTED** = confirmed backend feature absent; **UNVERIFIED** = evidence insufficient. Backend route source outranks generated OpenAPI on HTTP methods. No staging integration was authorized or available.

## Requirements and feature inventory

| Capability | Status | Scope / limit |
|---|---|---|
| OTP auth, login, refresh, logout | PARTIAL | `/api/mobile/auth/*` source family confirmed. DTOs and staging behavior still need contract tests. |
| Profile / settings | PARTIAL | Mobile `/me` and settings routes exist; source has auth contract tests. |
| Animals, farms, livestock, batches | PARTIAL | Route families exist. Ownership, DTOs, and full action behavior need staging verification. |
| Health, vaccines, deworming, treatments | PARTIAL | Route families exist; clinical authorization and transitions require verification. |
| Provider discovery / service bookings | PARTIAL | Booking/service flow exists; customer booking excludes `HEALTH_WORKER`; booking must follow active approved offering/species/provider rules. |
| Notifications | PARTIAL | Compat and module routers overlap; precedence and matching mobile DTO behavior require integration test. |
| AI assistant / symptom checks | PARTIAL | AI routes exist and require mobile customer auth plus AI consent. Do not equate guidance with diagnosis. |
| Voice assistant | UNVERIFIED | `/api/voice/*` routes/client contract not verified. Do not expose as working. |
| Feed / nutrition | PARTIAL | Route overlap and deployment contract unresolved. |
| Feed-product order requests | PARTIAL | Specific feed flow evidence only; not general shop/commerce. |
| General commerce, cart, checkout, orders | NOT IMPLEMENTED | No verified general commerce contract. |
| Membership card | NOT IMPLEMENTED | No confirmed endpoint/model. |
| Offline sync / mutation queue | PARTIAL | `/api/sync`, `/api/offline/queue` references exist. Retry/idempotency and conflict semantics unverified; no queued writes until proven safe. |
| Support / upload | PARTIAL | Route family exists; DTO, file constraints, and staging configuration unverified. |

## Verified API mapping and DTO boundary

Base URL is environment-supplied; no production/staging URL hardcoded. Confirmed auth route family: `/api/mobile/auth/otp/request`, `/otp/verify`, `/login`, `/register`, `/refresh`, `/logout`. Also observed `/api/mobile/me`, `/animals`, `/farms`, `/batches`, `/livestock`, `/health`, `/vaccines`, `/vaccination/*`, `/deworming/*`, `/treatments`, `/providers/doctors`, `/providers/technicians`, `/bookings`, `/service-requests`, `/mobile/notifications/*`, `/support`, and `/uploads`. AI lives under `/api/ai/*`.

Envelope documented by backend: success `{ "ok": true, "data": ... }`; error `{ "ok": false, "error": { "code": ..., "message": ..., "details?": ... } }`. Exact request/response field DTOs are **PARTIAL / pending verified fixtures**; do not generate client models from OpenAPI until route-source reconciliation. Auth credentials/tokens must never enter logs.

## Navigation requirements / screen inventory

1. Auth: phone entry → OTP verify; registration only when backend confirms eligibility.
2. Home: only verified summary data; resilient partial loading.
3. Farms and animals: list → detail → add/edit only after DTO and ownership checks confirmed.
4. Health records: history and individual vaccine/deworming/treatment flows only when endpoint/action validated.
5. Providers: list/detail → service quote/slots → booking → status/tracking; enforce service mode and provider eligibility from server.
6. Notifications: list/detail/read, only after compat precedence fixed.
7. Profile/settings/support: account, preferences, support; upload only after constraints confirmed.
8. AI: consent gate and safety notice; hide absent capabilities.
9. Feed: expose only confirmed read flows; no general shop navigation.

## UI states

Every network-backed screen needs initial loading, refresh/loading action, populated, empty-with-next-action, recoverable error with retry, auth-expired sign-in recovery, and permission/ownership-denied state. Offline: clearly label stale cached safe reads, show last refresh time, disable unsupported writes. Do not cache sensitive clinical data by default. No mutation queue until backend defines idempotency/replay/conflict rules. Request location/media permissions only at point of use; explain purpose, offer manual alternative where possible, and handle denied/permanently denied without blocking unrelated use.

## Backend gaps / implementation gate

Need matching staging URL/build ID, authorized test credentials, redacted request/response fixtures, isolated test IDs and cleanup, upload configuration, validated schemas and error details, route precedence resolution, OpenAPI generated from actual methods, sync guarantees, feed contract, voice readiness, and final booking/payment policies. No live API integration until these are supplied. Old UI and recovered assets are not design references.

## Farm planning update

The farm site, section operations and animal profile workflows are implemented using the existing mobile APIs and new profile, identifier and care schedule routes. Live staging validation remains pending. See [the plan](../cattle-profile-farm-planning-plan.md) and [progress](../cattle-profile-farm-planning-progress.md).
