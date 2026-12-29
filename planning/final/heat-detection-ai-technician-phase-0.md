# Heat detection + AI technician Phase 0 status

Date: 2026-12-21

## Evidence

- `AiServiceRecord` currently has no `animalId` or `customerId`. It has `customerUserId` and no animal link. Schema: `pranidoctor-web/src/generated/prisma/schema.prisma:905-934`.
- Technician completion uses real persisted semen batch validation, not a stub. `completeTechnicianAiServiceRequest` validates `semenBatchId` with `checkBatchForService` and writes provider/batch IDs in `pranidoctor-backend/src/legacy/web/lib/mobile-ai-technician/technician-ai-requests-service.ts` around lines 380-425. Provider and batch services are in `semen-batch-service.ts`.
- Booking area visibility uses shared `coversCustomer` in `pranidoctor-backend/src/modules/service-flow/provider.service.ts:111-136`. `AI_TECHNICIAN` specifically reads `aiTechnicianProfileArea`, same area-chain model as other provider kinds.
- Livestock home-visit optional prepayment: `pranidoctor-backend/src/modules/service-flow/policy.rules.ts:51-53` sets `HOME_VISIT.livestock` to `OPTIONAL`; `prepayRuleFor` and `prepayPlan` are at lines 242-272; booking reuses them in `booking.service.ts:328-330` and `346`.
- App Services currently reaches AI technicians indirectly through nearby provider discovery. `app-user/lib/features/home/doctor_directory.dart:320-333` includes `AI_TECHNICIAN`; `enterprise_dashboard.dart:630-770` exposes nearby providers. No distinct direct `ai_technician` hub tile was found in the app Services surface. This is the plan's documented small UI gap, not a backend contract conflict.

## Phase 0 result

No locked-plan conflict found. Current `AiServiceRecord` needs additive animal/customer context work in a later phase. Continue to Phase 1.
