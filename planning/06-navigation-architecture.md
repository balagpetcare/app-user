# Navigation architecture

## Root state
`/boot` resolves loading, guest, authenticated, consent, profile setup, maintenance, and force-update states.

## Guest
`/onboarding`, `/login`, `/register`, `/otp`, `/forgot-password`, legal/consent.

## Auth shell
Four primary destinations retained from reference: Home, Services, Inbox, Settings. Use GoRouter `StatefulShellRoute` only after route contracts are stable.

- Home: dashboard, animals/farms, AI, feed, analytics, marketplace concept.
- Services: provider discovery, booking, service categories, request history.
- Inbox: service timelines, support, notifications/deep links.
- Settings: profile, language, notifications, privacy, consent, sync, theme, about.

Deep routes: `/animals/:id`, `/providers/doctors/:id`, `/bookings/:id`, `/service-requests/:id`, `/ai`, `/feed`, `/shop`, `/orders`.

Navigation rules: auth guard from session state; AI routes require consent; no role assumptions; notification links validate ownership server-side.
