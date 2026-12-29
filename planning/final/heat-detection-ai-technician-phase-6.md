# Heat detection + AI technician — Phase 6

Status: planned reminder persistence and worker dispatch added.

- Added `HeatReminder` with `PREGNANCY_CHECK` and `NEXT_HEAT` kinds.
- Reminder creation only occurs for linked AI service records with an explicit `pregnancyCheckDate`.
- Dispatch uses existing in-app notification persistence and worker sweep pattern.
- No next-heat reminder is created while heat-cycle settings remain `PENDING_REVIEW`; no cycle value was invented.
- Reminder body marks pregnancy check as optional.
- Additive migration exists and is not applied to production/live data.
