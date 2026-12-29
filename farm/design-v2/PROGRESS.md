# রেশন ও খামার v2 — কাজের খাতা

নির্দেশ: `farm/design-v2/IMPLEMENT.md`। ব্যাকআপ: `farm/backup-before-design-v2.tgz`।

## ধাপ

- [x] ধাপ ০: প্রস্তুতি (PROGRESS.md, backup, baseline analyze/typecheck)
- [x] ধাপ ১: ব্যাকএন্ডের ছোট বাকি কাজ (১–৯)
- [x] ধাপ ২: যৌথ নকশার অংশ `lib/features/pd_ui/pd_ui.dart`
- [x] ধাপ ৩: মেনু ও রেশন কেন্দ্র (পাতা ১, ২)
- [x] ধাপ ৪: প্রাণী (পাতা ৩, ৪, ৫)
- [x] ধাপ ৫: একটি প্রাণীর রেশন (পাতা ৬–১৬)
- [x] ধাপ ৬: দলের রেশন (পাতা ১৭–২৬, ৪০–৪৩)
- [x] ধাপ ৭: রেশন চেকার (পাতা ২৭–৩২)
- [x] ধাপ ৮: ভাণ্ডার (পাতা ৩৩–৩৫)
- [x] ধাপ ৯: ঠিকানা (পাতা ৩৬, ৩৭)
- [x] ধাপ ১০: ভাষা, অবস্থা ও শেষ যাচাই

## ৪৩টি পাতা

- [x] ০১ মেনু (01-menu)
- [x] ০২ রেশন কেন্দ্র (02-ration-hub)
- [x] ০৩ প্রাণীর তালিকা (03-animal-list)
- [x] ০৪ প্রাণীর প্রোফাইল (04-animal-profile)
- [x] ০৫ প্রাণীর কাগজপত্র (05-animal-documents)
- [x] ০৬ রেশন নেই (06-no-ration)
- [x] ০৭ ধাপ ১ প্রাণী (07-step1-animal)
- [x] ০৮ ধাপ ২ ওজন (08-step2-weight)
- [x] ০৯ ওজন মাপা (09-weight-entry)
- [x] ১০ ধাপ ৩ উদ্দেশ্য ও জাত (10-step3-purpose)
- [x] ১১ ধাপ ৪ খাবার (11-step4-feeds)
- [x] ১২ ধাপ ৫ রেশন বাছাই (12-step5-compare)
- [x] ১৩ রেশনের বিবরণ (13-ration-detail)
- [x] ১৪ চালু রেশন (14-active-ration)
- [x] ১৫ লক তথ্য (15-lock-info)
- [x] ১৬ পণ্য (16-product)
- [x] ১৭ দলের তালিকা (17-groups)
- [x] ১৮ দলের সদস্য (18-group-members)
- [x] ১৯ দলে যোগ (19-add-to-group)
- [x] ২০ দল বাছাই (20-choose-group)
- [x] ২১ দলের খাবার (21-group-feeds)
- [x] ২২ দলের পরিমাণ (22-group-amount)
- [x] ২৩ দলের ফল (23-group-result)
- [x] ২৪ প্রতি প্রাণীর হিসাব (24-per-animal)
- [x] ২৫ ওজনের লেখচিত্র (25-weigh-chart)
- [x] ২৬ দলের চালু মিশ্রণ (26-group-active)
- [x] ২৭ চেক শুরু (27-check-start)
- [x] ২৮ চেকের খাবার (28-check-input)
- [x] ২৯ চেক কম (29-check-low)
- [x] ৩০ চেক ঠিক করা (30-check-fix)
- [x] ৩১ চেক সব ঠিক (31-check-ok)
- [x] ৩২ দলের চেক (32-check-group)
- [x] ৩৩ ভাণ্ডার (33-library)
- [x] ৩৪ খাবারের পাতা (34-feed-sheet)
- [x] ৩৫ নিজের খাবার (35-custom-feed)
- [x] ৩৬ ঠিকানা (36-address)
- [x] ৩৭ বিভাগ/জেলা (37-division)
- [ ] ৩৮ অবস্থা (38-states) — নির্দেশিকা
- [ ] ৩৯ ভাষা (39-language) — নির্দেশিকা
- [x] ৪০ দুধের দল (40-dairy-group)
- [x] ৪১ বকনা দল (41-heifer-group)
- [x] ৪২ বাড়ন্ত এঁড়ে দল (42-growing-group)
- [x] ৪৩ বাছুর দল (43-calf-group)

## সিদ্ধান্ত

(এখানে এক লাইনে লেখা হবে)

## আটকে আছে

(এখানে লেখা হবে)

## Baseline (ধাপ ০)

- `flutter analyze --no-pub` (আগে): No issues found!
- `npm run typecheck` (আগে): পরিষ্কার (legacy typecheck-এ shop.catalog.ts-এর ২টি আগের ভুল)
