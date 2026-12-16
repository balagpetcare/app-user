# Screen inventory

## Required visual set
Splash; onboarding; login/registration; OTP; home; animal management; doctor discovery; appointment booking; service requests; AI chat/voice; feed & nutrition; shop; product details; cart/checkout; orders; notifications; profile; membership card.

## Supporting screens
Farm list/create/edit; livestock detail; health timeline; vaccine/deworming plans; treatment; milk; feed catalog/inventory/consumption; finance; analytics; AI consent/disclaimer; support tickets; settings; legal; area picker; upload; offline queue; empty/error/maintenance states.

## Screen contract
Every screen specifies: purpose, entry/exit, data source, loading, empty, error, offline behavior, permissions, primary action, analytics event, localization keys, accessibility labels.

## Unsupported screen handling
Shop, checkout, orders, membership card must render design preview with `backend readiness: unconfirmed`; no invented response payloads or endpoint names.
