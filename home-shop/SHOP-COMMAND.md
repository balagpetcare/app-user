# SHOP COMMAND: finish the shop and home, code first, no emulator

Read this file completely, then do every item from A1 to H4 in order without stopping to ask questions. Where a choice is open, take the recommendation written here. Write reports in plain English.

This file replaces `COMMAND.md` and `FIX-COMMAND.md` as the task list. `FIX-COMMAND.md` was never started; section G below says which of its items still count. If two files disagree, **this file wins**, then `design/round3`, then `HANDOFF.md`, then `design/png`.

## 0. How to work

**The owner tests on the phone himself. You write code.**

- Do NOT start an emulator. Do NOT run `flutter run`, `flutter install`, `flutter drive`, `adb`, or an APK build. Do not ask the owner to run anything in the middle.
- **Speed matters: write the code first, check once.** While coding, run only `flutter analyze` (or the backend typecheck) at the end of each section and the test files you touched. The full test suites run one time, in H1. No golden images while coding; they are made one time, in H3.
- Work picture by picture. For each picture in section 2: open it, read the current code of that screen, change it completely, compare your code with the picture point by point, go on. Do not polish one screen for long: note what is left and continue.
- Do not write long plans, audits or reports in between. Only the short progress file below. When the final goldens are made, load the real Bengali font and the real asset images; a golden with empty boxes proves nothing.
- Keep `reports\agent-work\home-shop-2026-12-23\ROUND3-PROGRESS.md` with every item ID and TODO, CODED, CHECKED or BLOCKED. After a restart, continue from it. Never write "works on the phone": you did not see it there.

Safety, unchanged: all repositories have uncommitted work, so no commit, push, reset, stash, checkout of files, clean or delete of others' work. Local development database on 127.0.0.1 only. Migrations are additive only; back up the shop tables first. No production, credentials or `.env` values, and never print a secret. No real payment. No new Flutter package without a proven need; what is needed here already exists.

## 1. Decisions that changed

| Old rule | New rule |
|---|---|
| A product without our own price is hidden | It is **shown** as "এখন পাওয়া যাচ্ছে না". It can never be ordered |
| Empty departments are hidden | All departments are always shown |
| Wooden shelf and hanging gold tag are the signature | Shelf, string and tag-on-shelf are **removed everywhere**, also on home, basket and orders. Plain white product cards |
| "আমার কেনাকাটা" block at the bottom of the shop | Removed from the page, moved into the shop drawer |
| The app drawer is used in the shop | The shop has its own drawer, opened from the right |
| Address opens as a bottom sheet | Address is a full page |
| Landmark and label fields in the address | Removed from the form |
| Test every screen on the emulator | No emulator; the owner tests |
| Photos with another shop's watermark were undecided | **Keep and show them as they are.** Never hide a product or its photo because of a watermark. The owner replaces photos later, so a photo changed in the catalogue must appear in the app without an app update |

The old pictures in `design/png` still show the shelf. Ignore that part of them.

## 2. Pictures

`user-review\U1..U8` are the owner's screenshots of what is wrong today. `design\round3\R1..R7` show how it must look. Sample names, prices and counts in them are not data.

| Now | Target | File to change |
|---|---|---|
| U1, U2, U3 | R1-shop-home | `pages/shop_home_page.dart`, `widgets/shop_ui.dart` |
| (list, department) | R2-department | `pages/shop_list_page.dart`, `pages/shop_departments_page.dart` |
| U5 | R3-product | `pages/shop_product_page.dart` |
| U6 | R4-photo-viewer | `_openPhoto` in `shop_product_page.dart` |
| U7, U8 | R5-address, R6-address-dhaka-city | `pages/shop_addresses_page.dart` |
| U4 | R7-shop-drawer | `main.dart` (HomeShell), new `widgets/shop_drawer.dart` |

App paths are under `app-user\lib\features\shop\` unless a full path is given. Backend paths are under `pranidoctor-backend\src\modules\shop\`.

---

## A. Backend: the whole catalogue is visible

Today `shop.catalog.ts` asks for `sellPriceBdt: { not: null }` or `priceSellBdt: { not: null }` in the counts, lists, search, detail and related queries, so about 25,000 items are invisible.

- **A1. Show everything active.** Remove the price condition from every read query in `shop.catalog.ts` (counts, `listProductRows`, `listMedicineRows`, `productDetail`, `medicineDetail`, both related queries). Keep the other rules: products `isActive` and not archived; variants active; medicines `isActive` and `reviewStatus = ACTIVE`. Remove the `PRODUCT_NOT_PRICED` 404. A product with no variant row must still list and open.
- **A2. Contract.** `priceBdt` becomes `number | null` in list items, variants, saved items and related items. Add `availability`: `AVAILABLE` (our price and purchasable stock), `OUT_OF_STOCK` (our price, no purchasable stock), `NOT_FOR_SALE` (no price of ours). Never send 0 for a missing price: `toNumber(null)` must not leak into any answer. Never send another site's price or the import reference price as ours.
- **A3. Orders stay strict.** Quote, basket, reorder and order creation in `shop.orders.ts` must refuse an item without our price or without stock, on the server, with a clear Bengali message. Those price checks stay. Add tests: unpriced product, unpriced medicine, price removed while the item is in the basket.
- **A4. Order and paging.** `listProducts` loads `skip + take` rows from both catalogues and merges them in memory. `hasMore` is computed from the loaded rows, so with only one catalogue in the result page 1 already says there is no more. That cannot serve 25,000 rows. Replace it with one SQL query (parameterised `UNION ALL`, stable order with id as the last key, `LIMIT/OFFSET` or a cursor) with the filters, facets and totals inside the database. Default order: `AVAILABLE`, `OUT_OF_STOCK`, `NOT_FOR_SALE`; inside each, items with a photo first, then name. Price sort puts missing prices last in both directions. Add additive indexes if `EXPLAIN` shows they help. Target: under 300 ms for a page on the local database; write the measured numbers.
- **A5. One row per product.** The lists are per variant, so a product with four packs shows four times. Return one row per product, with the cheapest available variant as its default, `variantCount`, and `priceFromBdt` when prices differ ("৳ ১২০ থেকে").
- **A6. Cache bug.** `listDepartments(animal)` reads the cache under the animal key but always writes under `'all'`. After one animal request the shop front shows that animal's counts to everyone. Write under the same key. Add a test.
- **A7. Filters.** "শুধু যেগুলো আছে" filters `AVAILABLE`. Price range ignores rows without a price. Prices in search and facets never crash on null.
- **A8. Shelves for the front page.** "নতুন এসেছে" and the other home shelves prefer `AVAILABLE` items with a photo, and fill up with the rest. The front page also gets a paged "সব পণ্য" list.

## B. Backend: departments, animals, details, bad prices

- **B1. All twelve departments** always come back, with their count, even when it is 0. An empty one opens a proper page: its picture, its sub-departments, and "এই বিভাগের পণ্য শিগগির আসছে".
- **B2. Nothing may be lost.** The last census found 34 unmapped categories and 384 products without a mapping. Map each by its name in `prisma\seed-data\shop-departments.json`. What truly fits nowhere goes to a 13th department `other` "অন্যান্য পণ্য", shown only when it has products. The sum of department counts must equal the number of visible products plus medicines. Add that as a test or script and print the figures.
- **B3. Wrong mappings.** `cat-care-and-health`, `dog-health-and-accessories` and `animal-health-products` go to `medicine`, so brushes, wipes and perfume appear under ওষুধ (U3 shows it). ওষুধ holds only real medicines. Split these three by product name where needed. `cat-grass` is not a disinfectant. Nail cutters, clippers and combs belong to coat and skin care. Review every mapping.
- **B4. Eight animals:** গরু, ছাগল, মুরগি, হাঁস, বিড়াল, কুকুর, খরগোশ, অন্যান্য. Derive a product's animals from category code and name, a medicine's from `animalTypes` and `speciesHint`, as reviewable mapping data. If a source only says "Poultry", it belongs to both মুরগি and হাঁস. All eight tiles always show.
- **B5. Full product details.** Send everything useful the catalogue has:
  - Products: brand, manufacturer, animal, department, pack, strength, variants, description, ingredients, how to use, warnings. Today the description is sent only when `contentVerifiedAt` is set, so nearly every page is empty. For products outside `medicine` and `vitamin-mineral`, send the text as plain cleaned text (no HTML, no links, no other shop's name, phone or price). Put this behind an additive shop setting `showSourceDescriptions`, default on, so staff can switch it off.
  - Medicines and vitamins: generic, company, form, strength, packs, group, animals, prescription rule, withdrawal days when set. **Do not send dose, indication or any `sourceClinical` text**: it is unverified and the model comment says it is never shown to customers.
- **B6. Impossible prices from other sites.** U5 compares our ৳ 40 with ৳ 45,000 for a pet brush and then says ours is the cheapest. ৳ 45,000 is probably ৳ 450.00 that lost its decimal point; check the stored row, its raw source and the import. Then:
  1. Hide a comparison row when it is more than 3 times or less than one third of our price. Never use a hidden row in "cheapest" or "কম" texts.
  2. Write a **read-only** script `scripts\shop\audit-source-prices.ts` that lists suspicious source prices per site with the likely cause. Do not change the stored prices in this round; give me the counts and ten examples.
  3. When our price is null there is no comparison at all.
- **B7. Sample prices.** `dev-sample-prices.ts` makes prices of 10 to 400 taka from a hash. Undo the samples with its own `--undo`. Then change it: a price only where a believable, dated outside price exists, 90 to 110 percent of it, rounded to 5 taka. Local database only, marked as sample, still undoable. About 80 items across departments, at least 15 with several variants. Everything else stays without a price, so that "এখন পাওয়া যাচ্ছে না" can be tested.
- **B8. Internal notes leak.** The order timeline sends `event.note` to the customer (`shop.orders.ts` about line 829, `shop_order_pages.dart` about line 1053). Staff and system notes leave the customer answer. Add a separate optional customer message. Add a test.

## C. App: shop front, search, product card (R1, R2)

- **C1. Search field (U1).** It is `surfaceContainerHighest` with a pale border and almost disappears. Make it white, 1.5 dp primary border, 14 dp radius, 50 dp high, primary search icon, readable hint text (contrast at least 4.5:1). Keep the text large enough and on one line at 320 dp. Same look on S01, S02, S04 and lists. In dark theme use the matching surface.
- **C2. Basket button (U1).** The icon sits in the top left corner because `Badge` gets tight constraints inside a 48 dp `Material`. Centre the icon and put the badge on the button's corner, fully visible. 50 dp, the same height as the search field.
- **C3. Department tiles.** Photo fills the top edge to edge with rounded corners, name below in an area of equal height. All tiles in a row have the same height (U1 shows uneven ones). Three per row, two at 1.3 text on 320 dp if needed. Keep the photos in `assets\images\shop\departments\`; they were replaced on purpose. Animal tiles: four per row with the existing `category_*_photo.webp`, no paw icons.
- **C4. One product card everywhere** (`ShopProductTile`), two per row, as in R1:
  - White card, photo area square, **heart at the top right on the photo**, name in two lines, price, one small line (stock or "অন্য সাইটের চেয়ে ৳ ১০ কম"), and a **button on every card**.
  - Remove `ShopShelf` and the string of `ShopPriceTag` from the whole app, then delete the dead code and update its tests. U2 and U3 show the brown bar and the small tick that must go.
  - Button states: `AVAILABLE` → "ঝুড়িতে নিন"; already in the basket → − number + in the same place; several variants → "ধরন বেছে নিন" opens a small sheet with the variants; prescription medicine → "প্রেসক্রিপশন লাগবে" opens the prescription flow; `OUT_OF_STOCK` → price, "মজুদ নেই" and "এলে জানাবেন"; `NOT_FOR_SALE` → grey "এখন পাওয়া যাচ্ছে না", no price, and "এলে জানাবেন". Photo slightly faded for the last two.
  - The card, the heart and the button are three separate touch areas of at least 44 dp with their own labels for screen readers. The present card has `excludeSemantics: true` around everything; that would hide the new buttons.
- **C5. Wishlist.** The heart works from every card, the product page and the photo viewer. Keep the saved ids once in the shop session, so all cards show the same state at once. Change at once on tap, go back if the server refuses. A guest is asked to sign in and the item is saved after that. The wishlist page uses the same card, shows unavailable items too, and says so. Check that the wishlist routes accept items without a price.
- **C6. "এলে জানাবেন"** uses the existing stock alert route and must accept `NOT_FOR_SALE` items. The alert fires when the item gets a price and stock. After tapping it reads "জানানো হবে".
- **C7. Front page order:** header, search and basket, delivery place, all departments, eight animals, prescription card if there is one, "নতুন এসেছে", "কম দামে", "ওষুধ ও ভিটামিন", then "সব পণ্য" as an endless two-column list. It is a long page. Use lazy slivers, small decoded images (`cacheWidth`), and no nested shrink-wrapped grids. **Remove the "আমার কেনাকাটা" block.** Leave room for the bottom bar.
- **C8. Department page (R2).** Every department gets its own full page: photo banner, sub-department chips, sort and "ছাঁকনি", product count, then the endless grid. For "সব" show one short row per sub-department that has products, each with "সব দেখুন", before the grid. The same page serves the animal pages.
- **C9. List states:** first load skeleton, next page loading, end of list, error with retry that keeps what is loaded, no result with a way to clear the filters. Keep the scroll position when coming back from a product. Ignore late answers of an older filter.
- **C10. Words.** ঝুড়ি (not কার্ট), ছাঁকনি (not ফিল্টার), "ঝুড়িতে নিন", প্রধান ঠিকানা (not ডিফল্ট). Bengali digits when Bengali is chosen, plain English when English is chosen. A non-breaking space between ৳ and the number. "ঝুড়িতে যোগ হয়েছে" disappears when the page changes and never covers a button.

## D. App: shop drawer (R7)

- **D1.** Inside the shop the menu button is at the **right** end of the header and opens `ShopDrawer` from the right (`endDrawer`). In R1 it takes the place of the profile button; the profile is reached from the top of the drawer. The other tabs keep their present header and drawer unchanged.
- **D2.** Entries: দোকানের প্রথম পাতা, সব বিভাগ, পণ্য খুঁজুন; group "আমার কেনাকাটা": ঝুড়ি, আমার অর্ডার, পছন্দের তালিকা, আবার কিনুন, প্রেসক্রিপশনের ওষুধ; group "সুবিধা": কুপন, আমার ঠিকানা, ফেরত ও টাকা, সাহায্য চাই; last "অ্যাপের মূল মেনু", which opens the normal app drawer. Counts beside ঝুড়ি and পছন্দের তালিকা.
- **D3.** The pages pushed from the shop (lists, product, basket, orders) are own routes, so give each the same drawer through one shared shop scaffold. The back button stays on the left. Checkout and payment have no drawer.
- **D4.** Opening an entry closes the drawer first and does not stack the same page twice. A guest sees "সাইন ইন করুন" at the top and is asked to sign in only for personal entries. The Android back button closes an open drawer first.

## E. App: one product (R3, R4)

- **E1. Gallery.** Large main photo in a `PageView`: swipe left or right goes to the next or previous photo. Thumbnails below; tapping one brings that photo into the main place and marks it. The marked thumbnail scrolls into view. Counter "১ / ৪". Choosing a variant with its own photo shows that photo. Fixed height, `BoxFit.contain`, nothing cut off.
- **E2. Full screen viewer (U6).** Opens at the tapped photo. Swipe both ways, arrows at both sides, thumbnails below, zoom with two fingers and double tap (no page swipe while zoomed), counter and close. **Under it the product name, our price and "ঝুড়িতে নিন"**, with the same button states as C4. After closing, the page shows the photo that was last seen. Respect the safe areas.
- **E3. Price comparison in its own box.** White card, 16 dp radius: title, one sentence in a green strip ("অন্য সাইটের চেয়ে ৳ ১০ কম"; if we are dearer, say it honestly in a neutral strip), bars for our price and each site from the same zero, difference in taka and when it was seen, then "দামের পুরো তুলনা দেখুন" (opens S08 as its own page) and "দাম ভুল? জানান". No box when there is no believable row or no price of ours.
- **E4. Delivery box, new design.** Own card: delivery place with "বদলান"; a progress line "আর ৳ ৫৬০ কিনলে ডেলিভারি ফ্রি" computed from the basket plus this product (a finished state when it is already free); then rows with icons for cost, ways to pay, and returns. Every figure comes from the server settings. **Do not invent a delivery day or a return period**: show them only if a setting has them.
- **E5. Long page.** Order: gallery, brand, name, rating, price and stock, variants, comparison, delivery, prescription note, পণ্যের বিস্তারিত (all facts of B5), বর্ণনা (six lines, then "পুরোটা পড়ুন"), উপাদান, ব্যবহারের নিয়ম, সতর্কতা, মতামত, প্রশ্ন, একই রকম পণ্য (two-column cards). A section without data is left out, except মতামত and প্রশ্ন.
- **E6. Bottom bar** stays visible: − number + and "ঝুড়িতে নিন · ৳ ৪৪০" (price times number). For `NOT_FOR_SALE` and `OUT_OF_STOCK` the whole width is "এলে জানাবেন". Quantity limit comes from the server.
- **E7.** Share button through the existing Android channel only if one exists; otherwise leave the button out and note it. No dead button.

## F. Address (R5, R6)

- **F1. Full page.** Replace the bottom sheet with a route, title "নতুন ঠিকানা" or "ঠিকানা বদলান", save button fixed at the bottom, the field in use never hidden behind the keyboard, and a question before unsaved text is lost.
- **F2. Fields, in this order:** location button; বিভাগ; জেলা; উপজেলা বা সিটি; ওয়ার্ড নম্বর (Dhaka city only); এলাকা; যিনি নেবেন তাঁর নাম; মোবাইল নম্বর; সম্পূর্ণ ঠিকানা; "এটিই প্রধান ঠিকানা". Remove the single division button (U7), "চেনা যায় এমন কিছু" and "নাম (বাড়ি, দোকান)" from the form. Keep the database columns and old values.
- **F3. Three dependent selects.** All look like form fields with a label. Each opens a full-height list with a search box and marks the chosen row. জেলা is closed until বিভাগ is chosen, and so on; changing one clears those below it. The route `GET /areas?level=division|district|upazila&parentId=` already exists. Division, district and upazila or city are required, in the app and on the server, and the server checks that they belong together. Today `_save` sends only `divisionId`; send all ids. Loading, error with retry, and an empty list each have a state.
- **F4. Dhaka city.** For district Dhaka the third select offers "ঢাকা উত্তর সিটি" and "ঢাকা দক্ষিণ সিটি" at the top, then the upazilas. Choosing a city shows ওয়ার্ড নম্বর, which the customer **types**; it is required, Bengali or English digits, North 1 to 54, South 1 to 75. Keep these limits as data. Then `upazilaId` is empty and `cityCorporation` plus `wardNo` are filled.
- **F5. GPS.** "আমার এখনকার অবস্থান নিন" uses the existing channel `pranidoctor/service-location`, method `current` (`ServiceLocationChannel.kt`). It answers `lat`, `lng`, `accuracyM`, or the errors `LOCATION_DENIED`, `LOCATION_DISABLED`, `LOCATION_TIMEOUT`, `LOCATION_BUSY`, `LOCATION_UNAVAILABLE`; each needs its own Bengali text and the form must stay usable without GPS. The Kotlin code waits only for the GPS provider, which often fails indoors: ask GPS and network together, take the first good fix, and keep the 20 second limit. Ask for permission only on the tap.
- **F6. From position to area.** Add `GET /areas/nearest?lat=&lng=` that finds the nearest upazila from the coordinates already stored in the location tables. First count how many upazilas have coordinates. If they are good enough, preselect division, district and upazila and show "অবস্থান নেওয়া হয়েছে। নিচের এলাকা মিলিয়ে নিন।"; the customer can change them. If they are missing, save the position and let the customer choose. Do not guess, and do not send the position to any outside service. Never preselect a ward.
- **F7. Storage.** Additive migration on `ShopAddress`: `latitude`, `longitude`, `accuracyM`, `locationTakenAt`, `cityCorporation`, `wardNo`, all nullable. Build the readable line on the server from the names ("মিরপুর ২, ওয়ার্ড ৭, ঢাকা উত্তর সিটি, ঢাকা"). Copy all of it into the order's address snapshot, so that the staff order page can show the place, ward and a map link. The position is personal: only the customer's own address and the staff order page may return it, and it never goes into a log.
- **F8. Phone:** `01[3-9]` and 8 digits, Bengali digits accepted and stored as English. When editing, keep the old number if the field is left empty and show it masked.
- **F9.** The list page and the address choice in checkout use the new line. The first saved address becomes the main one. After saving from checkout or a product page, the customer returns there with the new address chosen.

## G. What stays from FIX-COMMAND.md

Do these after F, in this order, without the emulator parts:

- **G1. Home, items B1 to B12.** Greeting with picture, the four tiles ডাক্তার, প্রজনন কর্মী, স্বাস্থ্যকর্মী, দোকান, help row, today's tasks, in progress, nearby, eight services, free questions, removal of the older blocks, pet owner home, new user home. B8 changes: no shelf; department tiles and the new product cards in one side-scrolling row.
- **G2. A2**, the provider list that fails to load on H04, and **A4**, the report corrections.
- **G3. C7** (full comparison page), **C8** (photos in review and return), **C9** (order tracking, my shopping, order list) with the new card style, **C11** (leftover message).
- **G4.** Not needed now: A1, A5, C1, C2, C3, C4, C5, C6, C10, C12, all of D, the emulator part of E, and the APK in F. They are cancelled or covered above.

## H. Finish

- **H1. Checks, once, at the end:** `flutter analyze` with no issue; the whole `flutter test`; backend typecheck, lint on changed files, `npx vitest run`; `npx prisma validate` and the migration on the local database; web typecheck. No new failure against the last report (backend had 15 failing files and 3 failing tests before the shop work). Do not repair unrelated old failures.
- **H2. Tests that must exist:** the null price in every model and screen; every button state of C4; heart and button tapped without opening the product; gallery and viewer swipe and thumbnails; area selects, city and ward rules; each GPS error; the drawer entries; paging past page 1 with one catalogue and with both.
- **H3. Pictures, one run only:** goldens at 390 dp in light theme and Bengali for R1 to R7, the basket, checkout and H01, plus R1 and R3 at 320 dp with 1.3 text. Put them in `app-user\home-shop\screenshots\round3\`. Open each one beside its target, fix overflow, cut Bengali letters and uneven rows in one pass, and render only the corrected ones again. Dark theme and English are left to the owner's test.
- **H4. Final report:** rewrite `app-user\home-shop\FINAL-REPORT.md`: every item ID with its status, the changed files, what was checked by test or golden and what only the phone can show (GPS, permission, payment page, keyboard, real swipe), the counts of A4, B2 and B6, and open points. End with the exact commands for the owner, in one block, to update the database, start the backend and run the app on his phone or emulator, and a short list of what to tap, in the order of section 2.

Then give me a short summary. Start now with A1.
