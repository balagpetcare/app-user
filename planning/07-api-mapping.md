# API mapping

Base origin: `API_BASE_URL` dart-define. Android debug builds use the build host's routed private IPv4 on port 3000 for physical devices and `10.0.2.2:3000` for the emulator. An explicit origin overrides discovery. Rebuild after changing networks. Production requires a deployment HTTPS origin.

For a physical device on the same LAN, confirm `http://PC_LAN_IP:3000/api/health` opens in the phone browser. The backend must listen on the LAN interface and the firewall must allow inbound port 3000 on the active network profile. To override the debug address:

```powershell
flutter run -d DEVICE_ID --dart-define=API_BASE_URL=http://192.168.10.111:3000
```

USB tethering and common virtual adapters are excluded from automatic host selection. If multiple LANs are connected, specify the router address explicitly. After installation, the app can use Wi-Fi independently of USB debugging.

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

## Farm feeding routes used by the user app

All paths below are relative to `/api/mobile` and require a customer session.

| Method | Path |
|---|---|
| GET, PUT | `/feed/farm-list` |
| GET | `/feed/ingredients`, `/feed/store`, `/feed/today?farmId=…`, `/feed/section-formula?farmId=…&group=…` |
| POST | `/feed/analyze`, `/feed/plan`, `/feed/section-formula`, `/feed/today`, `/feed/store/ledger` |
| GET, POST | `/animals/:id/weight` |

## Farm planning and animal profiles

All paths are relative to /api/mobile. The site and farm-ops APIs share section and animal records.

| Method | Path |
|---|---|
| GET, PUT | /site |
| POST | /site/sections |
| GET | /farm-ops/my-farms |
| GET | /farm-ops/farms/:id/dashboard, /alerts, /animals, /tasks, /daily, /requests, /ledger, /day-close, /sheds, /rations, /payroll, /members, /profile |
| GET | /animals/:id/profile, /farm-ops/farms/:id/animals/:animalId/profile |
| POST | /animals/:id/identifiers |
| DELETE | /animals/:id/identifiers/:identifierId |
| GET | /animal-identifiers/search?value=... |
| GET | /farm-ops/farms/:id/care-schedule?cursor=... |
| POST | /farm-ops/farms/:id/animals/:animalId/stage, /reproduction |

Read the [profile plan](cattle-profile-farm-planning-plan.md) and [progress](cattle-profile-farm-planning-progress.md) for authorization, migration and staging limits.

### Care setup

| Method | Path |
|---|---|
| GET | /vaccination/groups?unit=ANIMAL |
| GET, PUT | /vaccination/animals/:id/setup, /deworming/animals/:id/setup |

The app filters published vaccine groups by the animal's species. Prior-care history can be NONE_GIVEN, SOME_GIVEN or UNKNOWN. Unknown answers do not create clinical events.

### Existing care and milk writes

| Method | Path |
|---|---|
| GET | /vaccination/animals/:id/history-options, /deworming/animals/:id/history |
| POST | /vaccination/animals/:id/events, /deworming/animals/:id/events |
| DELETE | /vaccination/records/:id, /deworming/records/:id |
| POST | /health/history, /treatments, /milk |

These owner-scoped writes use existing catalog and date requirements. A DELETE on a supported unverified care event hides the record. Verified events cannot be hidden by the farmer. Legacy health, milk and treatment correction behavior requires separate review.
