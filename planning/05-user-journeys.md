# User journeys

1. First use: splash → onboarding → phone → OTP → consent/profile/area → home.
2. Animal care: home → animals → add/detail → health record/vaccine/deworming → reminder.
3. Get care: home → doctors/technicians → provider detail → slot/quote → booking → timeline → review.
4. AI help: home → AI consent/disclaimer → chat or symptom check → result → escalate/service request where backend permits.
5. Feed: home → feed catalog/plan → inventory → consumption → recommendation; offline queue mutations.
6. Service recovery: failed request → inline error → retry; network loss → cached read + queued eligible mutation.
7. Notifications: push/deep link → detail → mark read; unread count in shell.
8. Commerce concept: shop → product → cart → checkout → orders. Backend support unresolved; do not expose as live capability until confirmed.

All journeys preserve back navigation, session expiry recovery, and Bengali/English labels.
