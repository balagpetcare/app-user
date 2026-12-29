# খামার মডিউল — বাস্তবায়ন রিপোর্ট

তারিখ: ২৩ ডিসেম্বর ২০২৬
ডিজাইন সোর্স: `app-user/farm/design/` (৫১টি বোর্ড) + `design/referances/` (৯টি সেকশন)

## ১. কী বানানো হয়েছে

| স্তর | কাজ |
| --- | --- |
| Flutter (`app-user`) | নতুন `lib/features/farm/` — ১১টি ফাইল, মোট ~৯,০০০ লাইন; নিবন্ধন উইজার্ড থেকে শুরু করে খামার-শেল, ৮টি প্রধান পাতা, প্রাণী-প্রোফাইল + ৮ ট্যাব, রেশন/খাদ্য (৫), কৃমি/টিকা (৭), প্রাণী-যোগ (৬), পরিচালনা (৮) |
| ব্যাকএন্ড (`pranidoctor-backend`) | শুধু যা সত্যিই অনুপস্থিত ছিল: নতুন প্রাণীর যত্ন-নিয়মের মোবাইল রুট `GET /api/mobile/care-plan/new-animal` (pure rules + service + adapter + route + ৭টি ইউনিট টেস্ট) |
| অ্যাডমিন (`pranidoctor-web`) | কোনো পরিবর্তন লাগেনি — নতুন প্রাণীর নিয়মের প্যানেল (`/admin/care-plan/new-animal-policy`) আগেই ছিল |

## ২. ডিজাইন বোর্ড ↔ ফাইল ম্যাপিং

| বোর্ড (design/*.dc.html) | বাস্তবায়ন |
| --- | --- |
| `Reg1Welcome`–`Reg6Done` | `lib/features/farm/farm_registration.dart` → `FarmRegistrationWizard` |
| `Home` | `farm_shell.dart` → `FarmHomeShell`, `FarmHomePage` |
| `Drawer` | `farm_shell.dart` → `FarmDrawerPanel` |
| `RightPanel` | `farm_shell.dart` → `FarmRightPanel` |
| `Sections`, `Main` | `farm_pages.dart` → `FarmSectionsPage`; `farm_shell.dart` → বিভাগ-চিপ |
| `AnimalList` | `farm_pages.dart` → `FarmAnimalListPage` |
| `AnimalProfile`, `AnimalInfo`, `AnimalRepro`, `AnimalTimeline` | `farm_animal_profile.dart` → `FarmAnimalProfilePage` (৮ ট্যাব), `FarmAnimalTimelinePage` |
| `AnimalWeight`, `WeightEntry` | `farm_animal_forms.dart` → `FarmWeightEntryPage`; প্রোফাইলের ওজন ট্যাব |
| `AnimalMilk` | `farm_animal_forms.dart` → `FarmAnimalMilkPage` |
| `AnimalLifeEnd` | `farm_animal_forms.dart` → `FarmAnimalLifeEndPage` |
| `AnimalRation` | `farm_feed.dart` → `FarmAnimalRationPage` |
| `ShoppingList` | `farm_feed.dart` → `FarmShoppingListPage` |
| `SectionFormula` | `farm_feed.dart` → `FarmSectionFormulaPage` |
| `FeedStock` | `farm_feed.dart` → `FarmFeedStockPage` |
| `RationCoverage` | `farm_feed.dart` → `FarmRationCoveragePage` |
| `DewormPlan`, `DewormBuy`, `RecordDeworm` | `farm_health.dart` → `FarmDewormPlanPage`, `FarmDewormBuyPage`, `FarmRecordDewormPage` |
| `VaccinePlan`, `RecordVaccine` | `farm_health.dart` → `FarmVaccinePlanPage`, `FarmRecordVaccinePage` |
| `NewAnimalCare` | `farm_health.dart` → `FarmNewAnimalCarePage` (নতুন রুট) |
| `GroupDose` | `farm_health.dart` → `FarmGroupDosePage` |
| `AddAnimal1`–`AddAnimal5`, `AddAnimalBulk` | `farm_add_animal.dart` → `FarmAddAnimalWizard`, `FarmAddAnimalBulkPage` |
| `DailyUpdate` | `farm_pages.dart` → `FarmDailyUpdatePage` |
| `Ledger` | `farm_pages.dart` → `FarmLedgerPage` |
| `Feeding` | `farm_pages.dart` → `FarmFeedingPage` |
| `Health` | `farm_pages.dart` → `FarmHealthPage` |
| `Members` | `farm_pages.dart` → `FarmMembersPage` |
| `Approvals` | `farm_pages.dart` → `FarmApprovalsPage` |
| `Sheds`, `Tasks`, `DayClose`, `SectionMilk`, `Payroll`, `Reports`, `FarmSettings` | `farm_ops_pages.dart` (আর্কাইভ সহ) |
| শেয়ার্ড ভিজ্যুয়াল ভাষা | `farm_ui.dart` (`FarmPalette`, `FarmCard`, `FarmChip`, `FarmStat`, `FarmAsync`, `FarmStepBar`, `FarmBarChart`, স্টেট) |
| ডেটা স্তর | `farm_data.dart` (`FarmDataSource` / `LiveFarmDataSource` / `FarmJson`) |
| প্রিভিউ + ফিক্সচার | `lib/dev/farm_preview_main.dart`, `lib/dev/farm_fixtures.dart` |

## ৩. সিদ্ধান্ত

1. **`part of '../../main.dart'`** — রিপোর বিদ্যমান কনভেনশন; নতুন ফাইলগুলো `main.dart`-এ পার্ট হিসেবে রেজিস্টার করা হয়েছে।
2. **ডেটা স্তর আলাদা** — পাতাগুলো HTTP জানে না; `FarmDataSource` অ্যাবস্ট্রাক্ট, লাইভ ও ফিক্সচার দুটি বাস্তবায়ন।
3. **ড্রয়ার ও ডান-প্যানেল `showGeneralDialog`** দিয়ে স্লাইড-ওভার — বিদ্যমান `_NavigationDrawer` অপরিবর্তিত থাকে।
4. **অ্যাপ কিছু হিসাব করে না** — খরচ, ওজন-আনুমান, তারিখ, শতাংশ, শতকরা সব সার্ভার থেকে আসে; না এলে `—` বা "যাচাই বাকি"।
5. **কোনো সংখ্যা বানানো হয়নি** — ফিক্সচারের সব সংখ্যা `lib/dev/`-এ, প্রোডাকশন কোডে শূন্য।
6. **মুছোয়া হয় না** — প্রাণী/সদস্য নিষ্ক্রিয় বা আর্কাইভ হয়; ভুল রেকর্ডে "ভুল ছিল" চিহ্ন।
7. **নতুন প্যাকেজ নেই** — ড্রাফট `SharedPreferences`-এ (`farm.onboarding.draft`)।
8. **ফিড নিশ্চিতকরণ** বিদ্যমান `POST /feed/store/use-today`-এ যায় (আলাদা `POST /feed/today` বানানো হয়নি)।
9. **অ্যাডমিন কিছু যোগ করা হয়নি** — প্রয়োজনীয় নীতিমালা প্যানেল আগেই ছিল; বাড়তি কিছু বানালে সেটা অব্যবহৃত কোড হতো।

## ৪. যাচাই

| যাচাই | ফল |
| --- | --- |
| `flutter analyze` (app-user) | **No issues found!** |
| `flutter test` (app-user) | **১৬০০টি টেস্ট, সব পাশ** (নতুন ২২টি ফার্ম টেস্ট সহ) |
| `npx tsc --noEmit` (backend) | পরিষ্কার |
| `npx vitest run src/modules/care-plan/new-animal.care.test.ts` | ৭/৭ পাশ |
| এমুলেটর স্ক্রিনশট | `farm/screenshots/` — ৯টি সেকশন, ৫২টি ছবি (`00-system-map` … `08-farm-ops`) |

## ৫. কোথায় আটকে ছিলাম, কীভাবে কাটল

1. **`flutter test` ঝুলে যাওয়া** — ফিক্সচারের `Future.delayed` ফেক-অ্যাসিঙ্কে কখনো শেষ হয় না। ঠিক: ফিক্সচারে কোনো কৃত্রিম বিলম্ব নেই।
2. **`CrossAxisAlignment.stretch` সীমাহীন উচ্চতায়** — `Row`-এর ভেতরে `Expanded` কার্ড infinit height পাচ্ছিল। ঠিক: `IntrinsicHeight` দিয়ে মুড়ে দেওয়া (দুই জায়গায়)।
3. **"No Material widget found"** — `FarmCard`-এর ভেতরের `InkWell`-এর Material পূর্বসূরি ছিল না। ঠিক: `FarmCard` নিজেই Material-এ মুড়ল; বেল-ব্যাজ আলাদা ছোট উইজেট হলো (৪৮×৪৮ বাক্সে এরর-কার্ড ধরছিল না)।
4. **PowerShell দিয়ে বাংলা লেখা ফাইল নষ্ট করে দেয়** — একবার `farm_shell.dart` ডাবল-এনকোড হয়েছিল; বাইট-লেভেলে ফিরিয়ে আনা হয়েছে। এখন বাংলা লেখা শুধু `edit`/`write` টুল দিয়ে।
5. **`test/widget_test.dart`** — খামার ট্যাব এখন লগইন-প্রম্পট দেখায় (আগে পুরোনো পেজ), তাই প্রত্যাশা আপডেট করা হয়েছে।
6. **স্ক্রিনশট রিভিউতে চারটি লেআউট ত্রুটি** — স্পেসিস কোড কাঁচা দেখানো (`CATTLE`), অর্ধেক-প্রস্থে `FarmKeyValue`-র লেবেল-কলামে চাপা পড়া, রেশন কার্ডে দুই সংখ্যা একসাথে ভাঙা, ওজন ট্যাবে "৩০০ গ্রা" ভাঙা। সমাধান: `_speciesLabel`, `FarmKeyValue`-তে ২৪০px-এর নিচে লেবেল-উপরে বিন্যাস, `_FarmRationFigure`, `_FarmWeightMetric`।

## ৬. ব্যবহারকারীকে যা করতে হবে

1. **মাইগ্রেশন** — নতুন Prisma মাইগ্রেশন নেই (কোনো স্কিমা বদলানো হয়নি), তাই কিছু চালানো লাগবে না।
2. **ব্যাকএন্ড ডিপ্লয়** — `pranidoctor-backend` পুনরায় বিল্ড ও ডিপ্লয় করলেই `/api/mobile/care-plan/new-animal` চালু হবে।
3. **ডাক্তার-যাচাই** — কৃমিনাশকের অপেক্ষার দিন, টিকার ফাঁক, ডোজ, প্রত্যাহার-সময় ও গর্ভাবস্থার নিয়ম অ্যাডমিন প্যানেল/ডাক্তারের ডেটা থেকে আসে; সেগুলো ডাক্তার যাচাই করলে তবেই কার্যকর।
4. **অ্যাডমিন প্যানেল** — `/admin/care-plan/new-animal-policy`-এ খামারের নিয়ম একবার দেখে নিন।
5. **প্রিভিউ** — `flutter run -t lib/dev/farm_preview_main.dart` চালালে সব স্ক্রিন ফিক্সচার-ডেটায় দেখা যায়।
