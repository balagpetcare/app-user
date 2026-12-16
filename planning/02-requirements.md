# Requirements

## Must support from existing system
- OTP authentication, registration, refresh/logout.
- Profile, area selection, consent/legal state.
- Animal/livestock/farm records, health history, vaccines, deworming, treatments, milk, feed, inventory, finance, analytics.
- Doctor/technician discovery, bookings, service requests, timeline, cancellation, review.
- AI chat/triage/symptom check/knowledge/recommendations/alerts/farm health/voice where enabled.
- Notifications, support tickets, uploads, tutorials, offline sync.

## UX requirements
- Bengali and English localization; no text embedded in imagery.
- Large tap targets, readable type, clear offline and permission states.
- One primary CTA per screen; field errors beside fields; retry paths.
- Avoid claiming unsupported data. Label unavailable modules `Coming later` only when product approves.

## Non-functional
- Secure token storage and refresh rotation.
- Environment-based URL through dart-define; no credentials in app.
- Feature-first presentation/domain/data separation.
- Automated unit, repository, widget, integration, and accessibility checks.

## Explicit gaps
Commerce, membership card, and full AI voice availability need product/backend confirmation. Existing API route existence does not prove deployment readiness; verify health and feature flags at implementation time.
