# API mapping

Base origin: `API_BASE_URL` dart-define. Do not hardcode URL. Backend default origin `http://localhost:3000`; recovered Flutter dev fallback `192.168.10.111:3000`. Production value must be supplied by deployment.

| Capability | Actual paths |
|---|---|
| Auth | `/api/mobile/auth/otp/request`, `/otp/verify`, `/login`, `/register`, `/refresh`, `/logout`, `/password/forgot`, `/password/reset` |
| Profile/settings | `/api/mobile/me`, `/me/profile`, `/profile/dashboard-context`, `/settings`, `/settings/privacy`, `/settings/terms`, `/settings/sync`, `/settings/ai-consent` |
| Animals/farms | `/api/mobile/animals`, `/animals/:id`, `/animals/:id/deactivate`, `/farms`, `/batches`, `/livestock` |
| Care | `/api/mobile/health`, `/vaccines`, `/vaccination/*`, `/deworming/*`, `/treatments`, `/milk` |
| Providers/booking | `/api/mobile/providers/doctors`, `/providers/technicians`, `/bookings`, `/bookings/slots`, `/bookings/quote`, `/service-requests` |
| AI/voice | `/api/ai/chat/v2`, `/api/ai/symptom-check`, `/api/ai/knowledge/search`, `/api/ai/smart-recommendations`, `/api/voice/stt`, `/api/voice/chat`, `/api/voice/session` |
| Feed | `/api/mobile/feed-catalog`, `/feed/*`, `/feed-consumption`, `/feed-inventory`, `/feed/recommendations` where route exists; verify route method from source before coding |
| Notifications/support | `/api/mobile/notifications`, `/notifications/unread-count`, `/notifications/read-all`, `/support/tickets`, `/support/help` |
| Sync/uploads | `/api/sync`, `/api/offline/queue`, `/api/mobile/upload*`, `/api/mobile/uploads*` |
| Commerce | `/api/mobile/feed/store`, `/feed/shopping`, `/feed/pd-products`, product order routes; general shop/cart/order API unconfirmed |

Canonical and legacy routes overlap. Compat-web mounts before canonical, so collision behavior requires integration test. Response envelopes vary; normalize only after sampling DTOs/contracts.
