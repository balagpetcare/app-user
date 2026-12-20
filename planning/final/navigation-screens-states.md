# User App navigation, screens and states

## Navigation

Bottom navigation capped at five destinations: Home, My Animals, Care, Bookings, Profile. Detail and create/edit screens live on pushed routes. Notifications and support reachable from Home/Profile. AI and Feed appear only after readiness validation. No Shop, Membership or Voice entry point.

## Screen inventory

| Screen | Purpose | Status gate |
|---|---|---|
| Auth / OTP / registration | Establish mobile session | PARTIAL; use backend auth routes only |
| Home | Verified account/service summary | PARTIAL; empty when no response data |
| Farm list/detail | Browse/manage farms | PARTIAL |
| Animal list/detail/form | Browse/manage animals | PARTIAL |
| Care history/detail | Vaccination/deworming/treatment records | PARTIAL |
| Provider list/detail | Find eligible providers | PARTIAL |
| Service quote/slots | Review price/mode/availability | PARTIAL |
| Booking create/detail | Submit and track service request | PARTIAL; no offline completion |
| Notifications | Read and mark read | PARTIAL; route precedence pending |
| Profile/settings/support | Account and help | PARTIAL |
| AI consent/assistant | Consent-gated assistance | PARTIAL; non-diagnostic safety |
| Feed | Feed information only | PARTIAL; contract pending |

## States

Loading: skeleton for longer reads, progress for short actions. Empty: explain no records and show valid create/browse action. Error: safe message, retry, preserve form inputs. Offline: clearly state unavailable; serve only approved safe cached reads with timestamp. Permission denied: explain reason and provide alternate path; no repeated prompt loop. Unauthorized: clear local session and sign-in. Forbidden/not found/conflict: do not infer success; refresh server state.

## Farm planning update

The farmer app opens the farm site, section operations, animal profile and care schedules through Navigator. Roles control visible actions and the backend enforces access. Loading, empty, retry and signed-out states are supported. See [progress](../cattle-profile-farm-planning-progress.md) for visual evidence and remaining gaps.
