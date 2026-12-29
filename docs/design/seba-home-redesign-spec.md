# সেবা হোম পেজ রিডিজাইন — স্পেসিফিকেশন (2026-12-26)

এই স্পেসিফিকেশন Claude Artifacts Design ক্যানভাসে বানানো মকআপ অনুযায়ী লেখা।
মকআপ দেখতে: https://claude.ai/artifact/WMrHYYNZ4oNWnbn5BAt721

## লক্ষ্য

`app-user/lib/features/home/...` এর সেবা (Seba) হোম পেজ রিডিজাইন করতে হবে। নিচের তিনটি অংশ বাস্তবায়ন করতে হবে:

1. সেবা হোম পেজে "আপনার প্রাণী বেছে নিন" সেকশন — প্রাণীর ছবিতে ট্যাপ করলে সেই প্রাণীর চিকিৎসা দেন এমন ডাক্তারদের তালিকা দেখাবে (প্রতি ডাক্তারের অনলাইন পরামর্শ ও বাড়িতে ভিজিটের আলাদা আলাদা দাম সহ)।
2. ওই একই সেকশনের ঠিক নিচে, একই পেজে (আলাদা পেজ না বানিয়ে) — পোষা পাখির ২৫টি জাতের ছবি ইনলাইন গ্রিডে, ৩টা করে এক লাইনে, স্ক্রলেবল কন্টেইনারে দেখাতে হবে। একটি জাতে ট্যাপ করলেও একই ডাক্তার-তালিকা পেজে যাবে (ওই নির্দিষ্ট জাতের bookingSpecies ফিল্টার দিয়ে)।
3. ডাক্তারদের তালিকার কার্ড রিডিজাইন — ছবি উপরে গোল (round) আকারে, কেন্দ্রে; তার নিচে নাম, বিশেষত্ব, স্ট্যাটাস ট্যাগ (এখন আছেন / দূরত্ব / রেটিং), এরপর সার্ভিস বাটন/আইকন ও দাম — সব কেন্দ্রবিন্দু করে, কার্ড আগের চেয়ে ছোট/কমপ্যাক্ট।
4. সাধারণ ডাক্তারদের তালিকায় (species filter ছাড়া): "এখন আছেন" (অনলাইন) এবং কাছাকাছি (nearby) ডাক্তারদের প্রথমে দেখাতে হবে — ব্যাকএন্ড sort order ঠিক করতে হবে।

## ১. "আপনার প্রাণী বেছে নিন" — সম্পূর্ণ, সঠিক species তালিকা

ব্যাকএন্ডের `DoctorDiscoveryAnimal` টেবিল (migration `20261222100000_doctor_discovery_animals`) অনুযায়ী বাস্তব তালিকা এই ১০টি (buffalo/মহিষ ও sheep/ভেড়া ডিসকভারি ক্যাটালগে নেই, বাদ দিতে হবে):

| code | bookingSpecies | label (bn) | photo asset |
|---|---|---|---|
| COW | cow | গরু | assets/images/animals/category_cow_photo.webp |
| GOAT | goat | ছাগল | assets/images/animals/category_goat_photo.webp |
| CHICKEN | hen | মুরগি | assets/images/animals/category_chicken_photo.webp |
| DUCK | duck | হাঁস | assets/images/animals/category_duck_photo.webp |
| DOG | dog | কুকুর | assets/images/animals/category_dog_photo.webp |
| CAT | cat | বিড়াল | assets/images/animals/category_cat_photo.webp |
| RABBIT | rabbit | খরগোশ | assets/images/animals/category_rabbit_photo.webp |
| PET_BIRD | bird | পোষা পাখি | assets/images/animals/category_bird_photo.webp |
| REPTILE | reptile | সরীসৃপ | assets/images/animals/category_reptile_photo.webp |
| OTHER_PET | other_pet | অন্যান্য | assets/images/animals/category_other_pet_photo.webp |

ডেটা সোর্স: `GET /api/telemed/instant/species` (ইতিমধ্যে আছে, `listDoctorDiscoveryAnimals()` থেকে) — এটাই ব্যবহার করতে হবে, হার্ডকোড করা যাবে না।

UI: ৫ কলামের গ্রিড, প্রতিটি ছবি গোল (circular), ৫৮px, নিচে লেবেল। ট্যাপ করলে ডাক্তার-তালিকা পেজে যাবে ওই bookingSpecies ফিল্টার দিয়ে।

## ২. পোষা পাখির ২৫টি জাত — একই পেজে ইনলাইন, আলাদা পেজ না

**গুরুত্বপূর্ণ**: এটা আলাদা স্ক্রিন/রাউট বানানো যাবে না। "আপনার প্রাণী বেছে নিন" সেকশনের ঠিক নিচে, একই পেজে একটা নতুন কার্ড/সেকশন থাকবে:

- শিরোনাম: "পোষা পাখির জাত" + সাবটেক্সট "২৫টি জাত আছে · স্ক্রল করে দেখুন"
- ৩ কলামের গ্রিড (৩টা ছবি এক লাইনে), প্রতিটি ছবি গোল ৬০px + নিচে নাম
- পুরো গ্রিডটা একটা স্ক্রলেবল কন্টেইনারে (Flutter-এ: ফিক্সড height-এর `SizedBox` + `GridView` with `shrinkWrap` অথবা একটা height-capped `SingleChildScrollView`/nested scroll), যাতে পুরো হোম পেজ অতিরিক্ত লম্বা না হয়ে যায়
- ডেটা সোর্স: `bird-species.catalog.ts`-এর `BIRD_SPECIES` (বা backend `/api/telemed/instant/species` রেসপন্সে `PET_BIRD` এন্ট্রির `children` অ্যারে, যেটাতে ইতিমধ্যে এই ২৫টা আছে) — হার্ডকোড না করে ওখান থেকেই আনতে হবে।
- প্রতিটা জাতের ছবি: `assets/images/animals/bird_<code>_photo.webp` (এই অ্যাসেটগুলো প্রতিটা জাতের জন্য ইতিমধ্যে বাস্তবে আছে — কোনো নতুন ছবি লাগবে না)
- ২৫টি কোড (ক্রমানুসারে): budgerigar, cockatiel, ringneck, alexandrine, blue_gold_macaw, scarlet_macaw, green_wing_macaw, hyacinth_macaw, african_grey, peach_lovebird, fischer_lovebird, sun_conure, green_cheek_conure, sulphur_cockatoo, blue_fronted_amazon, rainbow_lorikeet, eastern_rosella, common_myna, hill_myna, rock_pigeon, zebra_finch, gouldian_finch, society_finch, java_sparrow, canary
- একটা জাতে ট্যাপ করলে ওই নির্দিষ্ট জাতের bookingSpecies (যেমন `budgerigar`) দিয়ে ডাক্তার-তালিকা পেজে যাবে, ঠিক যেভাবে উপরের ১০টা মূল প্রাণীর ক্ষেত্রে যায়।

## ৩. ডাক্তার কার্ড রিডিজাইন (সব ডাক্তার-তালিকা স্ক্রিনে প্রযোজ্য: সাধারণ তালিকা ও প্রাণী-ফিল্টার করা তালিকা দুটোতেই)

আগের লেআউট ছিল: বাম পাশে বর্গাকার আইকন/ছবি, ডান পাশে নাম+টেক্সট (পাশাপাশি/হরাইজন্টাল)।

নতুন লেআউট (vertical, centered, compact):
1. উপরে — ডাক্তারের ছবি/অ্যাভাটার, গোল (round), কেন্দ্রে, ছোট সাইজ (~56px)
2. তার নিচে — নাম + ভেরিফাইড ব্যাজ (কেন্দ্রে)
3. তার নিচে — বিশেষত্ব/ডিগ্রি টেক্সট (কেন্দ্রে, ছোট/মিউটেড কালার)
4. তার নিচে — স্ট্যাটাস ট্যাগ সারি (কেন্দ্রে): "এখন আছেন" (অনলাইন হলে, সবুজ ডট সহ), দূরত্ব (কাছাকাছি হলে), রেটিং, অভিজ্ঞতা — যেগুলো প্রযোজ্য
5. ডিভাইডার লাইন
6. সবশেষে নিচে — সার্ভিস আইকন/বাটন সারি (ভিডিও কল, বাড়িতে ভিজিট, জরুরি ইত্যাদি) ও ডান পাশে ফি/দাম

কার্ডের padding আগের চেয়ে কম (১৪px বনাম ১৬px), avatar ছোট (৫৬px বনাম ৫২-৬৪px বর্গাকার), এবং পুরো কার্ড আগের চেয়ে কম উচ্চতার হবে।

"প্রাণী বেছে নেওয়ার পর" ডাক্তার-তালিকা পেজে প্রতিটা কার্ডে প্রাণী-নির্দিষ্ট দাম (অনলাইন পরামর্শ / বাড়িতে ভিজিট, ভিন্ন ভিন্ন দাম) দেখাতে হবে — এই ডেটা `GET /api/telemed/doctors/:id/animal-services` (আজকের আগের কাজে যোগ করা endpoint) থেকে আসবে। যে ডাক্তার এই মুহূর্তে অনলাইনে আছেন, তার কার্ডে অবশ্যই "এখন আছেন" ট্যাগ দেখাতে হবে (অনলাইন স্ট্যাটাস, যেটা realtime presence ডেটা থেকে আসে)।

## ৪. সাধারণ ডাক্তার-তালিকা সর্ট অর্ডার (ব্যাকএন্ড)

`pranidoctor-backend/src/modules/telemed/appointments/appointments.routes.ts`-এ doctor directory list endpoint বর্তমানে শুধু `orderBy: [{ createdAt: 'desc' }, { id: 'desc' }]` দিয়ে সর্ট করে — এটা ঠিক করতে হবে, যাতে:
1. প্রথমে যারা এখন অনলাইনে আছেন (realtime presence অনুযায়ী)
2. তারপর যারা কাছাকাছি (ব্যবহারকারীর লোকেশনের কাছে, distance অনুযায়ী)
3. তারপর বাকিরা (আগের মতো createdAt desc)

এভাবে priority/স্কোর দিয়ে সর্ট করতে হবে। এই রিপোতে আগে থেকেই আরেকটা সর্ট-লজিক আছে `pranidoctor-backend/src/modules/service-flow/doctor-discovery.service.ts`-এ (emergency discovery scoring) — সেখান থেকে অনলাইন+দূরত্বের স্কোরিং লজিক রেফারেন্স হিসেবে দেখা যেতে পারে, কিন্তু appointments.routes.ts-এর directory list endpoint-এ আলাদাভাবে বসাতে হবে (এটা আলাদা কোড পাথ)।

## যা পরিবর্তন করা যাবে না

- বাকি সব existing ফাংশনালিটি (video calling, prescription, emergency online consult, farm/pet animal management সেকশন) অক্ষত রাখতে হবে
- মকআপে ব্যবহৃত Google Fonts/web-only স্টাইল Flutter-এ প্রযোজ্য না — শুধু লেআউট/কম্পোজিশন/ইনফরমেশন-আর্কিটেকচার অনুসরণ করতে হবে, app-এর বিদ্যমান থিম/টাইপোগ্রাফি/কালার স্কিম বজায় রেখে

## বাস্তবায়ন নির্দেশনা (CLI-এর জন্য)

- উপরের ৪টা ধাপ একটার পর একটা, নন-স্টপভাবে করতে হবে — কোনো ধাপের মাঝে থেমে অনুমতি চাওয়া যাবে না, নিজে থেকে যুক্তিসঙ্গত সিদ্ধান্ত নিয়ে এগিয়ে যেতে হবে।
- যাচাইয়ের জন্য ফ্লাটার এমুলেটর/ডিভাইসে অ্যাপ চালিয়ে বা হট-রিলোড করে ভিজুয়ালি চেক করার দরকার নেই — এটা মালিক নিজে ফোনে/এমুলেটরে চোখে দেখে যাচাই করবেন। পরিবর্তে স্ট্যাটিক যাচাই করতে হবে: `flutter analyze` (compile/lint এরর ধরতে), এবং থাকলে সংশ্লিষ্ট ইউনিট টেস্ট (`flutter test`), এবং ব্যাকএন্ড অংশের জন্য TypeScript build/typecheck (`tsc --noEmit` বা প্রজেক্টের existing build স্ক্রিপ্ট)। কোনোভাবেই অ্যাপ রান/এমুলেটর লঞ্চ করা যাবে না।
- প্রতিটা ধাপ শেষ হলে এক লাইনে জানাতে হবে কোন ফাইল বদলেছে, তারপর সাথে সাথেই পরের ধাপে চলে যেতে হবে।
- সব কয়টা ধাপ শেষ হলে একটা ফাইনাল রিপোর্ট দিতে হবে: কী কী ফাইল বদলেছে, কোন কোন স্ট্যাটিক চেক পাস করেছে, এবং মালিকের ম্যানুয়ালি কী কী যাচাই করা উচিত তার একটা ছোট চেকলিস্ট।
