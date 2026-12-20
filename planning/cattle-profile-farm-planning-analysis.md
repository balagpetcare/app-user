# Cattle profiles and farm planning: code audit

## Evidence and scope

The live sources are `lib/features/registry/enterprise_registry.dart`, `lib/features/farms/feed_management.dart`, the home navigation, `src/legacy/web/lib/{animal-registry,mobile-farms}`, `src/modules/farm-ops`, `care-plan`, `care-coordinator`, `animal-weight`, `vaccination`, `deworming`, and `feed-formulation`, plus the Prisma schema. The requested master, section formula, payroll, milk/calf and other named planning documents were not found under the live workspace. The available farm phase reports, app API mapping, and older web animal-profile plan were reviewed. The web plan describes an older `AnimalProfile` contract and is not an implementation authority.

## Current behavior and mismatches

| Area | Source evidence and gap |
|---|---|
| Farm identity | `FarmSite` is unique per customer; `Farm` is a section identified by type and subtype. The registry calls `/farms` and presents sections as independent farms. `/site` and `/site/sections` implement the intended setup. |
| Animals | `/animals` supports registration, ownership-scoped detail, PATCH, photos, measurements, archive and movement history. The current detail only renders basic fields. A registration from the global list can be unassigned or automatically assigned only when exactly one section matches. The form requires catalog-defined photos. |
| Identifiers | `Animal.id` is the opaque system key and `tagNumber` is a nullable account-unique value. The current form accepts one tag. `qrCodePayload` has no verified mobile workflow. Multiple typed physical identifiers require a separate store; system IDs remain stable. |
| Planning | Farm operations run per section through `/farm-ops/farms/:id`, with roles, sheds, stages, tasks, approvals, daily logs, ledger, payroll, alerts and day close. These are largely unreachable from the current farm tab. Member farms are listed by `/farm-ops/my-farms`; owner registry endpoints cannot substitute for member access. |
| Care | The care coordinator combines vaccination, deworming, feed and weight with safety gates through `/care/animals/:id`. Herd attention only exposes health and ration signals. The care plan is per animal and ownership scoped. No cheap farm-wide published-care schedule endpoint was found. Do not infer clinical dates. |
| Weight and ration | `/animals/:id/weight` owns confirmed weights and growth. Registry measurements and weight records are distinct sources. Section formula and feeding use existing feed routes; saved plans can become stale after input changes. The feed workspace already supports library, stock and feeding. |
| Reproduction and milk | Farm-ops reproduction records confirmed independent pregnancy and lactation facts. Stage history is separate. Milk records and farm daily milk logs are distinct sources and must not be summed without reconciliation. |
| Permissions | Farm-ops resolves owner or active membership per section. Owner sets stages and decides requests; managers manage sheds and finance; workers log and request; vets view. Registry, weight and care routes are owner scoped. A member must never be impersonated as the owner for writes. |
| Architecture | This checkout uses `AppController`, `Navigator`, `AuthApi` and Material 3. Riverpod, go_router and Hive are absent from app-user dependencies. The existing navigation and session handling are retained. Offline writes have no verified replay contract. |
| History | Stage events and several operational records support hiding mistakes. Existing care history omits some farm events. Some older endpoints permit updates; a complete cross-module correction audit remains open. |

## Risks

Live database migration state, authenticated API behavior and production data are unverified. Farm membership is section-scoped, so a member may only see sections explicitly shared. Legacy stock, milk and care data may differ across sources. The existing registry requires photos and the site requires a name and union; unknown optional facts remain unset.

## Bugs and fixes tracked separately

- Section creation is presented as repeated farm creation. Replace the farm entry with site setup and section navigation.
- Animal creation from the farm detail does not refresh that detail. Refresh after successful mutations and link to the selected section.
- The dashboard has no route to the farm-ops workspace or a complete animal profile. Add role-aware entry points and refresh after changes.
- The reproduction GET currently requires stage-write permission. Read access should follow farm visibility while writes retain the stage permission.

## Audit detail

The first table describes the starting state. The implementation progress report records the changes made to it.

| Area | Source contract and consequence |
|---|---|
| Site and sections | Site setup uses a single customer site and location IDs. Section creation uses the livestock catalog. Treating each section as a separate farm hides the site address and breaks the single-farm journey. |
| Farm membership | The owner's registry and the section membership endpoints have different access checks. A member cannot safely use the owner's animal write endpoints. The app uses the section permission matrix for operational actions. |
| Animal identity | The system ID is stable. The legacy tag accepts one account-unique value. Multiple typed identifiers need separate records and normalized uniqueness. A QR payload field alone does not provide a scanner. |
| Profile | Existing detail fields do not aggregate weight, care, reproduction, milk, ledger and ration data. The read projection now combines those sources and redacts costs for roles without cost access. |
| Care coordinator | Vaccination and deworming rules produce plans per subject with setup and safety gates. Herd attention does not supply a complete published-care schedule. The new bounded rollup reads published tasks from the coordinator. |
| Weight | Confirmed weights and growth come from the weight service. Registration measurements are not interchangeable with confirmed weight history. |
| Stage and reproduction | Stage changes and reproductive facts have separate histories. The old reproduction read guard excluded viewers. Confirmed calving can link a registered calf in the same section. |
| Milk | Individual milk records and farm daily milk logs are separate sources. Their totals can overlap. The profile labels the sources separately. |
| Feed | Section formulas and feeding records use the existing feed workspace. Saved plans can become stale as inputs change. Do not derive a ration from UI defaults. |
| Operations | Section APIs already provide sheds, tasks, requests, daily logs, ledger, payroll, alerts and day close. The old entry did not expose the complete workspace. Existing permissions and approval transitions remain authoritative. |
| Corrections | Some records can be hidden, while older APIs allow in-place updates. The new identifier and check-in paths preserve history. Legacy health, milk and treatment DELETE services physically delete rows and PATCH services update them in place. A complete correction mechanism across these endpoints remains open. |
| Architecture | The requested Riverpod, go_router and Hive stack is absent from the current app. Existing AppController, Navigator and AuthApi are used. Offline write replay needs an idempotency and conflict contract. |
| Localization | Existing catalog and coordinator labels may only contain Bengali. New controls use the app copy helper and support both language modes. Review real catalog labels before release. |
| Unknown answers | Optional fields can remain unknown. Required catalog, identity, photo, measured quantity and date fields are enforced by existing APIs. A draft workflow for incomplete records is still needed to satisfy the rule for every input. No clinical or financial fact is fabricated. |

## Evidence limits

The requested named master plans were not present at their expected paths in this checkout. The available farm phase reports, app planning documents and older web profile plan were compared with the live source. Historic reports were left intact. Source inspection and automated tests do not establish deployed API behavior.
