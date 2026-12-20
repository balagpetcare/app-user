# Feature inventory

| Feature | Backend evidence | Existing reference | Phase 1 status |
|---|---|---|---|
| Auth/OTP | `/api/mobile/auth/*`, `/api/auth/*` | Yes | Plan |
| Home/dashboard | `/api/mobile/me`, `/api/mobile/profile/dashboard-context` | Yes | Plan |
| Animals/livestock/farms | `/api/mobile/site`, `/animals`, `/farm-ops/farms/:id` | Yes | Implemented in app; staging verification pending |
| Health/vaccine/deworming/treatment | `/api/mobile/health`, `/vaccines`, `/vaccination`, `/deworming`, `/treatments` | Yes | Plan |
| Doctors/providers | `/api/mobile/providers/doctors`, `/technicians` | Yes | Plan |
| Booking/service requests | `/api/mobile/bookings`, `/service-requests` | Yes | Plan |
| AI/voice | `/api/ai/*`, `/api/voice/*`, `/api/mobile/ai-services/*` | Yes | Plan; consent-gated |
| Feed/nutrition | `/api/mobile/feed-*`, `/feed/*`, `/feed-consumption` | Yes, route overlap | Plan; verify deployment |
| Shop/products/cart/orders | Feed product/order routes exist; general commerce unconfirmed | Partial screens only | Gap |
| Notifications | `/api/mobile/notifications/*` | Yes | Plan |
| Profile/settings/support | `/api/mobile/me`, `/settings`, `/support`, uploads | Yes | Plan |
| Membership card | No confirmed endpoint/model | No confirmed implementation | Gap |
| Offline | `/api/sync`, `/api/offline`, mobile settings sync | Yes | Plan |

Reference also contains community, ecosystem, milk, finance, inventory, analytics, tutorials, free-zone, care, and uploads.
