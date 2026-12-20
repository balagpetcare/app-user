# Screen inventory

## Required visual set
Splash; onboarding; login/registration; OTP; home; animal management; doctor discovery; appointment booking; service requests; AI chat/voice; feed & nutrition; shop; product details; cart/checkout; orders; notifications; profile; membership card.

## Supporting screens
Farm site setup and edit; section list and dashboard; animal registration and profile; identifiers; health and event history; vaccine and deworm schedules; sheds and assignments; tasks; daily logs; requests; ration coverage; ledger; payroll; day close; members; section profile. Existing feed screens cover catalog, inventory and feeding. Other supporting screens include analytics, AI consent, support, settings, legal, area picker, upload and error states.

## Screen contract
Every screen specifies: purpose, entry/exit, data source, loading, empty, error, offline behavior, permissions, primary action, analytics event, localization keys, accessibility labels.

## Unsupported screen handling
Shop, checkout, orders, membership card must render design preview with `backend readiness: unconfirmed`; no invented response payloads or endpoint names.
