# FIX COMMAND: home and shop, round 2

Your first round built a working shop: routes, orders, quote, tests. An independent review on 2026-12-24 compared your emulator screenshots with `design\png` and read the code. The home screen does not match the approved design, several screens marked "Done" are not done, and some evidence is wrong. Fix all of it now, without stopping to ask me questions.

Everything in `COMMAND.md` sections 1, 2 and 8 still applies (uncommitted work, local database only, no new packages, no fake functions, emulator rules), and so do the rules in `HANDOFF.md`. One change: the AI technician job is finished, so its backend routes may be used, and it no longer blocks you.

Create `reports\agent-work\home-shop-2026-12-23\ROUND2-PROGRESS.md` with every item ID below and a status. Update it after every item and continue from it after a restart.

**A screen may be marked DONE only when** (a) a new emulator picture from this round exists, (b) you opened it next to the design PNG, and (c) the section order, tiles and components match. "Different on purpose" is allowed only for a server rule or a missing data source that you prove with a file and line. Otherwise the status is PARTIAL or BLOCKED.

---

## A. Evidence and safety: do these first

- **A1. Wrong evidence for H03.** `screenshots\H03-1.png` is an old picture from 2026-12-16, byte-identical to `reports\dashboard-visual\guest-home-393-light-bengali.png`. It shows the old four-tab bar. Take a real new-user picture and correct the report.
- **A2. H04 is an error, not an empty list.** "সেবাদাতাদের তালিকা পাওয়া যায়নি" comes from the `catch` in `doctor_directory.dart` (about line 366). Find the real exception and fix it. An empty answer needs its own friendly text and a way to widen the area. Show the "আবার অবস্থান নিন" button once. Find out why the map tiles do not load.
- **A3. Internal notes reach the customer.** The order timeline prints `event.note` (`shop_order_pages.dart` about line 1053, `shop.orders.ts` about line 829), so the customer sees "dev helper", "COD", "wallet". Remove staff and system notes from the customer reply on the server. Add a separate optional customer message that staff fill in on purpose. Add a test.
- **A4. Report corrections.** `VISUAL-REVIEW.md` says there is no brand filter, but `S06-1.png` shows one. It says no animal photos ship, but `assets\images\animals\category_*_photo.webp` are in the app and in `pubspec.yaml`. It says no upload route exists, but `/api/mobile/upload` and the support ticket photo flow do. Correct every wrong statement. Update the phase and screen tables in `PROGRESS.md`, which still say TODO.
- **A5. The phone build is missing.** `builds\user-debug-home-shop.apk` was never made. Make it at the end of this round (section F).

## B. Home: H01, H02, H03

Decision 48 and the four "Who do you need?" tiles are rejected. Build the approved design in this order: top bar, search, greeting, emergency, four provider tiles, help row, today's tasks, in progress, nearby, all services, shop shelf, free questions.

- **B1. Greeting card** with the picture `assets/images/home/hero_farm_vet.png` on the right at phone width, and the customer's area with a pin.
- **B2. Four tiles:** ডাক্তার, প্রজনন কর্মী, স্বাস্থ্যকর্মী, দোকান, in the design's four colours (green, gold, blue, warm). Each opens the nearby or provider list for that kind. "আমার খামার" and "পোষা প্রাণীর ডাক্তার" are not tiles here.
- **B3. Help row** "কাকে ডাকবেন বুঝতে পারছেন না?" opens the assistant if it works, otherwise H05.
- **B4. Today's tasks:** at most three, from the existing farm tasks and care attention routes, with the existing farm scope helper. The deworming action opens the dose flow and never completes it. Hide the section when there is nothing.
- **B5. In progress:** the next appointment, a running consultation, and the active shop order. Hide it when empty.
- **B6. Nearby:** map preview, tabs, up to three provider cards with distance, fee, rating and online state. Use the saved service area; do not ask for permission on home. Reuse the data code of H04.
- **B7. All services:** the design's eight tiles, two rows of four, each opening a real flow. Hide one only if its flow does not exist, and prove that.
- **B8. Shop shelf** with the shared shelf from C1 and department chips below it. **B9. Free questions** from the existing free zone routes.
- **B10.** Remove the older blocks from home: "খামারের সারাংশ" with zeros, "খামার ও প্রাণী", "সেবা বেছে নিন", "সাম্প্রতিক কার্যক্রম". Their functions must stay reachable from the farm tab, the drawer, the services tab or the inbox. List where each one went.
- **B11. H02 pet owner:** "আমার পোষা প্রাণী" with photos, pet services, pet doctors, pet products. Create a second development test account with two pets through the development seed and test with it. One account is not a reason to block this.
- **B12. H03 new user:** no "log in to see your farm" panel in the middle. Tiles first, then "কী পালেন?" with the eight animal photos and the choice saved locally.

## C. Shop

- **C1. The shelf is the signature of this design and it is broken now.** Each tile has its own short plank at the very bottom, and a small brown tick floats above the price. Build one shared shelf as in `S01-shop-home.png`: products stand on one continuous plank across the card, and the gold tag hangs directly from the plank's lower edge, with the name and comparison text below. Three products per row on S01 and home. Use it on S01, home and "একসঙ্গে যা লাগে". On S05 the photo stands on a short plank inside the row card. On S07 and S10 the plank runs under the main photo.
- **C2. Department pictures.** The photos in `assets\images\shop\departments\` replaced the drawings on purpose. Keep them; do not restore the old drawings. Fix how they look: the photo fills the top of the tile edge to edge with rounded corners, like the animal photos, instead of a small grey square inside a white card. Use the same files on S01, S02, S03 and as the fallback for products without a photo.
- **C3. Animals:** eight tiles with the existing category photos (গরু, ছাগল, মুরগি, হাঁস, বিড়াল, কুকুর, খরগোশ, অন্যান্য) instead of three groups with a paw. Work out the animal of a product from its category code (`cat-`, `dog-`, `bird-` and so on) as mapping data. An animal with no product is hidden.
- **C4. Wrong department.** Perfume, shampoo, wipes, grooming brushes and ear cleaner appear under ওষুধ, because `cat-care-and-health`, `dog-health-and-accessories` and `animal-health-products` are mapped to `medicine`. ওষুধ must hold only real medicines: `CatalogMedicine` rows and clear medicine categories. Move the mixed categories to coat and skin care or accessories, or split them by product. Review all 103 mappings, and map the 34 unmapped ones where the name is clear. List the rest for me.
- **C5. S05 list:** white cards, thumbnail on the shelf, pack size, rating when present, comparison text ("অন্য সাইটের চেয়ে ৳ ৩০ কম"), and a labelled button "কিনুন" or "দেখুন" instead of an icon. Active filter chips with a remove mark, and the product count.
- **C6. S07 and S10:** share button (thumbnails already work, keep them), brand and rating line, pack chooser for products with several variants (test with one), product facts, review section, delivery and return card. Comparison rows show the stock text and the difference in taka ("৳ ২০ কম", "৳ ৪০ বেশি") and one plain sentence on top.
- **C7. S08** is its own screen, opened from "দামের পুরো তুলনা দেখুন", with the pack chooser. The short card stays on S07.
- **C8. S20 and S21 photos.** Attach photos through the existing upload code with an additive purpose, checked for owner, type and size.
- **C9. S15** needs the dark status header, the shelf with the order's photos, done, current and coming steps, "সাহায্য চাই" (existing support ticket) and "অর্ডার বাতিল" while allowed. **S16** needs all rows of the design with icons and the active order card on top. **S17** status colours: gold for active, green for finished.
- **C10. Words.** Use the design's words everywhere: ঝুড়ি (not কার্ট), ছাঁকনি (not ফিল্টার), "ঝুড়িতে নিন". Bengali digits on every screen: home shows "0" and "1" now. Page titles are bold and left-aligned beside the back arrow. Main buttons have a 14 dp radius, not a pill.
- **C11. Leftover message.** "কার্টে যোগ হয়েছে" stays on screen over the cart and the checkout button. Clear it when the page changes, and never show it on those two screens.
- **C12. Sample prices are misleading.** ৳ 30 for something sold elsewhere at ৳ 580 makes the comparison meaningless. Undo the samples, then apply new ones: for items with a dated outside price use 90 to 110 percent of it, rounded to 5 taka. Still marked as development samples, still undoable. Include at least 20 products with several variants, all 12 departments where products exist, and some cattle and poultry items.

## D. Journeys that were never shown

Walk each one on the emulator with real local data and save pictures:

1. Staff change an order's status on the web admin page (not with `dev-deliver-order.ts`), and the app shows it. This was never proved.
2. Coupon: create one on the staff page, see it on S19, use it in the cart, order with it.
3. Wallet: enough money and not enough. Add development balance through the existing code path.
4. Online payment in the gateway sandbox: success, cancel, pay again. Never real money. If the sandbox cannot be reached, prove it with the fake gateway and say so.
5. Prescription: issue one in the development database through the existing doctor flow, with clearly named test data from the medicine catalogue, for the test patient only. Then S11 → order. Also prove that the server refuses a prescription medicine without one.
6. Guest fills the basket, signs in, basket is kept. Reorder. Cancel before packing. Back-in-stock alert. Return approved by staff and money credited to the wallet.
7. Aeroplane mode on home, list, basket and checkout. Close the app during checkout and open it again.
8. An approved development provider of each kind with a location, so H04 and the home section show real cards. Use the existing demo seed for discovery; do not change real accounts.

## E. Look checks

- Dark theme and English on the emulator for H01, H04, S01, S05, S07, S10, S12, S13, S15 and S17. The first round had none.
- Golden images at 320, 360 and 393 dp with 1.3 text for all screens. Open them and look.
- For every one of the 28 screens, one side-by-side picture, design left and app right, in `app-user\home-shop\screenshots\round2\compare\<ID>.png`.

## F. Finish

1. `flutter analyze`, `flutter test`, backend typecheck, lint on changed files and `npx vitest run`, web typecheck. No new failures against round 1.
2. Build with `scripts\build-apks.ps1 -App user -ApiBaseUrl http://<this PC's LAN IP>:3000`. The script writes to `builds\user-debug-round3b.apk`: copy that file to a dated name first, and copy the new build to `builds\user-debug-home-shop.apk`. Check that the APK starts the real app and not a preview entry point, and report its size and SHA-256.
3. Rewrite `app-user\home-shop\FINAL-REPORT.md`: every item A1 to F3 with its status and picture, all 28 screens as DONE, PARTIAL or BLOCKED by the rule above, what was seen with real data and what with fixtures, and what is still open.

Work in the order A, C1 to C4, B, the rest of C, D, E, F. Do not claim something works unless you ran it and saw it. Start now.
