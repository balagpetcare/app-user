# Wallet, notifications and consultation recovery

## Decisions
- User wallet is non-withdrawable. Platform services and products are the intended spending scope.
- A paid instant consultation expires when the server response deadline passes without acceptance. The full amount returns to the user wallet.
- Partner earnings and user funds remain separate. Partner cash out is deferred.
- Exceptional refunds require an authorized admin action and an audit trail.

## Delivery
1. User wallet balance, recharge, paginated transaction history and details.
2. Resume the active waiting screen from the center Services navigation button using the server's response deadline.
3. Persist refund, recharge and acceptance notifications, enqueue FCM delivery and retain inbox access.
4. Partner read-only earnings and payout history.
5. Connect product checkout to atomic wallet debit and cancellation refund after verifying the product order lifecycle. Existing feed product orders currently request a callback.
6. Complete earnings creation, commission allocation, dispute release and reconciliation before exposing payable totals as operational balances.
7. Add a dedicated audited admin refund workflow with original payment/order reference, eligibility checks and duplicate protection. Existing admin wallet credit is an adjustment.
8. Partner cash out and disbursement remain deferred.

## Verification
Widget evidence covers 320, 360, 393 and 720dp, light/dark, English and Bengali at 1.3x. Test real FCM delivery, gateway callbacks, expiry/acceptance races, refund retries and access isolation in staging before launch.

## Progress
- Implemented wallet history API, wallet screen, recharge verification and transaction details.
- Implemented center-tab recovery for waiting instant consultations using the server deadline and clock.
- Added durable acceptance, refund and recharge inbox notifications and FCM queueing. Foreground inbox refresh and unread badge are wired in the user app.
- Added read-only partner earnings and payout views backed by recorded telemedicine earnings.
- Existing product orders currently request a callback. Wallet checkout, cancellation refunds and stock/payment coordination remain open.
- Telemedicine earning creation and commission settlement remain open. Existing earning tables alone do not generate payable amounts.
- Existing admin wallet credit records an adjustment. A dedicated audited exception-refund workflow remains open.
- FCM credentials, gateway callbacks, production queue delivery and real database concurrency still require staging verification.

## Verification evidence
- Flutter widget screenshots are in `app-user/test/evidence/{wallet,waiting,notice}` and `app-partner/test/evidence/earnings`.
- Screenshot matrices cover 320, 360, 393 and 720dp, both themes, English and Bengali at 1.3x.
- Full Flutter suites passed at 663 user tests and 506 partner tests before the final user notification badge refinements. Focused user tests passed afterward.
- Backend focused Vitest run passed 55 tests across wallet history, instant consultations, top-ups and journals.
- Partner analysis passed. User analysis reports four existing informational lint findings in `test/farm_planning_test.dart`.
