# HANDOFF: home and shop, screen map

Files: `design/png/<ID>-*.png` and `design/html/<ID>-*.html`.
Status of the data source, checked in code on 2026-12-23: EXISTS = found; EXTEND = found, needs additive work; NEW = not found. Confirm each one in code before use. The live code wins over this file.

Samples in the design (names, prices, ratings, distances, "ওয়েবসাইট ক/খ/গ") must never be copied into app code.

## 1. Home

| ID | Screen | Behaviour | Data |
|---|---|---|---|
| H01 | Home, farmer | Sections in this order: top bar, search, greeting, emergency, four provider tiles, help row, today's tasks, in progress, nearby, services, shop shelf, free questions. Hide a section that has no data; never show an invented task. Keep the drawer, top bar, search bar and greeting card. | `EnterpriseHome` in `enterprise_dashboard.dart`, dashboard context, farm-ops tasks, `/api/mobile/care/attention`: EXISTS. Shop shelf: NEW |
| H02 | Home, pet owner | Same shell, "my pets" first, pet doctors and pet products. | animals, discovery: EXISTS |
| H03 | Home, guest or no animals | Provider tiles and the animal picker. The choice only orders content; save it locally. The existing mandatory location step stays before it. | local preference |
| H04 | Nearby | Map on top, list below, tabs by provider kind, "এখন আছেন" filter. | `NearbyProviderScreen`, `/providers/nearby`: EXISTS |
| H05 | All services | Every row opens a real existing flow. Hide a row whose flow does not exist. | service categories, existing screens |
| H06 | Global search | Grouped results: services, nearby providers, products, questions. Debounce 300 ms, minimum 2 characters, groups load and fail independently. | discovery and free zone: EXISTS. Products: NEW |

Home rules:
- Which home: farm animals or a farm → H01; only pets → H02; guest or nothing registered → H03. A user with both gets H01 with a "আমার পোষা প্রাণী" section after today's tasks.
- "দিয়েছি" on a deworming task must open the existing dose flow. A dose is never completed from home, because a proof photo is required.
- The nearby API has a minimum radius of 30 km. The design text "৫ কিমির মধ্যে" is a sample: show the radius the server really used, and sort by distance.
- The "অফিস" tab on H04: no clinic or government office table was found. Hide the tab unless real data exists.
- "কাকে ডাকবেন বুঝতে পারছেন না?" opens the existing assistant if a working endpoint exists. Otherwise it opens H05.
- Provider card: name, photo or role icon, role, distance, fee, rating (hide when there are no ratings), online state. Never a phone number.

## 2. Shop

| ID | Screen | Behaviour | Data |
|---|---|---|---|
| S01 | Shop home | Search, cart with count, delivery area, 12 departments, animals, prescription card (only with an issued prescription), shelves, my shopping. Hide an empty shelf. | NEW |
| S02 | All departments | Left rail and right sub-list. Changing department keeps the rail position. | NEW |
| S03 | One animal | Department tiles limited to that animal. | NEW |
| S04 | Search | Matching departments, products, recent searches (stored locally, removable one by one). | NEW |
| S05 | Product list | Paged, filter count, removable filter chips, sort, wishlist heart. Medicines that need a prescription show "দেখুন", not "কিনুন". | NEW |
| S06 | Filters | Animal, price range, brand, other. Show only values that exist in the current result. Bottom button shows the result count. | NEW |
| S07 | Product | Swipeable photos with thumbnails and full-screen zoom, variant groups, price, own stock text, comparison, delivery, facts, reviews, questions, related. Bottom bar: quantity and add to cart. | tables EXIST, customer API NEW |
| S08 | Price comparison | Per variant, sorted by price, difference to our price, last checked date, "wrong price" report. | `CatalogProductSource`: EXISTS, API NEW |
| S09 | Reviews | Average, distribution, list with photos. | NEW |
| S10 | Medicine | No direct add to cart when a prescription is needed. Generic, company, form, pack, withdrawal days only when set by a doctor. | tables EXIST, customer API NEW |
| S11 | Buy from prescription | Medicines of one issued prescription, tick and quantity. Not in stock: no substitute, link to the doctor's chat. | prescription EXISTS, matching by `catalogMedicineId` |
| S12 | Cart | Quantity, remove with undo, coupon, totals from the server quote. | NEW |
| S13 | Checkout | Address, landmark, mobile, payment choice, final total. | NEW, wallet and EPS code EXIST |
| S14 | Addresses | List, add, edit, delete, choose. District, upazila, union from the existing area data. | NEW |
| S15 | Order tracking | Real status history with times. "সাহায্য চাই" opens the existing support ticket. Cancel only while allowed. | NEW, support EXISTS |
| S16 | My shopping | Links with live counts. Hide a zero count. | NEW |
| S17 | My orders | All, active, finished. "আবার কিনুন" adds items at today's price and reports items that are gone. Include existing `PdProductOrder` rows read-only. | NEW |
| S18 | Wishlist | Price now, price drop since saved, stock, "এলে জানাবেন". | NEW |
| S19 | Coupons | Usable, expired, code entry. | NEW |
| S20 | Write review | Only for a delivered item, once per order item. Nothing is preselected. | NEW |
| S21 | Return or complaint | Order item, reason, photo. An approved refund goes to the wallet. | NEW, wallet credit EXISTS |
| S22 | States | Skeleton, not found, offline, price changed. Use on every screen, not as a separate page. | |

## 3. Rules behind the screens

**Our price.** Only `CatalogProductVariant.sellPriceBdt` and `CatalogMedicineVariant.priceSellBdt` are our prices. `priceRefBdt` and every price in `CatalogProductSource` belong to other sites and are never sold at or shown as ours. A variant without our price is not listed to customers.

**Comparison.** Compare the same variant only (`variantId` matches). Show the real site name and `lastSeenAt`. Leave out rows with no price, no date, or older than the freshness setting (default 30 days). With no valid row, hide the section. Say it plainly when another site is cheaper. No link out of the app. The claim "সবচেয়ে কম" appears only when it is true against every shown row.

**Stock.** `stockStatus` in the catalogue was imported from other sites, so it is not our stock. "মজুদ আছে" needs our own stock state. When it is unknown, show "অর্ডারের পর নিশ্চিত করা হবে".

**Medicines.** `sourceClinical`, reference label text and internal notes are never sent to the customer app. Prescription needed: the brand value first, then the generic value; if both are empty, a MEDICINE counts as needed and a SUPPLEMENT as not needed. The server enforces this again when the order is placed.

**Photos.** Use `publicUrl`, else an https `sourceUrl`, cover first. Do not download, copy or upload product photos into the app or R2. On error or no photo, show the department drawing.

**Sponsorship.** Never show a "sponsored" mark or a ranking reason to customers.

**Empty cart (S12).** The state picture still shows the coupon row, totals and button. In the app show only the empty message and "দোকানে যান".

## 4. Departments

The database has about 138 flat source categories. Map them to these 12 through data, not code. One category may map to one department and one sub-department.

| Key | Bengali | English | Drawing |
|---|---|---|---|
| medicine | ওষুধ | Medicine | medicine.png |
| vitamin-mineral | ভিটামিন ও মিনারেল | Vitamins and minerals | vitamin-mineral.png |
| cattle-feed | গবাদি পশুর খাদ্য | Cattle feed | cattle-feed.png |
| poultry-feed | মুরগি-হাঁসের খাদ্য | Poultry feed | poultry-feed.png |
| pet-food | পোষা প্রাণীর খাবার | Pet food | pet-food.png |
| poultry-equipment | মুরগির খামারের সরঞ্জাম | Poultry equipment | poultry-equipment.png |
| dairy-equipment | ডেইরির সরঞ্জাম | Dairy equipment | dairy-equipment.png |
| disinfectant-cleaning | জীবাণুনাশক ও পরিষ্কার | Disinfectants and cleaning | disinfectant-cleaning.png |
| clinical-supplies | চিকিৎসার সরঞ্জাম | Clinical supplies | clinical-supplies.png |
| coat-skin-care | লোম ও ত্বকের যত্ন | Coat and skin care | coat-skin-care.png |
| collar-belt-rope | কলার, বেল্ট ও দড়ি | Collars, belts and ropes | collar-belt-rope.png |
| toys | খেলনা | Toys | toys.png |

Sub-departments are in `design/html/S02-departments.html`. A category that fits none stays unmapped and is listed in the final report; its products remain reachable by search. A department with no visible product is hidden.

## 5. Look

Use the existing `PraniDoctorUserApp.themeFor` roles. Design values for reference:

| Role | Light | Theme source |
|---|---|---|
| Primary | `#087F5B` | `scheme.primary` |
| Dark header, prescription card | `#064E3B` | `onPrimaryContainer` or a semantic extension |
| Soft primary | `#DDEFE6` | `primaryContainer` |
| Price tag | `#EABF42`, text `#2B2100` | `secondary` |
| Background / card | `#F7FAF8` / `#FFFFFF` | scaffold / `surface` |
| Card border / control border | `#DDE6E1` / `#A9BDB3` | `outlineVariant` / `outline` |
| Text / secondary text | `#16231D` / `#52635B` | `onSurface` / `onSurfaceVariant` |
| Emergency | `#A3261E` | `error` |
| Prescription info | `#E6EEF8`, text `#163A69` | semantic extension |
| Reproduction | `#FBF0CF`, text `#5C4300` | semantic extension |
| Shelf | `#B98B54`, edge `#94693A` | semantic extension |

Radius: card 16, control 12 to 14, provider tile 18. Gutter 16. Text: page title 18 to 21, section 17 to 18, body 15, helper 13 to 14, line height 1.5. Main button 52 dp, other targets at least 48 dp.

Signature element: products stand on a wooden shelf, and the gold price tag hangs from the shelf edge. Keep it on shop home, home shelf, list rows and product page.

Dark theme and English are not drawn. Derive them from the same roles and the app's language pattern.
