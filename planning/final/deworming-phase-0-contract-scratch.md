# Deworming owner-app Phase 0 contract scratch

Status: covered by the backend handler contract test and generated fixtures. See the verified API DTO matrix for scope and verification results.

## Envelope

Success: `{ "ok": true, "data": ... }`.
Error: `{ "ok": false, "error": { "code": string, "message": string, "details"?: unknown } }`.

## Endpoint contracts

| Endpoint | Success data shape | Nullable fields | Known service/validation errors |
|---|---|---|---|
| `GET /deworming/{kind}/{id}/setup` | `subjectKind: "ANIMAL"|"FLOCK"`, `subjectId: string`, `historyDeclaration: "NONE_GIVEN"|"SOME_GIVEN"|"UNKNOWN"|null` | `historyDeclaration` | `VALIDATION_ERROR`, subject errors from `loadSubject` |
| `PUT /deworming/{kind}/{id}/setup` | Same setup view. Request contains `historyDeclaration` with a non-null enum value. | `historyDeclaration` in response | `VALIDATION_ERROR`, subject errors |
| `GET /deworming/{kind}/{id}/plan` | `available: boolean`, `vetApproved: boolean`, `reviewPending: boolean`, `needsHistoryAnswer: boolean`, `needsGroupSelection: boolean`, `needsLactationAnswer: boolean`, `authorizedAt: string|null` (JSON Date), `vetNoteBn: string|null`, `weight: {kg: number, measuredOnKey: YYYY-MM-DD}|null`, `items: OwnerDewormItemView[]` | `authorizedAt`, `vetNoteBn`, `weight`, item fields defined by `toOwnerDewormItemView` | `VALIDATION_ERROR`, subject errors, planning errors |
| `GET /deworming/{kind}/{id}/products` | `weightKg: number|null`, `brands: OwnerBrandView[]`, `reason: enum|null`; brand keys: `id`, `brandNameEn`, `brandNameBn`, `companyNameBn`, `dosageForm`, `strengthText`, `routeBn`, `labelDoseText`, `reproNoteBn`, `dose`, `meatDays`, `milkHours`, `eggDays`, `priceBdt`, `priceAsOfKey`, `packLabel`, `imageUrl` | all listed brand nullable fields except IDs/names; `dose` is object or null; `weightKg`, `reason` | `VALIDATION_ERROR`, `ITEM_NOT_FOUND`, subject errors |
| `GET /deworming/{kind}/{id}/withdrawal` | `intent: "SLAUGHTER"|"MILK"|"EGG"`, `onKey: YYYY-MM-DD`, `result: WithdrawalResult`, `treatmentsConsidered: number` | fields inside `WithdrawalResult` depend on `checkWithdrawal` | `VALIDATION_ERROR`, owner-plan errors |
| `GET /deworming/{kind}/{id}/events` | `events: DewormEventView[]`; event keys: `id`, `targetCode`, `targetNameBn`, `administeredOnKey`, `weightKg`, `doseText`, `productId`, `batchNo`, `coveredCount`, `source`, `verification`, `notes`, `datePrecision`, `ownerTypedName`, `reportedTimesLastYear` | event `weightKg`, `doseText`, `productId`, `batchNo`, `coveredCount`, `notes`, `ownerTypedName`, `reportedTimesLastYear` | `VALIDATION_ERROR`, auth errors; list service has no failure result |
| `POST /deworming/{kind}/{id}/events` | `DewormEventView` (same event keys; `targetId` removed by `recordEventAndSync`) | same event nullable fields | `VALIDATION_ERROR`, `DATE_INVALID`, `DATE_IN_FUTURE`, `DATE_BEFORE_BIRTH`, `WEIGHT_INVALID`, `COVERED_COUNT_FLOCK_ONLY`, `COVERED_COUNT_INVALID`, `TARGET_NOT_FOUND`, product errors, `DUPLICATE_EVENT`, subject errors |
| `GET /deworming/{kind}/{id}/history` | `targets: {code:string,nameBn:string,nameEn:string}[]`, `events: DewormEventView[]`, `declaration: enum|null` | `declaration`, event nullable fields | `VALIDATION_ERROR`, `NO_TARGET_CATALOG` applies POST, subject errors |
| `POST /deworming/{kind}/{id}/history` | `DewormEventView`. Request accepts optional nullable `targetCode`, `when`, `dateKey`, `typedName`, `timesLastYear`. | Event nullable fields | `VALIDATION_ERROR`, `NO_TARGET_CATALOG`, subject errors |
| `GET /care/animals/{id}` DEWORM task | Care envelope data: `animalId`, `todayKey`, `setup[]`, `buckets[]`, `counts`, `checkin`, `heldForUnwell`, `heldForNoReport`, `newAnimalNotice`; DEWORM task keys: `id`, `kind:"DEWORM"`, `titleBn`, `detailBn`, `noteBn:string[]`, `dueKey`, `windowEndKey`, `state`, `approved`, `action`, optional `productHintBn`, optional `doseCard` | `detailBn`, `windowEndKey`, `productHintBn`; `doseCard` nullable by omission and contains `nameEn`, `companyBn`, `amountBn`, `weightKg`, `routeBn` | `ANIMAL_NOT_FOUND`, auth errors; service engine failures become `UNAVAILABLE` setup card |
| `POST /care/animals/{id}/tasks/complete` | `{taskId:string, completed:true}` | input `productId`, `typedName`, `weightKg` are nullable/optional; `proofUploadId` optional at schema but required by service | `VALIDATION_ERROR`, `TASK_NOT_COMPLETABLE`, `TASK_NOT_FOUND`, `PROOF_REQUIRED`, `PROOF_INVALID`, `PRODUCT_REQUIRED`, product errors, weight gate errors, `ANIMAL_UNWELL`, duplicate/event errors |

## Contract notes

- Record details come from the events list. The separate record-read endpoint is outside scope.
- `OwnerDewormItemView` is produced by `toOwnerDewormItemView` in `deworm.plan.rules.ts`. The plan fixture includes a populated item and its exact keys are asserted.
- `WithdrawalResult` is `{status: CLEAR | NOT_PERMITTED | UNKNOWN}` or `{status: BLOCKED, earliestAllowedKey: YYYY-MM-DD}`. The fixture covers UNKNOWN.
- The plan document says owner dose failures expose `messageBn`; source `OwnerBrandView.dose` confirms this, while `reason` is also present in source and must not be displayed as ordering/sponsorship rationale.
- The plan document calls products “UNVERIFIED”; owner product service only returns products accepted by `suggestProducts`, whose source says verified products. No owner product fixture may imply a real product or verification state.

## Owner price display

`priceBdt: number | null` and `priceAsOfKey: string | null` come from the same selected pack and MRP row. The date is the row effective date in YYYY-MM-DD format. Both are null when no MRP is available. Always display available MRP and its server date together. Keep other price information visible. Never show sponsorship, rank, or ordering reasons.
