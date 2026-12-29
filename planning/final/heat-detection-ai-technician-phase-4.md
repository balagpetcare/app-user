# Heat detection + AI technician Phase 4

## Scope

- Carry optional `animalId` from owner animal profile through nearby-provider discovery and booking.
- Preserve existing area discovery, booking, payment, and explicit farmer-tap flows.
- Attach `metadata.context = HEAT` only when booking began with an animal context.

## Verification

- `cd app-user && dart format lib/features/home/doctor_directory.dart lib/features/home/doctor_discovery.dart lib/features/animals/animal_profile.dart`
- `cd app-user && flutter analyze` — No issues found.
- `cd app-user && flutter test test/nearby_map_test.dart` — 4 tests passed.
- `cd pranidoctor-backend && npx tsc --noEmit` — passed.
- `cd pranidoctor-backend && npx vitest run src/modules/farm-ops/reproduction.rules.test.ts src/modules/farm-ops/heat-cycle.rules.test.ts` — 2 files, 5 tests passed.

## Contract decision

Existing booking adapter rejected unknown `metadata`; added optional validated record and merged it into timeline metadata. No schema migration needed. No continuous location or automatic contact added.
