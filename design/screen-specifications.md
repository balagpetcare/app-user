# User screen specifications

| Screen | Visual hierarchy | Primary action | Data/notes |
|---|---|---|---|
| Splash | Logo, quiet green field, progress | None | Boot/config only |
| Onboarding | Farmer/livestock illustration, 3 short benefits, progress | Continue | Copy localization-ready |
| Login/register | Phone field, country code, consent note | Send OTP | `/api/mobile/auth/otp/request` |
| OTP | 6-digit field, resend timer, change number | Verify | `/api/mobile/auth/otp/verify` |
| Home | Greeting, urgent care card, animal summary, quick actions, recent activity | Add animal / Ask AI | Only backend-backed cards |
| Animals | Filter chips, animal cards, health status | Add animal | `/api/mobile/animals` |
| Doctor discovery | Search, area, provider cards, availability/status | View provider | `/api/mobile/providers/doctors` |
| Appointment | Stepper: service → provider → slot → review | Confirm booking | `/api/mobile/bookings`, slots/quote |
| Service requests | Segmented active/history, timeline cards | Open request | `/api/mobile/service-requests` |
| AI chat/voice | Conversation, safety disclosure, mic/send controls | Send question | Consent and safety escalation |
| Feed/nutrition | Animal selector, daily target, inventory warning, plan card | Add consumption | Verify route deployment |
| Shop | Search/category/product cards | View product | Preview only until commerce contract |
| Product details | Image, price, availability, description, delivery | Add to cart | Unsupported readiness marked |
| Cart/checkout | Items, totals, address/payment, confirmation | Place order | Do not claim live endpoint |
| Orders | Status timeline, order cards | Open order | Backend gap |
| Notifications | Unread filter, grouped cards | Mark read | `/api/mobile/notifications` |
| Profile | Identity, profile completeness, settings sections | Edit profile | `/api/mobile/me` |
| Membership card | Brand card, ID/status, QR concept | View/share | No confirmed backend model; gap |

Every screen: loading skeleton, empty action, error retry, offline variant, Bengali/English copy, semantic labels, 48dp targets.
