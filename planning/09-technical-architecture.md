# Technical architecture

Feature-first Flutter. Presentation → application/state → domain → data/repository → Dio API client. Riverpod is compatible with current user reference (`^2.6.1`); select one pinned version compatible with chosen Flutter SDK, do not mix partner's Riverpod 3 API blindly. GoRouter and Dio remain preferred after compatibility check.

Core: environment config, centralized Dio, auth/refresh interceptor, API envelope decoder, typed failures, secure token storage, session controller, connectivity, cache, outbox, localization, notifications, logging.

Data policy: cache safe reads; queue only idempotent/explicitly retryable mutations; server is authority; conflict policy per aggregate. No secrets in logs. Redact Authorization, OTP, PII.

State: `AsyncValue` for screen resources; invalidate providers after mutations; avoid global mutable singletons.

Backend concerns: mobile JWT context/session validation; refresh rotation; consent gates; route collision; feature flags. Use `freezed`/JSON serializable only where model churn justifies codegen.
