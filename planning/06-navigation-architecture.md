# Navigation architecture

## Root state
`/boot` resolves loading, guest, authenticated, consent, profile setup, maintenance, and force-update states.

## Guest
`/onboarding`, `/login`, `/register`, `/otp`, `/forgot-password`, legal/consent.

## Auth shell
The existing shell uses Home, Services, Inbox and Settings. The farm workflow uses AppController, AuthApi and Navigator routes. Section and animal IDs are passed to the relevant screens. A member opens only sections returned by the authorized API.

- Home: dashboard, animals/farms, AI, feed, analytics, marketplace concept.
- Services: provider discovery, booking, service categories, request history.
- Inbox: service timelines, support, notifications/deep links.
- Settings: profile, language, notifications, privacy, consent, sync, theme, about.

Deep routes: `/animals/:id`, `/providers/doctors/:id`, `/bookings/:id`, `/service-requests/:id`, `/ai`, `/feed`, `/shop`, `/orders`.

Navigation rules: auth guard from session state; AI routes require consent; no role assumptions; notification links validate ownership server-side.
