# খামার — অডিট ও পরিকল্পনা (২০২৬-১২-২৩)

## ১. বর্তমান অবস্থা (অডিট)

### ১.১ ব্যাকএন্ড যা ইতিমধ্যে আছে
| Domain | রুট / সার্ভিস | অবস্থা |
|---|---|---|
| Site + sections | `GET/PUT /site`, `POST /site/sections`, `GET/POST /farms`, `GET /farms/:id` | আছে |
| Farm ops | `GET /farm-ops/my-farms`, `/farms/:id/{dashboard,alerts,summary,animals,tasks,daily,requests,ledger,day-close,sheds,payroll,members,profile,care-schedule,rations}` | আছে |
| Animal profile | `/farm-ops/farms/:id/animals/:animalId/{profile,stage,stage-history,reproduction,sex}` | আছে |
| Weight | `/animals/:id/weight`, `/animals/:id/weight/preview`, `/animals/:id/measurements` | আছে |
| Milk | `/milk`, `/milk/summary`, `/milk/charts` | আছে |
| Finance | `/finance/{income,expenses,profit,charts,reports}` | আছে |
| Feed | `/feed/{farm-list,store,section-formula,shopping,today,analyze,rations,plan,ingredients}` | আছে |
| Deworm / vaccine | `/deworming/*`, `/vaccination/*`, `/care/attention` | আছে |
| New-animal policy | `modules/care-plan/new-animal.rules.ts` + admin `new-animal-policy` | আছে (মোবাইল কনট্র্যাক্ট নেই) |
| Approvals | `/farm-ops/farms/:id/requests` + `decide` | আছে |
| Movement/sale/death | `PATCH /animals/:id`, `/movement-history`, `stage confirm` | আছে |

### ১.২ অ্যাপে যা আছে
`lib/features/farms/` — `FarmPlanningHome`, `FarmSectionScreen`, `FarmOperationScreen` (dashboard, tasks, daily, ledger, sheds, members, day-close), `FeedManagementScreen`, `FarmAllCareScheduleScreen`; `lib/features/animals/animal_profile.dart`; `lib/features/ration/` সম্পূর্ণ উইজার্ড।

### ১.৩ বোর্ড-ভিত্তিক ফাঁক
| বোর্ড | আছে? | কাজ |
|---|---|---|
| Reg1–Reg6 | নেই | নতুন ৫ ধাপের উইজার্ড + ড্রাফট |
| Home / Drawer / RightPanel / Sections | আংশিক (সেকশন ড্যাশবোর্ড আছে, ডিজাইনের হোম নেই) | নতুন খামার শেল |
| AnimalList, DailyUpdate, Ledger, Feeding, Health, Members, Approvals | আংশিক | ডিজাইন অনুযায়ী নতুন পাতা |
| AnimalProfile + ৭ ট্যাব | প্রোফাইল আছে, ট্যাব নেই | ৮ ট্যাব |
| AnimalRation, ShoppingList, SectionFormula, FeedStock, RationCoverage | আংশিক | রেশন ইঞ্জিন পুনর্ব্যবহার |
| DewormPlan/Buy/Record, VaccinePlan/Record, NewAnimalCare, GroupDose | নেই | নতুন |
| AddAnimal1–5, Bulk | নেই (booking/add_animal_flow আলাদা) | নতুন |
| Sheds, Tasks, DayClose, SectionMilk, Payroll, Reports, FarmSettings | আংশিক | নতুন/পুনর্লিখন |

## ২. সিদ্ধান্ত (Decisions)
1. **নতুন মডিউল** `lib/features/farm/` — `part of '../../main.dart'` (প্রজেক্টের প্রচলিত রীতি)। পুরোনো `_NavigationDrawer` অক্ষত।
2. **ডেটা-স্তর:** `FarmDataSource` ইন্টারফেস; `LiveFarmDataSource` (AuthApi.planningRequest, defensive JSON) + `FixtureFarmDataSource` (প্রিভিউ/টেস্ট)। পাতা সরাসরি HTTP জানে না।
3. **অ্যাপ কোনো হিসাব করে না** — সব সংখ্যা সার্ভার-উত্তর থেকে; না থাকলে `—` ও "যাচাই বাকি"।
4. **ওজন ছাড়া রেশন নেই** — সার্ভার নিয়মই মানা হয়, ক্লায়েন্ট ব্যাখ্যা দেখায়।
5. **কৃমি আগে, টিকা পরে** — নিয়ম `care-plan/new-animal-policy` থেকে; ডিফল্ট ৩/৪ দিন।
6. **রেশন উইজার্ড নকল নয়** — খামারের রেশন পাতা `RationWizardPage`-এ লিংক করে (callback)।
7. **ভূমিকা:** OWNER সব; MANAGER আর্থিক কেবল `financeVisible` হলে; WORKER আজকের আপডেট ও কাজ। মেনু সার্ভারের `role` থেকেই।
8. **আর্কাইভ, মোছা নয়** — বিক্রি/মৃত্যু/স্থানান্তর ও বিভাগ আর্কাইভ; UI-তে "ভুল ছিল" চিহ্ন।
9. **ড্রাফট** — নিবন্ধন উইজার্ড প্রতিটি ধাপে লোকাল `SharedPreferences` ড্রাফট (কোনো নতুন প্যাকেজ নয়) + সার্ভারে চালু হলে মুছে যায়।
10. **অ্যাডমিন** — নতুন নিয়ম (new-animal-policy) আগেই আছে; শুধু খামার-অনবোর্ডিং ড্রাফট ও সাপোর্ট ভিউ দরকার হলে যোগ।

## ৩. ব্যাকএন্ড ডেল্টা (প্রয়োজনীয়)
- `GET/PUT /api/mobile/site/onboarding-draft` — নিবন্ধন ড্রাফট (উইজার্ড মাঝপথে বন্ধ হলে ফিরে পাওয়া)।
- `GET /api/mobile/care-plan/new-animal` — মোবাইল-মুখী নিয়ম (ডিফল্ট + সীমা)।
- `POST /api/mobile/farm-ops/farms/:id/sections/:sectionId/archive` — বিভাগ আর্কাইভ (মোছা নয়)।

## ৪. ধাপ
A নিবন্ধন → B শেল/ড্রয়ার/ডান প্যানেল/বিভাগ তুলনা → C প্রধান ৭ পাতা → D প্রাণী প্রোফাইল ৮ ট্যাব → E রেশন/খাদ্য ৫ → F কৃমি/টিকা ৭ → G নতুন প্রাণী ৬ → H পরিচালনা ৭ → I অ্যাডমিন।
