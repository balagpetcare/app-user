# Cattle profiles and farm planning: implementation progress

## Outcome

Implemented the farmer app journey from one farm site to sections, animal registration and an individual animal profile. Section operations link to the same records used by the profile. Farm members see their shared sections and server-authorized actions. The existing care coordinator, weight service, feeding workspace, farm operations and ledger remain the sources of truth.

The app uses the existing Material 3, AppController, Navigator and AuthApi architecture. This checkout has no Riverpod, go_router or Hive dependencies. The named FarmCard, FarmStat, FarmEmpty, FarmError, FarmSkeleton and DiscoveryColors widgets are absent from app-user. The implementation reuses the existing dashboard panels, actions, scroll and copy helpers, with local number formatting. Backend services use the existing FlowResult helpers. No replacement state or offline write system was introduced. No farm web UI was added. No commits, migrations or Prisma generation were run.

## Farmer workflows

- Create or edit the farm site, select or change its union, and add catalog-backed sections. Section membership remains explicit.
- Open a section for animals, sheds, tasks, daily logs, requests, rations, care schedules and alerts. Owners and managers can access finance, payroll and day close according to the existing permission matrix.
- Register an animal in the selected section. Open its profile from the animal list or care schedule. Copy the system ID, add or hide typed physical identifiers, and find an animal by an exact identifier.
- View identity, photo, section, shed, stage, measured weight and growth, care tasks, reproduction, milk, health, treatments, ration, authorized costs and history. Owners and managers can open the section ledger from the profile. Edit supported identity fields and add photos, weights, check-ins, stage events and confirmed reproductive events. Managers and workers request stage changes. A confirmed calving can link an already registered calf in the same section.
- Configure vaccine and deworm history using the existing setup APIs. Owners can explicitly answer unknown and choose a published vaccine group matching the animal species.
- Review published vaccine and deworm tasks for one section or across accessible sections. Pages are bounded and incomplete plans are identified. No clinical dates, doses or ration amounts are inferred by the new code.
- Refresh after a successful write or returning from a related screen. Error and retry, loading, empty and signed-out states use the app's existing components.

## API changes

All paths below are relative to /api/mobile.

| Method and path | Purpose |
|---|---|
| GET /animals/:id/profile | Owner-scoped profile for an owned animal |
| GET /farm-ops/farms/:id/animals/:animalId/profile | Section-scoped profile for an authorized member or owner, with cost redaction |
| POST /animals/:id/identifiers | Add EAR_TAG, RFID, FARM_CODE or OTHER with a value |
| DELETE /animals/:id/identifiers/:identifierId | Hide an incorrect identifier |
| GET /animal-identifiers/search?value=... | Exact normalized lookup within the caller's account |
| GET /farm-ops/farms/:id/care-schedule?cursor=... | Paginated published vaccine and deworm task summaries |

- GET /vaccination/groups?unit=ANIMAL and GET, PUT /vaccination/animals/:id/setup and /deworming/animals/:id/setup provide owner-scoped care setup.
- POST /vaccination/animals/:id/events and /deworming/animals/:id/events record confirmed care with server catalog codes. GET /vaccination/animals/:id/history-options and /deworming/animals/:id/history supply the catalogs. DELETE /vaccination/records/:id and /deworming/records/:id hide eligible unverified entries.
- POST /health/history, /treatments and /milk reuse existing owner-scoped record APIs. These forms require the facts specified by those APIs.

Existing site, section, animal, photo, weight, care check-in, stage, reproduction, farm operations, feed, ledger and payroll routes are reused. Reproduction POST now accepts an optional calfId for a confirmed calving, validates ownership and section, and rejects a duplicate link. Reproduction GET follows farm visibility. Check-in writes retain each revision in the audit log while keeping the latest daily projection.

The profile hides ration cost and ledger totals for roles without VIEW_COSTS. Physical identifier writes are owner scoped. The database enforces uniqueness of an active normalized value per owner and identifier kind. Hidden identifiers remain in the database.

## Bugs found and fixed

- The farm entry treated sections as separate farms. The new entry presents one site and its sections.
- Animal details and farm operations were disconnected. Lists now open the profile and section actions, and return paths reload data.
- The reproduction read endpoint required write permission. It now accepts authorized viewers while writes retain their existing restrictions.
- A check-in revision previously replaced the only daily projection. New submissions also append audit records and preserve a pre-existing projection on its first audited revision.
- Invalid or future birth dates could reach the animal PATCH route. The schema now rejects them.
- A changed screen identity could reuse a previous page's response. Section, operation and profile pages now reload when their identity changes.

## Migration

Apply pranidoctor-backend/prisma/migrations/20261224120000_animal_identifiers/migration.sql before using typed identifiers or profiles. It creates AnimalIdentifier, indexes and an active-only unique index. The Prisma schema includes the new relation. Existing tagNumber values remain available as legacy tags and are not automatically copied into typed identifiers.

Prisma migrate deploy applies every pending migration in the target database. Review migration status and the pending SQL, including unrelated migrations, before deploying. Use the intended environment and the existing production guard. Prisma generate is also required after applying the schema.

## Files created or changed

Paths below are relative to E:/PraniDoctor. Existing files may contain unrelated changes that were preserved.

### Flutter

- app-user/lib/main.dart
- app-user/lib/features/auth/auth_api.dart
- app-user/lib/features/registry/enterprise_registry.dart
- app-user/lib/features/farms/feed_management.dart
- app-user/lib/features/farms/farm_planning.dart
- app-user/lib/features/farms/farm_operations.dart
- app-user/lib/features/farms/farm_all_care_schedule.dart
- app-user/lib/features/animals/animal_profile.dart
- app-user/test/enterprise_account_registry_test.dart
- app-user/test/farm_planning_test.dart
- app-user/test/farm_operations_visual_test.dart

### Backend

- pranidoctor-backend/prisma/schema.prisma
- pranidoctor-backend/prisma/migrations/20261224120000_animal_identifiers/migration.sql
- pranidoctor-backend/src/legacy/web/lib/animal-registry/schemas.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/animal-identifiers/search/route.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/animals/[id]/identifiers/route.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/animals/[id]/identifiers/[identifierId]/route.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/animals/[id]/profile/route.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/farm-ops/farms/[id]/animals/[animalId]/profile/route.ts
- pranidoctor-backend/src/legacy/web/routes/mobile/farm-ops/farms/[id]/care-schedule/route.ts
- pranidoctor-backend/src/modules/auth/compat/animal-identifiers.adapter.ts
- pranidoctor-backend/src/modules/auth/compat/animal-profile.adapter.ts
- pranidoctor-backend/src/modules/auth/compat/farm-care-schedule.adapter.ts
- pranidoctor-backend/src/modules/auth/compat/reproduction.adapter.ts
- pranidoctor-backend/src/modules/farm-ops/animal-identifiers.rules.ts
- pranidoctor-backend/src/modules/farm-ops/animal-identifiers.rules.test.ts
- pranidoctor-backend/src/modules/farm-ops/animal-identifiers.service.ts
- pranidoctor-backend/src/modules/farm-ops/animal-profile.service.ts
- pranidoctor-backend/src/modules/farm-ops/animal-profile.service.test.ts
- pranidoctor-backend/src/modules/farm-ops/care-schedule.service.ts
- pranidoctor-backend/src/modules/farm-ops/care-schedule.service.test.ts
- pranidoctor-backend/src/modules/farm-ops/reproduction.service.ts
- pranidoctor-backend/src/modules/farm-ops/reproduction.service.test.ts
- pranidoctor-backend/src/modules/care-plan/checkin.service.ts
- pranidoctor-backend/src/modules/care-plan/checkin.service.test.ts

### Reports and evidence

- Planning documents updated in app-user/planning/01-project-overview.md, 02-requirements.md, 03-feature-inventory.md, 04-screen-inventory.md, 05-user-journeys.md, 06-navigation-architecture.md, 07-api-mapping.md, 08-data-models.md, 09-technical-architecture.md, 10-testing-strategy.md and 11-development-roadmap.md.
- Final planning documents updated in app-user/planning/final/functional-specification.md, navigation-screens-states.md and verified-api-dto-matrix.md.
- app-user/planning/cattle-profile-farm-planning-analysis.md
- app-user/planning/cattle-profile-farm-planning-plan.md
- app-user/planning/cattle-profile-farm-planning-progress.md
- reports/farm-planning-visual/ contains 304 Flutter widget golden screenshots, including care setup and entry forms.
- archive/.backup-2026-12-20/farm-planning/ contains original copies of heavily modified files.

## Verification

- Flutter analysis of lib passed. The full Flutter suite passed with 528 tests after the final changes. Planning golden checks passed with 29 tests and operation golden checks passed with 16 tests.
- Prisma schema validation and npm run typecheck passed. Six focused Vitest files passed with 26 tests after the final backend changes.
- Full backend Vitest returned 380 passed files, 4 failed files and 3 skipped files. It reported 2804 passed, 4 failed and 16 skipped tests. The semen-stock suite could not start without TEST_DATABASE_URL. Two breeding tests require missing data/breeding/bull-records.json and adl-bull-records.json at the repository root. Two unrelated route tests timed out at five seconds and passed when rerun individually with a 30-second timeout and one worker. The final focused run covers the changed backend code.
- Golden evidence uses 320, 360, 393 and 720 dp, light and dark themes, Bengali at 1.3x and English at 1.0x. Screens cover the home, section, animal profile, tasks, section and all-section schedules, care setup and entry forms, and the operation pages. Screens are widget renders with fixture data. Representative narrow and wide images were reviewed. The final operation images are checked for populated content.

## Known gaps and risks

- No live database, migration deployment, Prisma generation, authenticated staging API or physical-device verification was performed. Test the migration and role boundaries in staging before release.
- The existing registry requires a catalog species and required photos, and site setup requires a name and union before sections can be added. These required inputs cannot be saved as unknown under the current API. Optional facts can be left unknown. A clinical unknown is never converted to a confirmed fact. Daily milk and feed records still require the data specified by the existing log API.
- Legacy tagNumber is separate from typed identifiers. There is no camera QR or RFID scanner integration. A system ID can be copied and a typed identifier can be searched.
- The existing photo upload route treats ANIMAL_PHOTO assets as public by asset ID. Review that legacy privacy behavior before production use. External legacy photo URLs may show the profile placeholder.
- The care rollup pages by animal ID and sorts tasks within each page. It is not a globally ordered server-side schedule. Large herds need staging performance measurements.
- Existing history sources have record limits and legacy records may have been overwritten before audit logging was added. Milk records and farm daily milk logs are distinct sources and are not summed together. The legacy health, treatment and milk DELETE services physically delete rows, and their PATCH services update rows in place. The new UI does not expose those correction actions. A migration and coordinated changes to all readers are needed to enforce append-only corrections across these legacy APIs.
- A calf can be linked when recording a new confirmed birth. Editing a historical birth link is not supported. Some existing write APIs lack idempotency or offline replay, so writes require connectivity.
- Some existing coordinator and catalog labels are supplied only in Bengali and appear in English mode. Review localization and accessible text with real data.
- Existing approval and payroll services have multi-step writes. Concurrent retries and transaction behavior need live integration testing.

## Commands

Set the intended DATABASE_URL and a dedicated TEST_DATABASE_URL first. Restore the required breeding fixture files if running the entire backend suite. Review pending migrations before deployment. Run the following in PowerShell.

```powershell
Set-Location E:\PraniDoctor\pranidoctor-backend
npx prisma validate
npx prisma migrate status
npm run db:migrate:deploy
npm run db:generate
npm run typecheck
npx vitest run
npx vitest run src/modules/farm-ops/animal-identifiers.rules.test.ts src/modules/farm-ops/animal-profile.service.test.ts src/modules/farm-ops/care-schedule.service.test.ts src/modules/farm-ops/reproduction.service.test.ts src/modules/care-plan/checkin.service.test.ts src/modules/farm-ops/farm-ops.rules.test.ts --maxWorkers 1
Set-Location E:\PraniDoctor\app-user
flutter analyze lib
flutter test
flutter test --dart-define=PD_CAPTURE_FARM=true test/farm_planning_test.dart
flutter test --dart-define=PD_CAPTURE_FARM=true test/farm_operations_visual_test.dart
flutter run
```
