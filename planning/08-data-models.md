# Data models

## Client aggregates
Session; UserProfile; Area; Farm; Animal/Livestock; HealthEvent; VaccinePlan/Record; DewormingPlan/Record; Treatment; Provider; Booking; ServiceRequest; Notification; AIConversation/Message; FeedCatalogItem; FeedPlan; FeedInventory; FinanceRecord; SupportTicket; Upload; SyncItem.

## Rules
DTOs mirror verified response JSON. Domain models stay transport-free. IDs remain opaque strings. Dates parse timezone-aware. Money uses integer minor units or explicit BDT decimal policy, never floating display logic. Nullability follows backend, not UI assumptions.

## Existing evidence
Prisma models include `User`, `CustomerProfile`, `ServiceRequest`, `TreatmentCase`, `Prescription`, `Notification`, `VaccineRecord`, `FeedCatalog`, `FeedInventory`, AI sessions, offline sync, and many livestock models. Confirm exact fields from schema before codegen.

## Unconfirmed
Product, cart, order, and membership entities need backend contract confirmation.
