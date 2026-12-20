# Development roadmap

1. Contract freeze: resolve route collisions, response envelopes, role/session claims, feature flags, commerce and membership gaps.
2. Flutter foundation: environment, theme, localization, router, API/error/session primitives.
3. Auth and shell: boot, OTP, consent, profile, navigation, notifications.
4. Core farmer value: animals, farms, health, providers, bookings, service requests.
5. Feed and operations: feed plans, inventory, consumption, reminders, offline sync.
6. AI: consent, chat, voice, triage, escalation, safety copy.
7. Support and polish: uploads, tickets, analytics, accessibility, performance.
8. Commerce only after backend contract: shop, product, cart, checkout, orders.
9. Release gates: API integration, security, localization, offline, crash monitoring, store QA.

The original Phase 1 ended at planning. Farm planning and cattle profiles have since been implemented. Deployment and live acceptance remain pending.

## Farm feeding integration — 2026-12-17

The user app now connects the feed library, current ration analysis, individual and section ration selection, stock ledger and daily feeding screens. Focused widget tests and responsive screenshot evidence are recorded in `reports/farm-flutter-visual`. Live staging API and database acceptance remain pending.
