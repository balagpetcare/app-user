# Technical architecture

## Current farm planning implementation

Farm planning and animal profiles use the existing AppController, Navigator, AuthApi and Material 3 components. The app currently has no Riverpod, go_router, Dio or Hive dependency. Keep session expiry handling in the existing API layer and reload affected screen resources after successful writes.

The farm home combines the owner's site sections with explicitly shared sections. Each operation uses the section role returned by the backend. Profile reads are scoped to the owner or an authorized section member. Costs are removed from the profile for roles without cost access. Typed identifiers use a new database table and soft hiding. The care schedule pages through published coordinator results.

Writes require a live connection. No offline replay contract is assumed. Widget goldens cover narrow and large widths, both themes and both languages. See the [implementation progress](cattle-profile-farm-planning-progress.md) for verification and remaining gaps.


## Architecture and data policy

The app uses feature files, AppController for session state, Navigator for routes and AuthApi for authenticated requests. Farm screens use shared Material 3 dashboard components and localized copy. Screen resources reload after writes or when the user returns from a related workspace.

Keep API validation and authorization on the server. Do not log credentials, OTPs or personal records. Use secure token storage and the existing session expiry handling. Queue a mutation only when its retry and conflict behavior has been verified.

The earlier proposed Riverpod, go_router, Dio and Hive stack is not installed in app-user. Introducing it requires a separate architecture decision.
