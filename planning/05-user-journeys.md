# User journeys

1. First use: splash → onboarding → phone → OTP → consent/profile/area → home.
2. Farm planning: home → farm site → section → register animal → animal profile. Open care schedules, tasks, daily records, requests, finance and feed workspaces according to role. Changes refresh the related views.
3. Animal care: animal list or care schedule → profile → weight, check-in, confirmed reproduction or history where authorized.
4. Get care: home → doctors/technicians → provider detail → slot/quote → booking → timeline → review.
5. AI help: home → AI consent/disclaimer → chat or symptom check → result → escalate/service request where backend permits.
6. Feed: home → feed catalog/plan → inventory → consumption → recommendation; offline queue mutations.
7. Service recovery: failed request → inline error → retry; network loss → cached read + queued eligible mutation.
8. Notifications: push/deep link → detail → mark read; unread count in shell.
9. Commerce concept: shop → product → cart → checkout → orders. Backend support unresolved; do not expose as live capability until confirmed.

All journeys preserve back navigation, session expiry recovery, and Bengali/English labels.
