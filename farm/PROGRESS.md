# খামার — অগ্রগতি (PROGRESS)

## A. নিবন্ধন ও খামার চালু (Reg1–6)
- [x] `FarmRegistrationWizard` — ৫ ধাপ (তথ্য → বিভাগ → প্রাণী → কর্মী → প্রথম কাজ) + স্বাগত স্ক্রিন
- [x] লোকাল ড্রাফট (`SharedPreferences`, `farm.onboarding.draft`) — মাঝপথে বের হলে ফিরে পাওয়া যায়
- [x] site/tachname → `PUT /site`, বিভাগ → `POST /site/sections`, প্রাণী → `POST /animals`, সদস্য → `POST /farm-ops/farms/:id/members`
- [x] "পরে করব" / "এখন নয়" পথ

## B. খামার শেল
- [x] `FarmHomeShell` — হেডার (মেনু, ফার্ম নাম, সতর্কতা-বেল)
- [x] `FarmDrawerPanel` — গ্রুপ করা মেনু (পর্যবেক্ষণ, প্রাণী ও দল, স্বাস্থ্য, খাদ্য, উৎপাদন, আর্থিক, দল ও নিয়ন্ত্রণ, সেটিংস), ভূমিকা-ভিত্তিক লুকানো
- [x] `FarmRightPanel` — সতর্কতা / অনুমোদন / কাজ ট্যাব
- [x] বিভাগ-সুইচার (চিপ), `FarmSectionsPage` তুলনা
- [x] বিদ্যমান `_NavigationDrawer` অপরিবর্তিত (ফার্ম-ড্রয়ার আলাদা কম্পোনেন্ট)

## C. প্রধান পাতা
- [x] Home, AnimalList, DailyUpdate, Ledger, Feeding, Health, Members, Approvals
- [x] DailyUpdate-এ ইন্টারনেট-কিউ বার্তা (সার্ভার-সিঙ্ক নিয়ম)

## D. প্রাণী প্রোফাইল
- [x] `FarmAnimalProfilePage` — ৮ ট্যাব: সারাংশ, রেশন, স্বাস্থ্য, ওজন, প্রজনন, দুধ, আর্থিক, নথি
- [x] `FarmWeightEntryPage`, `FarmAnimalMilkPage`, `FarmAnimalLifeEndPage`, `FarmAnimalTimelinePage`

## E. রেশন ও খাদ্য
- [x] `FarmAnimalRationPage` (সকাল/দুপুর/বিকাল), `FarmShoppingListPage` ("দোকানে নেই" → বিকল্প), `FarmSectionFormulaPage`, `FarmFeedStockPage`, `FarmRationCoveragePage`

## F. কৃমিনাশক ও টিকা
- [x] `FarmDewormPlanPage`, `FarmDewormBuyPage`, `FarmRecordDewormPage`
- [x] `FarmVaccinePlanPage`, `FarmRecordVaccinePage`
- [x] `FarmNewAnimalCarePage` — নতুন ব্যাকএন্ড রুট `GET /api/mobile/care-plan/new-animal`
- [x] `FarmGroupDosePage` — গর্ভবতী/বাছুর স্বয়ংক্রিয় বাদ + কারণ

## G. নতুন প্রাণী
- [x] `FarmAddAnimalWizard` (১–৫ ধাপ), `FarmAddAnimalBulkPage`
- [x] কর্মী → অনুমোদনের কিউ, মালিক → সরাসরি; "জানি না" সর্বত্র গ্রহণযোগ্য

## H. পরিচালনা
- [x] Sheds, Tasks, DayClose, SectionMilk, Payroll, Reports, FarmSettings, Archive

## ব্যাকএন্ড
- [x] `modules/care-plan/new-animal.care.ts` (pure builder) + ৭টি ইউনিট টেস্ট
- [x] `modules/care-plan/new-animal.care.service.ts`
- [x] `modules/auth/compat/care-plan-mobile.adapter.ts`
- [x] `legacy/web/routes/mobile/care-plan/new-animal/route.ts`
- [x] `tsc --noEmit` সবুজ

## অ্যাপ যাচাই
- [x] `flutter analyze` — ০ ইস্যু
- [x] `flutter test` — ১৬০০টি টেস্ট, সব পাশ
- [x] `test/farm/farm_screens_test.dart` — ডিফল্ট/খালি/ত্রুটি/ভূমিকা-ভেদ

## স্ক্রিনশট (`farm/screenshots/`, Pixel 9 এমুলেটর, ১০৮০×২৪২৪)
- [x] `00-system-map/00-SceneIndex.png` — প্রিভিউ সিন-ইনডেক্স
- [x] `01-registration/` — Reg1Welcome → Reg2Info → Reg3Sections → Reg4Animals → Reg5Team → Reg6Done
- [x] `02-farm-home-drawer/` — Home, Drawer, RightPanel, Sections
- [x] `03-main-pages/` — AnimalList, DailyUpdate, Ledger, Feeding, Health, Members, Approvals
- [x] `04-animal-profile/` — AnimalProfile, AnimalTimeline, AnimalMilk, WeightEntry, AnimalLifeEnd, AnimalWeightTab, AnimalReproTab
- [x] `05-ration-feed/` — AnimalRation, ShoppingList, SectionFormula, FeedStock, RationCoverage
- [x] `06-deworm-vaccine/` — DewormPlan, DewormBuy, RecordDeworm, VaccinePlan, RecordVaccine, NewAnimalCare, GroupDose
- [x] `07-add-animal/` — AddAnimal1–5, AddAnimalBulk
- [x] `08-farm-ops/` — Sheds, Tasks, DayClose, SectionMilk, Payroll, Reports, FarmSettings, Archive

## ভিজুয়াল রিভিউতে পাওয়া ও সারানো ত্রুটি
- [x] স্পেসিস কোড `CATTLE` স্ক্রিনে কাঁচা দেখাচ্ছিল → `_speciesLabel` (গরু/ছাগল/মুরগি/হাঁস)
- [x] `FarmKeyValue` অর্ধেক প্রস্থে লেবেল-কলামে চাপা পড়ে শব্দ ভাঙছিল → ২৪০px-এর নিচে লেবেল উপরে (রেসপন্সিভ), ছয়টি জায়গা একসাথে ঠিক
- [x] রেশন কার্ডে খরচ/লক্ষ্য পাশাপাশি ভাঙছিল → `_FarmRationFigure` (বড় সংখ্যা + ছোট ক্যাপশন)
- [x] ওজন ট্যাবে "৩০০ গ্রা" ভাঙছিল → দুইটি ছোট মেট্রিক কার্ড (`_FarmWeightMetric`)
- [x] ফর্মুলা সারাংশ কার্ডে তিনটি সংখ্যা একসাথে ঠাসাঠাসি → ভ্যালু-উপরে-লেবেল বিন্যাস

## বাকি (BLOCKED.md দেখুন)
- লাইভ ডেটা ছাড়া কিছু ফিল্ড সার্ভার থেকে আসেনি; অ্যাপ `—` দেখায়
