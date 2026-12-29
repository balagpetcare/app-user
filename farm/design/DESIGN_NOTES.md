# খামার — নিবন্ধন ও ড্যাশবোর্ড ডিজাইন (অনুমোদনের অপেক্ষায়)

Canvas: https://claude.ai/artifact/7eEcxDYkKnsh77NYDgcBeq
এই ফোল্ডারের `.dc.html` = এক-একটি বোর্ড। `canvas.json` = বোর্ড বিন্যাস।

## বোর্ড
- Main: সিস্টেম মানচিত্র (৮ মডিউল গ্রুপ)
- Reg1–Reg6: নিবন্ধন (স্বাগত, তথ্য, বিভাগ, প্রাণী, কর্মী, সম্পন্ন)
- Home: খামার হোম ড্যাশবোর্ড | Drawer: বাম ড্রয়ার | RightPanel: ডান প্যানেল | Sections: সব বিভাগ
- AnimalList, DailyUpdate, Ledger, Feeding, Health, Members, Approvals

## টোকেন
primary #0B6B57, light #D8F3E8, accent #F2A93B, ink #17211D, muted #5D6B65, bg #F6F8F6, border #E3E9E5, warn #8A5A00/#FFF1D6, error #B3261E/#FBE4E2, info #245B9E/#E6EEF8. কার্ড radius 12, বাটন ≥48, Noto Sans Bengali।

## নিয়ম
- সব সংখ্যা/নাম নমুনা; অ্যাপ হিসাব করে না, সার্ভার দেয়।
- এক অ্যাকাউন্টে একটি খামার (site), একাধিক বিভাগ। মেনু ভূমিকা অনুযায়ী (মালিক/ম্যানেজার/কর্মী); আর্থিক ও রেশন মালিক-কেন্দ্রিক।

## দ্বিতীয় ধাপ (২০২৬-১২-২৩) — ৩৩টি বোর্ড যোগ
- প্রাণীর প্রোফাইল: AnimalProfile (সারাংশ+ট্যাব), AnimalInfo, AnimalWeight, WeightEntry, AnimalRepro, AnimalMilk, AnimalTimeline, AnimalLifeEnd
- রেশন ও খাদ্য: AnimalRation (সকাল/দুপুর/বিকাল), ShoppingList (কী কিনতে হবে), SectionFormula, FeedStock, RationCoverage. রেশন তৈরির উইজার্ড আলাদা ডিজাইনে: app-user/ration/design
- কৃমি ও টিকা: DewormPlan, DewormBuy (দোকানে নেই), RecordDeworm, VaccinePlan (কোর্স/বুস্টার), RecordVaccine, NewAnimalCare (আগে কৃমি পরে টিকা), GroupDose
- নতুন প্রাণী: AddAnimal1–5 (পদ্ধতি, তথ্য, ওজন, স্বাস্থ্য ইতিহাস, যাচাই), AddAnimalBulk
- পরিচালনা: Sheds, Tasks, DayClose, SectionMilk, Payroll, Reports, FarmSettings

## নিয়ম (ক্লিনিক্যাল)
সূচি/মাত্রা/প্রত্যাহার সময় সার্ভার দেয়; ডাক্তার-অনুমোদিত না হলে "সাধারণ নির্দেশিকা" চিহ্ন; কোনো ব্র্যান্ডে বিজ্ঞাপন চিহ্ন নেই; ওজন ছাড়া রেশন নয়; মোছা যায় না, শুধু আর্কাইভ/ভুল চিহ্ন।
## এখনও ডিজাইন হয়নি
ডিম/পোলট্রি ব্যাচ, মোটাতাজাকরণ/কোরবানি ট্র্যাকার, ছাগল-ভেড়ার আলাদা প্রোফাইল, অফলাইন সিঙ্ক অবস্থার পাতা, ডাক্তার ভিডিও কল-এর খামার সংযোগ।
