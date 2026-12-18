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
