# Heat detection + AI technician — Phase 5

Status: backend service-record linkage complete; farmer prompt UI remains pending.

- Added nullable `animalId` to `AiServiceRequest` and `AiServiceRecord`.
- Validated submitted AI request animal belongs to authenticated customer and is active.
- Carried `animalId` through request/record serializers and technician completion.
- Added additive Prisma migration. Not applied to production or live DB.
- No clinical values or symptom checklist content added.
- Pregnancy confirmation remains optional data already supported by technician record; no automatic farmer confirmation was added.

Verification:
- `npx prisma format` passed.
- `npx prisma generate` passed.
- `npx tsc --noEmit` passed with current worktree.
- Relevant Vitest: 3 files, 11 tests passed.
