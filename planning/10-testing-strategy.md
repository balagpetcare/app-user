# Testing strategy

- Unit: DTO parsing, date/money mapping, validators, auth state transitions, retry classification, outbox idempotency.
- Repository: Dio mock adapter tests for verified routes, envelopes, 401 refresh once, 403, timeout, malformed payload.
- Widget: loading/empty/error/offline, Bengali text expansion, keyboard, semantics, 48dp targets.
- Integration: OTP test environment, booking lifecycle, animal mutation, AI consent, notification deep link, sync recovery.
- Golden: core design-system states and required visual screens at small phone/tablet widths.
- Accessibility: contrast, text scale, screen reader labels, focus order, no color-only status.
- Security: no token logs, secure storage, logout/revocation, certificate/deployment policy review.

One runnable check required for non-trivial client logic: repository unit test or assert-based self-check. No production tests in Phase 1.
