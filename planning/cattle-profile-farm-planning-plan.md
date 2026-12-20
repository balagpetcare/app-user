# Cattle profiles and farm planning: implementation plan

## Goal and journey

An owner creates one farm site, adds sections, registers animals in a section, then opens each animal by its stable ID. A planning home presents section-level tasks and risks, with access to daily records, approvals, finance and day close. A member sees only assigned sections and actions allowed by the server. A profile links back to its section and feeding workspace. Refresh after writes so both views read the same source.

## Information architecture and states

- Farm home shows site setup, accessible sections, today's tasks, alerts and ration coverage. Section actions open the existing operations APIs and feeding workspace.
- Animal profile leads with photo, name, system ID and optional physical identifiers. Follow with section, shed, stage, measured weight and growth, care and reproductive facts, milk and treatment records, ration and cost when authorized, and chronological history.
- Use existing Material 3 theme, dashboard panels, actions, scroll frames and Bengali/English copy helpers. Use wrapping layouts and constrained scrollable content at narrow and large widths.
- Show initial, loading, empty, error with retry, successful save, validation, unavailable permission and disconnected states. Unknown optional facts remain unknown. Require only fields enforced by the verified API. Keep clinical decisions in the existing coordinator.

## Dependency order

1. **Data and backend** — Keep `FarmSite`, section and animal relationships. Add typed physical identifiers with scoped uniqueness and soft hiding if needed, using a new SQL migration. Expose a farm-scoped read projection with role-based cost redaction, and retain existing mutation permissions. Use the existing care, weight, reproductive, ledger and feeding services. Add rule and authorization tests.
2. **App services** — Extend the authenticated `AuthApi` with bounded route families and opaque encoded IDs. Reuse session expiry handling. Keep reads retryable and writes explicit; do not queue writes without an idempotency contract.
3. **Screens** — Connect site setup and sections, accessible farm planning, animal registration and profile, identity editing and physical ID management. Connect supported stage, weight, reproductive, task, log, approval, ledger and day-close actions. Reuse the feeding workspace and existing components.
4. **Verification** — Run backend typecheck and Vitest, Flutter analysis and focused tests. Capture and review screenshots at 320, 360, 393 and 720 dp, light and dark, Bengali at 1.3x and English at 1.0x. Record limitations and live staging requirements.

## Rules

The owner manages rations and approvals. Managers handle finance and requests, workers handle daily logs and requests, and vets view only. Enforce permissions server-side. Preserve historical records by hiding mistakes. Do not invent doses, intervals, ration values, pregnancy facts or unavailable backend features. Use no farm web UI. Do not commit or run migrations or Prisma generation automatically.

## Care record entry and correction

Use the existing care setup APIs to record prior-care declarations, including unknown, and select a published vaccine group for the animal species when needed. Use the existing owner-scoped vaccine and deworm catalogs for recorded events. Require a confirmed date and catalog selection. Offer health observations, treatments and milk entries through their existing APIs. Do not infer doses, medicine, quantities or reproductive status. Hide unverified vaccine and deworm records through the existing correction endpoints. Verified records remain protected. Validate legacy correction support before extending it to other record types.

## Remaining decisions

An incomplete-record draft model would allow unknown answers where the existing write APIs require facts. Define its ownership, retention, promotion and audit behavior before implementing it. Review legacy photo access and correction semantics in staging. Verify actual role boundaries and API responses with a migrated database.
