# COMMAND: Implement the home redesign and the full shop in app-user

You are the senior Flutter and Node/TypeScript engineer for PraniDoctor. Implement the approved design in the existing user app so that every screen looks like the design and really works against our backend. This covers all 28 screens: 6 home screens and 22 shop screens, from browsing to cart, checkout, order tracking, reorder, wishlist, coupons, reviews and returns. Work through every phase in order without stopping to ask me questions.

Root: `E:\PraniDoctor`
App: `app-user` (Flutter). Backend: `pranidoctor-backend` (Express + Prisma). Admin web: `pranidoctor-web` (one small page only, Phase 2).
Design package: `app-user\home-shop\`
- `HANDOFF.md`: screen, behaviour, data and rules. Read it fully first.
- `design\png\*.png`: the visual target, 390 px wide, light theme. `design\png\states\` has extra states.
- `design\html\*.html`: exact sizes, colours, spacing and copy. Open `design\html\index.html` in a browser to click through. The markup is inside `<template id="screen">`, the sample data in the last script.
- `design\app-assets\departments\*.png`: drawings to copy into `app-user\assets\images\shop\departments\`.

Write all reports, logs and terminal summaries in plain English. App text is Bengali first, with English through the app's existing language pattern.

---

## 1. How to run without stopping

1. Before coding, create `reports\agent-work\home-shop-2026-12-23\PROGRESS.md`. List every phase and every screen ID with a status: TODO / IN PROGRESS / DONE / BLOCKED. Update it after every screen and every phase.
2. On any start or restart, read PROGRESS.md first and continue from the first item that is not DONE. Never redo finished work.
3. Do not ask me to choose between options. Use the defaults in this file and in HANDOFF.md. If something is not covered, take the safest option that fits existing code, write it under "Decisions" in PROGRESS.md and continue.
4. If a step fails: read the real error, write the root cause, fix it, retry. After two different failed fixes, mark that item BLOCKED with the exact error and what is needed, then continue with the next item that does not depend on it. Return to blocked items at the end of each phase.
5. Do not end the run after a phase summary. Go straight to the next phase. Finish only when Phase 8 is complete or every remaining item is BLOCKED.
6. "Do not stop" never overrides section 2. If a tool permission prompt or a safety rule stops an action, do not work around it: record it and continue with other work.

## 2. Hard rules

- Read and follow `CLAUDE.md`, `.project-policy\shared-policy.md` and `.skills\pranidoctor\enterprise-mobile-design\SKILL.md`.
- The repositories contain a lot of uncommitted work. Preserve all of it. No commit, push, stash, reset, checkout, clean or file deletion. Before the first edit, save `git status --short` and `git diff --binary` for `app-user`, `pranidoctor-backend` and `pranidoctor-web` into the report folder.
- **Another job.** The AI technician job (`reports\agent-work\ai-technician-2026-12-23\PROGRESS.md`) also edits the backend and may be unfinished. Do not touch `app-partner`. Read each shared backend file again right before editing it, and make small additive edits. Before a migration run `prisma migrate status`; if a migration that is not yours is pending or failed, do not apply it: do the work that needs no migration first, check again, and mark the migration BLOCKED if it stays that way.
- This command authorises only: additive backend routes, fields and tables, additive Prisma migrations, the department mapping data, and one orders page in `pranidoctor-web`. Do not remove or rename existing fields, routes, enum values or columns. Do not change imported catalogue data.
- Database: local development database only. Before any migration or script that writes, check that `DATABASE_URL` points to `127.0.0.1` / `localhost` (last known: `pranidoctor_dec2` on port 55465). If it does not, do not write; mark it BLOCKED. Take a `pg_dump` backup first. Never use `prisma migrate reset`, `db push`, or a `migrate dev` run that offers a reset. Write the migration SQL, review it, apply it with `prisma migrate deploy`, then run `prisma generate`.
- Never point `TEST_DATABASE_URL` at the development database. Never touch production, credentials or `.env` values, and never print secrets, tokens or codes.
- Payments: sandbox or the existing development provider only. Never make a real payment.
- No new packages. If something seems impossible without one, use the platform channel or widget that the app already has, or record it as BLOCKED.
- No fake functionality. No sample name, price, rating or number from the design may appear in app code. No button that does nothing: hide it if its function does not exist.
- No invented clinical content: no dose, use, withdrawal period or medicine substitute that a doctor or a stored verified value did not supply.
- Never show a provider's or customer's phone number. The delivery phone at checkout goes only to the order staff.

## 3. Phase 0: Inspect and baseline

1. Read HANDOFF.md and open every PNG.
2. Read the app: `lib\main.dart` (theme, `HomeShell`, drawer), `lib\features\home\*`, `lib\features\auth\auth_api.dart` (route allowlists), `lib\features\wallet\user_wallet.dart`, `lib\features\farm\farm_feed.dart` (`FarmShoppingListPage`), `lib\features\ration\` (the pattern for a separate feature library), `lib\dev\farm_preview_main.dart`, `android\...\PaymentCheckout.kt` (in-app payment page behind the channel `pranidoctor/payment`), `packages\telemed_mobile\lib\public_media_cache.dart`, `prescription_care.dart`, and the tests.
3. Read the backend: `src\modules\catalog-product\*`, `catalog-medicine\*`, `catalog-brand\*`, `discovery\*`, `service-flow\wallet.service.ts` (`creditWallet`, `debitWallet`), `telemed\payments\*` (`gateway.ts`, `eps-gateway.ts`, `wallet-topup.ts`), `telemed\service-care\prescription-data.ts`, `auth\compat\pd-product-order.adapter.ts`, `contact-guard\*`, `src\legacy\web\routes\mobile\support\*`, `notifications`, and the admin page `pranidoctor-web\src\app\admin\(dashboard)\pd-products\orders`.
4. Write real request and response shapes to `reports\agent-work\home-shop-2026-12-23\CONTRACTS.md` with file and line references. The live code wins over HANDOFF.md; note every difference.
5. Count, read-only, in the development database: active products and medicines, how many variants have our own price, how many have a photo, how many comparison rows have a date, categories and their product counts. Put the numbers in CONTRACTS.md.
6. Run and record the baselines: `flutter analyze` and `flutter test` in `app-user`; `npm run typecheck` and `npx vitest run` in the backend. Existing failures are not your regressions. Do not add new ones.

## 4. Phase 1: Backend, catalogue for customers

Create `src\modules\shop\` following the structure of the neighbouring modules, mounted under `/api/mobile/shop`. Browsing works for guests; everything personal needs the signed-in customer.

1. **Departments.** Additive tables for department, sub-department and category mapping, with a seed file in `prisma\seed-data` and an idempotent seed script. Map the existing categories by name. Medicines get their department from product type and category. Unmapped categories are listed, never guessed.
2. **Read routes:** home (departments, shelves), departments, products (search, department, sub-department, animal, brand, price range, has own stock, cheaper than elsewhere, no prescription needed, sort, page), filter values for the current result, product detail, medicine detail, comparison for one variant.
3. Search in Bengali and English, by name, brand, generic and company. Never return more than 30 rows per page. Check the query plans on the real row counts (about 9,500 products and 15,000 medicines) and add indexes where needed.
4. Apply every rule in HANDOFF.md section 3 on the server: own price only, honest comparison, own stock, medicine privacy, prescription needed.
5. **Own stock.** Additive field or table owned by the shop: IN_STOCK, LIMITED, OUT_OF_STOCK, UNKNOWN (default). Do not reuse the imported `stockStatus`.
6. **Settings** in the existing `Setting` pattern, editable without a code change: delivery fee, free delivery minimum, comparison freshness days (default 30), show other sites' names (default true), return window days, payment methods enabled. While the delivery fee is unset, the app shows "ডেলিভারি খরচ নিশ্চিত করার সময় জানানো হবে" and offers only cash on delivery. While the return window is unset, no number of days is shown.
7. **Development prices.** The catalogue may have no own prices yet, and then the shop is empty. Write `scripts\shop\dev-sample-prices.ts` with `--apply` and `--undo`. It refuses any database that is not local, gives at most 80 varied items (all departments, with photos, with several variants, some medicines) an own price and own stock, touches only rows where the price is empty, and stores the old values in a manifest file for an exact undo. Dry run by default. Leave the samples applied at the end so I can test on my phone, and say so clearly in the report with the undo command.

## 5. Phase 2: Backend, buying and after

1. **Cart quote.** The cart lives on the phone, per account, and a guest cart merges after sign-in. `POST quote` takes variant IDs, quantities, coupon and address, and returns current names, prices, stock, discount, delivery and total, plus a clear list of changes. The app never calculates a payable amount by itself.
2. **Orders.** Additive tables for order, order items (snapshot of name, variant, unit price, photo URL), status history, address snapshot and payment. Statuses: PLACED, CONFIRMED, PACKING, ON_THE_WAY, DELIVERED, CANCELLED, plus payment status. Placing an order recalculates everything in one transaction, uses an idempotency key, and answers with a "changed" code when price or stock differs from what the customer saw.
3. **Prescription check.** A medicine that needs a prescription is accepted only with an issued, current prescription of this customer that contains that `catalogMedicineId`. Record the prescription ID on the item. Cap the quantity by a server setting.
4. **Payment.** Cash on delivery: no payment row until delivery. Wallet: `debitWallet` with an idempotency key, in full only. Online: reuse the gateway and verification code behind the wallet top-up, with a separate additive payment table; never trust the app's word that a payment succeeded; handle late, repeated and cancelled callbacks. A paid order that is cancelled is credited to the wallet once.
5. **Cancel.** The customer may cancel until PACKING starts.
6. **Addresses, wishlist, stock alert, coupons, reviews, questions, returns, wrong-price reports:** additive tables and routes with ownership checks and rate limits. Coupons: minimum amount, dates, total and per-customer limits, checked again when the order is placed. Reviews: delivered items only, one per order item, text through the contact guard. Questions are public only after an answer. Returns: item, reason, photo through the existing upload route with an additive purpose.
7. **Notifications** through the existing inbox and push path for order status, return decision, back in stock and price drop. Deduplicate. A failed notification never fails the order.
8. **Staff side.** Orders cannot move without staff. Add admin routes and one page in `pranidoctor-web`, "App shop orders", next to the existing PD orders page and in the same Larkon style, bilingual: list with status filter, detail, next status, cancel with reason, own stock and settings, coupons, returns, unanswered questions, hide a review. Reuse the existing admin permission check and audit pattern. Nothing more on the web.

Gate: typecheck passes, new tests pass, no new failures against the baseline. Tests must cover price tampering, double submit, coupon limits, another customer's order or address, a prescription that belongs to someone else, wallet with too little money, and the refund after cancelling.

## 6. Phase 3: Foundation in the app

1. Create `lib\features\shop\` as a normal library with `data`, `models`, `state`, `pages` and `widgets`, using the same pattern as `lib\features\ration\`. The home files are `part` files of `main.dart`: keep that pattern there, and split new home sections into their own files.
2. Add the shop routes to the allowlist in `auth_api.dart` with a tight pattern. Map server codes to clear Bengali and English messages. Blocking errors appear in a centred dialog, field errors at the field.
3. Use `ColorScheme` roles. Add the few missing semantic roles once, centrally, for light and dark: price tag, shelf, info, reproduction, savings.
4. Shared widgets first: shelf with price tags, product tile, list row, product photo with fallback, price block, comparison bars, quantity stepper, variant chips, prescription badge, provider card, section header, bottom action bar, skeleton, empty, error with retry, offline.
5. Formatters: Bengali digits, "৳" kept on one line with its number, Asia/Dhaka dates, 12-hour time with সকাল/দুপুর/বিকাল/সন্ধ্যা/রাত.
6. Every screen that is not a bottom tab has a back button. Bottom tabs switch with one tap and keep their state.
7. Add `lib\dev\home_shop_preview_main.dart` with fixtures in the real server shape and a scene for every screen and state, like `farm_preview_main.dart`. It must be unreachable from `main.dart`.

## 7. Phases 4 to 7: Build the screens

For each screen: implement, connect the real API, handle all states, write widget tests, compare with the PNG, fix differences, update PROGRESS.md.

- **Phase 4, find and choose:** S01, S02, S03, S04, S05, S06, S07, S08, S09, S10. Replace `_ShopTab` with S01.
- **Phase 5, buy:** S11, S12, S13, S14, S15.
- **Phase 6, after buying:** S16, S17, S18, S19, S20, S21, and the S22 states on every screen.
- **Phase 7, home:** H01, H02, H03, H04, H05, H06. Restyle and extend the existing `EnterpriseHome`, `EnterpriseServices` and `NearbyProviderScreen`. Do not lose any function they have today.

Critical behaviour:

- **Variants.** Build variant choices from the real data (size, strength, other). Changing a variant updates price, photos, stock and comparison together. A single variant shows no chooser.
- **Photos.** Several photos with thumbnails, swipe and full-screen zoom. Cache them with the existing public media cache.
- **Price change.** If the quote differs from what was shown, show the old and new price and ask before continuing.
- **Checkout.** The main button is disabled while sending. After an uncertain network result, ask the server for the order with the same idempotency key before trying again. Clear the cart only after the server confirms.
- **Online payment** opens inside the app through the existing `pranidoctor/payment` channel, never in Chrome. If the customer closes it, the order shows "টাকা দেওয়া বাকি" with a way to pay again or change to cash.
- **Reorder** (S17) uses today's prices and names every item that is no longer available.
- **Prescription card and S11** use the customer's latest issued prescription. With several, let the customer choose.
- **Links into the shop:** the farm shopping list button "শপ থেকে কিনুন", the prescription view, home, drawer and notifications all open the right screen. A farm shopping item with no matching product opens the search with its name.
- **Guests** can browse and fill the cart. Sign-in is asked at checkout, wishlist, review and orders, and returns to the same place afterwards.
- **Home speed.** Show cached or skeleton content at once and load sections independently. One failed section must not blank the page.

Quality for every screen:

- Match the PNG in section order, spacing, type sizes, radius, colours and copy. Small differences are fine only for real data length, accessibility or a server rule; record them.
- Loading, data, empty, error with retry, offline and saving states. No blank screen and no raw exception text.
- No overflow at 320, 360 and 393 dp or at 1.3 text scale. Touch targets at least 48 dp. The keyboard never covers the field or the main button.
- Semantic labels on icon buttons. Meaning is never given by colour alone.
- Never weaken, skip or delete a test to make it pass.

## 8. Emulator testing: required

For this job I want real emulator testing. This overrides earlier instructions not to use an emulator.

1. Start it: `flutter emulators`, then `flutter emulators --launch Pixel_9`. Wait until `adb devices` shows a device and `adb shell getprop sys.boot_completed` returns 1. If the name differs, use the available user emulator. Never act on a connected physical phone; always pass `-s <emulator id>` to adb.
2. Start the local backend and check its health route. If port 3000 is already in use by our backend, reuse it. Stop only processes that you started.
3. Run the real app, not the preview: `flutter run -d <emulator id> --dart-define=API_BASE_URL=http://10.0.2.2:3000`.
4. Do this at the end of each of Phases 4, 5, 6 and 7, not only at the end of the job.
5. For each screen take screenshots with `adb exec-out screencap -p`, scrolling through long pages. Save them as `app-user\home-shop\screenshots\<ID>-<n>.png`. Open each one next to the design PNG, write the differences in `reports\agent-work\home-shop-2026-12-23\VISUAL-REVIEW.md`, fix them and take the picture again. In PowerShell, redirecting binary output with `>` damages the file: use `cmd /c` or `adb shell screencap` with `adb pull`.
6. Watch `adb logcat` and the Flutter console during the walk. Any exception, overflow message, failed request or crash is a defect: find the cause, fix it, add a test, repeat the step.
7. Use the preview entry point for states that are hard to reach with real data. In reports, keep "seen with real data" and "seen with fixtures" apart.
8. Use only a development test account for orders, addresses and reviews. Do not change my existing farm, animal or booking data. If no test account can sign in, create one through the development seed; if that is not possible, mark the live test BLOCKED and continue with fixtures.
9. If the emulator does not start after two different fixes, record the exact error, continue with widget and golden tests, and try the emulator again before Phase 8. Never report a screen as emulator-tested if it was not.

## 9. Phase 8: Full verification and delivery

1. Walk these journeys on the emulator with real data and record pass or fail with screenshots:
   - Department → list → filter → product → other variant → comparison → cart → coupon → address → cash order → staff changes the status on the admin page → tracking updates → delivered → review → return → wallet credit.
   - Prescription → buy its medicines → order. Then try to order a prescription medicine without one: the server must refuse.
   - Online payment in the sandbox: success, cancel, retry. Wallet: enough and not enough money.
   - Reorder, wishlist, back-in-stock alert, cancel before packing.
   - Guest fills the cart, signs in, cart is kept.
   - Home as farmer, pet owner and new user; nearby filter; global search; every service row opens something real.
   - Aeroplane mode on home, list, cart and checkout; app closed and opened again in the middle of checkout.
2. Check light and dark, Bengali and English, on the emulator for H01, H04, S01, S05, S07, S10, S12, S13, S15 and S17. Check 320, 360 and 393 dp at 1.3 text scale with golden tests for all screens, and look at the images.
3. Confirm that farm, booking, telemedicine, wallet and ration tests still pass and that their entry points still work.
4. Run and record the exact commands and results: `flutter analyze`, `flutter test`, `npm run typecheck`, `npm run lint` on changed backend files, `npx vitest run`, the web type check, `node scripts/check-telemed-sync.mjs`.
5. Build the user debug APK with `powershell -File scripts\build-apks.ps1 -App user -ApiBaseUrl http://<this PC's LAN IP>:3000`. The script writes to an existing file name: first copy the current `builds\user-debug-round3b.apk` to a dated name, and afterwards copy the new build to `builds\user-debug-home-shop.apk`.
6. Write `app-user\home-shop\FINAL-REPORT.md` in English: status of all 28 screen IDs, what was seen with real data and what only with fixtures, new routes and tables, migrations, files changed, exact test numbers, screenshot paths, defects found and fixed, decisions taken, blocked items with exact reasons, unmapped categories, how many products have no own price, the settings I must fill in, the undo command for the sample prices, and a short checklist for testing on my phone.

Do not claim something works unless you ran it and saw it pass. State clearly what was not verified.

Start now with Phase 0 and continue through Phase 8.
