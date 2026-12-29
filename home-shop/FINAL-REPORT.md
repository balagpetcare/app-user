# Home and shop — round 3 final report

Round 3 made the whole catalogue visible, rebuilt the shop screens against `design\round3\R1`–`R7`,
and repaired the home screen against `FIX-COMMAND.md`. Nothing was committed: every change is in the
working tree.

Sources of truth, in order: `SHOP-COMMAND.md` > `design\round3` > `HANDOFF.md` > `design\png`.

## 1. Item status

`CODED` = written, `CHECKED` = proved by a test, a measurement or a server answer in this round.
Per-item notes live in `reports\agent-work\home-shop-2026-12-23\ROUND3-PROGRESS.md`.

### A. Backend: the whole catalogue visible

| ID | Status | Note |
|---|---|---|
| A1 every active row lists, priced or not | CHECKED | the price filter is gone from every read in `shop.catalog.ts`; a product with no variant row still lists through a LEFT JOIN |
| A2 `priceBdt: number \| null` and `availability` | CHECKED | `Availability` + `availabilityOf()` in `shop.shared.ts`; app models use `priceOrNull` / `numberOrNull`, never `toNumber` (which turns `null` into `0`) |
| A3 orders stay strict | CHECKED | `resolveLines` returns blocked entries with `NOT_FOR_SALE` / `NOT_AVAILABLE`; `quote` passes them on, `placeOrder` refuses, `reorder` names what is gone |
| A4 one statement, paging, stable order | CHECKED | single `UNION ALL` with `DISTINCT ON` and `COUNT(*) OVER ()`; two queries per page. Page 1 **157 ms**, paged **125 ms** (`scripts/shop/round3-check.ts`), 20 rows, total 24954 |
| A5 one row per product | CHECKED | `variantCount` + `priceFromBdt`; a multi-pack product lists once |
| A6 department cache key | CHECKED | written under the key it is read with (`shop.round3.test.ts`) |
| A7 filters ignore null prices | CHECKED | a price band never hides a row that has no price |
| A8 shelves prefer sellable rows with a photo | CODED | `/home` keeps the catalogue default order; `cheap` no longer hides unpriced rows |

### B. Backend: departments, animals, details, bad prices

| ID | Status | Note |
|---|---|---|
| B1 all departments, empty page allowed | CHECKED | 13 tiles including `other` "অন্যান্য পণ্য"; department counts sum **24954** |
| B2 nothing lost in the mapping | CHECKED | 136 categories mapped, 33 previously unmapped now mapped, 283 product-level overrides; sum 24954 = **9581 products + 15373 medicines** |
| B3 split mixed categories by product name | CHECKED | additive table `ShopProductMap`; product rules scoped to products whose category maps to `medicine` |
| B4 eight animals | CHECKED | `ANIMAL_KEYS`, `animalsOfProduct`, `animalsOfMedicine`; cows, goats, chickens, ducks, cats, dogs, rabbits, other |
| B5 full details, cleaned source text | CHECKED | `cleanSourceText`; `উপাদান` / `ব্যবহারের নিয়ম` / `সতর্কতা` pushed onto `productFacts`; setting `showSourceDescriptions` defaults on |
| B6 impossible source prices filtered | CHECKED | one-third-to-three-times guard (`isBelievableComparison`) used by `compareRows`; audit in `scripts/shop/audit-source-prices.ts` — 9935 source rows, **3720 suspicious**, **53 believable** |
| B7 development sample prices | CHECKED | 90–110 % of a dated outside price, rounded to 5 taka: 80 items (70 products, 10 medicines), 15 products with several priced variants, `--undo` restores |
| B8 internal notes never reach the customer | CHECKED | additive nullable `ShopOrderEvent.customerNote`; the customer timeline reads only it |

B6 detail, believable rows per site (suspicious of total): petzonebd 1828/2565, pettownbd 1007/1343,
petelementsbd 864/1297, mewmewshopbd 15/3372, shokhertola80taka 4/769, justpet.bd 2/269, arogga 0/176,
pet.com.bd 0/144.

### C. App: front page, search, card

| ID | Status | Note |
|---|---|---|
| C1 search field | CODED | `ShopSearchField`: white, 1.5 dp primary border, 50 dp, primary icon; used on the front page, search, lists |
| C2 basket button | CODED | `ShopBasketButton`: 50 dp filled square, badge on the corner outside the shape |
| C3 department and animal tiles | CODED | photo edge to edge on a fixed name strip, equal heights, three departments a row, four animals a row |
| C4 one product card | CHECKED | `ShopProductTile` in every grid, shelf and wishlist row through `ShopNav.productCard`; five button states; heart, card and button are three separate 44 dp targets |
| C5 wishlist | CHECKED | one `ShopWishlist` per session, optimistic with rollback, a guest is asked to sign in, unavailable rows stay listed |
| C6 "এলে জানাবেন" | CODED | `setAlert`, then the card reads "জানানো হবে" |
| C7 front page | CODED | header, search + basket, delivery row, 13 departments, 8 animals, prescription card, shelves নতুন এসেছে / কম দামে / ওষুধ ও ভিটামিন, then "সব পণ্য" as an endless two-column grid; "আমার কেনাকাটা" removed; lazy slivers, `cacheWidth` on photos, 96 dp room for the bottom bar |
| C8 department page | CODED | banner, sub chips, sort, "ছাঁকনি", count, sub rows with "সব দেখুন", endless grid, empty state |
| C9 list states | CHECKED | skeleton, next-page spinner, end line, retry that keeps rows, empty state with "ছাঁকনি সরান", scroll kept, a late answer of an older filter ignored by a token |
| C10 words | CODED | ঝুড়ি, ছাঁকনি, "ঝুড়িতে নিন", "প্রধান ঠিকানা", cart tooltip ঝুড়ি; Bengali digits everywhere; page titles bold and left |

### D. Shop drawer

| ID | Status | Note |
|---|---|---|
| D1 right-side menu | CODED | shop tab carries `endDrawer` + `endMenu` (`main.dart`); every page pushed by `ShopNav` gets it through `ShopDrawerScaffold` |
| D2 entries | CHECKED | three groups — shop, mine (আমার কেনাকাটা, ঝুড়ি, আমার অর্ডার, পছন্দের তালিকা, আবার কিনুন, প্রেসক্রিপশনের ওষুধ), help (সুবিধা, কুপন, আমার ঠিকানা, ফেরত ও টাকা, সাহায্য চাই, অ্যাপের মূল মেনু); a guest is asked to sign in at the top |
| D3 shared shop scaffold | CODED | `ShopDrawerScaffold`: edge swipe, one drawer, no second app bar |
| D4 close first, no double push | CODED | the drawer closes, then a single push |

### E. One product

| ID | Status | Note |
|---|---|---|
| E1 gallery | CHECKED | `PageView`, thumbnails with the marked one scrolled into view, "১ / ৪", fixed height, `contain` |
| E2 full screen viewer | CHECKED | own route, opens at the tapped photo, thumbnails, pinch and double-tap zoom with paging locked while zoomed, name and price under it, the last photo is kept on return |
| E3 comparison box | CODED | own card, bars from one zero, difference and last-seen, "দামের পুরো তুলনা দেখুন" as its own route, "দাম ভুল? জানান"; absent without a believable row |
| E4 delivery box | CODED | place + "বদলান", free-delivery progress from the live quote plus this item, cost, ways to pay, returns; no invented day |
| E5 long page order | CODED | gallery → brand → name → rating → price/stock → variants → comparison → delivery → prescription → পণ্যের বিস্তারিত → বর্ণনা → উপাদান → ব্যবহারের নিয়ম → সতর্কতা → মতামত → প্রশ্ন → একই রকম পণ্য |
| E6 bottom bar | CHECKED | − number + and "ঝুড়িতে নিন · ৳ ৪৪০"; "এলে জানাবেন" across the width for the two unbuyable states; 20-unit limit from the server |
| E7 share | BLOCKED | the Android code has no share channel (`service_video`, `service-location`, `call_permissions`, `user_dev`, `payment`, `ringtone`, `photo` only), so no button was added |

### F. Address

| ID | Status | Note |
|---|---|---|
| F1 full page | CODED | own route, "নতুন ঠিকানা" / "ঠিকানা বদলান", fixed bottom save, keyboard inset, "লেখাটি মুছে যাবে" before unsaved text is lost |
| F2 fields | CODED | location button, বিভাগ, জেলা, উপজেলা বা সিটি, ওয়ার্ড নম্বর (Dhaka only), এলাকা, name, phone, full address, "এটিই প্রধান ঠিকানা"; the landmark field is gone |
| F3 three selects | CHECKED | field-shaped buttons, full-height sheet with a search box, chosen row marked, each closed until the level above is chosen, changing one clears below; skeleton, error with retry, two empty states |
| F4 Dhaka city and ward | CHECKED | "ঢাকা উত্তর সিটি" / "ঢাকা দক্ষিণ সিটি" first in the third select; typed ward, north 1–54, south 1–75; `upazilaId` empty, `cityCorporation` + `wardNo` filled |
| F5 GPS | CHECKED | `pranidoctor/service-location` `current`, one Bengali sentence per error code, the form stays usable without a position, permission asked only on the tap; `ServiceLocationChannel.kt` now asks GPS and network together, keeps the best fix, and falls back to `getLastKnownLocation` when nothing arrives inside 20 s |
| F6 `/areas/nearest` | CODED | the route answers `{ items: [] }` because 0 of 494 upazilas carry coordinates; the app saves the position and preselects neither area nor ward |
| F7 storage and readable line | CHECKED | additive migration applied; `line`, `cityCorporation`, `wardNo`, `latitude`, `longitude`, `accuracyM`, `locationTakenAt`; the order snapshot copies all of them |
| F8 phone | CHECKED | `^01[3-9]\d{8}$` after digit conversion, an empty field keeps the old number, the saved number is shown masked |
| F9 list and checkout use the new line | CODED | `fullLine` on both; the picker returns the new address to checkout; the first address becomes প্রধান on the server |

### G. Kept from FIX-COMMAND

| ID | Status | Note |
|---|---|---|
| G1 home B1–B12 | CODED | `lib\features\home\enterprise_dashboard.dart`: greeting with picture, four tiles, help row, today's tasks, in progress, nearby, eight services, free questions, the old blocks removed, pet-owner and new-user variants |
| G2 A2 + A4 | CHECKED | A2 root cause, proved against the running server: the app asked `http://<host>/discovery/providers/nearby` while the module is mounted at `/api/discovery` (404 `ROUTE_NOT_FOUND`), and the reply `{ success, data, meta }` was parsed as the auth envelope `{ ok, data }`. `AuthApi._uri` now maps `/discovery/` to `/api/discovery/`, and `_discoveryObject` reads that envelope. The location button was drawn twice and now once; an empty answer offers "এলাকার পরিধি বাড়ান" (30 → 100 km); tiles send a User-Agent and have an `errorBuilder`. A4: the three wrong sentences in `VISUAL-REVIEW.md` are corrected and the phase and screen tables in `PROGRESS.md` no longer say TODO |
| G3 C7, C8, C9, C11 | CODED | full comparison page, photos in review and return, tracking + my shopping + order list on the new card, the leftover message cleared on a page change |

### H. Finish

| ID | Status | Note |
|---|---|---|
| H1 checks | CHECKED | section 3. `flutter analyze --no-pub` clean; whole `flutter test` **1747 pass, 0 fail**; backend `npx tsc --noEmit -p tsconfig.build.json` clean; `npx prisma validate` valid; `npx vitest run` **3 failing tests in 15 files, every one of them there before this round**; the three migrations applied to the local database |
| H2 required tests | CHECKED | `test\shop_round3_test.dart` new, **21 pass**; `test\shop_screens_test.dart` **50 pass**, including the 20 layout cases at 320/360/393/480 dp with 1.3 text; `test\enterprise_dashboard_test.dart`, `test\nearby_map_test.dart` and `test\widget_test.dart` moved to the rebuilt home and the discovery envelope |
| H3 pictures | CHECKED | `app-user\home-shop\screenshots\round3\` |
| H4 this report | CHECKED | — |

## 2. Changed files

Backend (`pranidoctor-backend`):

- `src/modules/shop/shop.catalog.ts` — A1–A7, B1–B7 (one-query paging, departments, animals, details, clean text)
- `src/modules/shop/shop.shared.ts` — `Availability`, `availabilityOf`, `cleanSourceText`, `isBelievableComparison`
- `src/modules/shop/shop.orders.ts` — A3 blocked lines, B8 timeline, F7 snapshot
- `src/modules/shop/shop.account.ts` — B8 `customerNote`, address fields, `nearestAreas`
- `src/modules/shop/shop.routes.ts` — `GET /areas/nearest`, address and order routes
- `src/modules/shop/shop.purchase.test.ts` — stricter order rules
- `src/modules/shop/shop.round3.test.ts` — new: availability, believability, clean text, cache key, paging, timeline
- `prisma/schema.prisma` — `ShopProductMap`, `ShopOrderEvent.customerNote`, address columns
- `prisma/migrations/20261231100000_shop_round3_address_and_product_map/migration.sql`
- `prisma/migrations/20261231110000_shop_order_event_customer_note/migration.sql`
- `scripts/shop/audit-source-prices.ts` — new, read-only census
- `scripts/shop/dev-sample-prices.ts` — 90–110 % samples with `--undo`
- `scripts/shop/round3-check.ts` — the A4 timings

App (`app-user`):

- `lib/features/shop/widgets/shop_ui.dart` — `ShopProductTile`, `shopCardHeight`, `shopTwoColumnGrid`, `ShopSearchField`, `ShopBasketButton`, `ShopDepartmentCard`, `ShopAnimalCard`
- `lib/features/shop/widgets/shop_drawer.dart` — new: `ShopDrawer`, `ShopDrawerScaffold`, `ShopDrawerButton`, `ShopHelpPage`
- `lib/features/shop/pages/shop_home_page.dart` — C7
- `lib/features/shop/pages/shop_departments_page.dart`, `shop_search_page.dart`, `shop_list_page.dart` — C1–C4, C8, C9
- `lib/features/shop/pages/shop_product_page.dart` — E1–E7
- `lib/features/shop/pages/shop_addresses_page.dart` — F1–F9
- `lib/features/shop/pages/shop_checkout_page.dart` — the address call site
- `lib/features/shop/pages/shop_nav.dart` — `productCard`, drawer wrapping, `prescriptions`
- `lib/features/shop/pages/shop_cart_page.dart`, `shop_account_pages.dart`, `shop_order_pages.dart` — C10 words, C5/C6, G3
- `lib/features/shop/state/shop_state.dart` — `ShopWishlist`
- `lib/features/shop/models/shop_models.dart` — nullable prices, `availability`
- `lib/features/shop/data/shop_api.dart` — nearest areas, save at a position
- `lib/main.dart` — shop tab `endDrawer`, `endMenu`
- `lib/features/auth/auth_api.dart` — G2 discovery path and envelope
- `lib/features/home/doctor_directory.dart` — G2 one location button, widen the area
- `lib/features/home/enterprise_dashboard.dart` — G1
- `lib/dev/shop_fixtures.dart` — paged mode, an unpriced row, four photos, level-aware areas
- `android/app/src/main/kotlin/com/pranidoctor/pranidoctor_user/ServiceLocationChannel.kt` — F5
- `test/shop_round3_test.dart` — new, H2
- `test/shop_round3_golden_test.dart` — new, H3
- `test/shop_screens_test.dart` — repaired to the rebuilt pages
- `test/enterprise_dashboard_test.dart`, `test/nearby_map_test.dart`, `test/widget_test.dart` — repaired to the G1 home and the discovery envelope
- `lib/features/home/home_shop_sections.dart` — the home building blocks kept beside the home page
- `lib/features/farm/farm_group_ration.dart` — one undefined name fixed so the tree compiles

## 3. Proved by test or measurement, and what only the phone can show

Proved here:

- `flutter analyze --no-pub`: no issues. `flutter test`: **1747 pass, 0 fail**.
- backend `npx tsc --noEmit -p tsconfig.build.json`: clean. `npx prisma validate`: valid. `npx vitest run`: 3 failing tests in 15 files, all of them failing before this round and unrelated (environment and the older suites).
- the null price, in the model and on screen ("এখন পাওয়া যাচ্ছে না", never `৳ ০`);
- the five card states and the three separate taps (card, heart, button);
- the gallery counter, swipe, thumbnail and the viewer's return to the same photo;
- the three area selects, the two Dhaka city corporations, the ward rules, and each GPS error sentence;
- the drawer entries for a signed-in customer and for a guest;
- paging past page 1 with both catalogues;
- A4 timings, the B2 count, the B6 census, the A2 server answers (404 before, 403 `FEATURE_DISABLED` behind the off flag).

Only the phone can show: the real GPS fix and the permission dialog, the EPS payment page, the keyboard
inset on the address form, a real finger swipe on the gallery and the drawer edge swipe, and the
appearance of the tile images over a mobile network.

## 4. Open points

1. **`DISCOVERY_NEARBY_ENABLED=true`** must be set in the backend environment, otherwise H04 and the home
   "nearby" strip answer `403 FEATURE_DISABLED`. The flag is a pilot gate, not a bug; it is left to the
   owner to turn on.
2. **No provider carries a location yet**, so even with the flag on the list is empty until a provider
   shares a position (`ProviderPresence` + consent). The screen now says so and offers to widen the area.
3. **S19 coupons** has no row in the development database.
4. **H02 pet-owner home** needs the second development account with two pets (item G1/B11).
5. **E7 share** has no Android channel to talk to.
6. **`other.png`** is not in `app-user\assets\images\shop\departments\`, so the অন্যান্য পণ্য tile draws
   an icon instead of a photo.
7. **494 upazilas have no coordinates**, which is why F6 cannot preselect an area and why `/areas/nearest`
   answers with an empty list.
8. **3720 of 9935 source prices are not believable** and are not shown as comparisons; the comparison
   card is absent for those products by design.
9. **Product names are the imported English names**; the design shows Bengali sample names.
10. **Dark theme and English** were not pictured this round (H3 asks for light Bengali plus two 320 dp
    checks).

## 5. Commands for the owner

Database (local only), backend, then the app:

```
cd pranidoctor-backend
npx prisma migrate deploy
npx prisma generate
npx tsx scripts/shop/dev-sample-prices.ts        # only if the sample prices were undone
$env:DISCOVERY_NEARBY_ENABLED="true"; npm run dev
```

In a second window, with the phone on the same network (replace `192.168.0.10` with this PC's address):

```
cd app-user
flutter run --dart-define=API_BASE_URL=http://192.168.0.10:3000
```

Undo the development data when finished:

```
cd pranidoctor-backend
npx tsx scripts/shop/dev-sample-prices.ts --undo
```

What to tap, in this order:

1. Sign in, open দোকান — the front page: search + basket, delivery row, 13 departments, 8 animals, the
   three shelves, then "সব পণ্য" scrolling without end.
2. Scroll to the end of a shop; a row without our price reads "এখন পাওয়া যাচ্ছে না" and cannot be bought.
3. Tap a card's heart (nothing opens), then its button (the basket badge moves), then the card itself.
4. On a product: swipe the gallery, tap a photo for the viewer, pinch, come back to the same photo.
5. Sandwich menu on the right — every drawer entry opens its screen.
6. কাছাকাছি (H04): allow the position, widen the area if it is empty, and check the map tiles.
7. আমার ঠিকানা → নতুন ঠিকানা: division, district, upazila, and for Dhaka the city corporation and ward.
8. Fill the basket and go to checkout; place a cash-on-delivery order and watch the timeline.
9. Set the system text size to the largest step and walk the front page, a product and the basket.
