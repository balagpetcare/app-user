# রেশন API যাচাই

তারিখ ২০২৬-১২-২০। ভিত্তি `pranidoctor-backend/docs/plans/ration/VERIFICATION_REPORT.md` এবং `src/modules/auth/compat/`-এর feed-formulation, section-formula, feed-today ও farm-feed-store adapter। নিচের স্কিমা কোড থেকে, লাইভ যাচাই হয়নি। এমুলেটরে লগইন করা অ্যাপ থেকে প্রাণী, উপাদান, খামারের তালিকা ও ওজন পড়া গেছে। কাঁচা authenticated JSON সংগ্রহ করা হয়নি। হিসাব, সংরক্ষণ ও মজুদে লাইভ লেখার পরীক্ষা করা হয়নি।

## সাধারণ চুক্তি

সাফল্য `{ok:true,data:{...}}`, ত্রুটি `{ok:false,error:{code,message,details?}}`। পথের আগে `/api/mobile`। প্রশ্নচিহ্ন ঐচ্ছিক ফিল্ড বোঝায়।

## ফর্মুলেশন

- GET `/feed/ingredients?regionKey=` → `items[]`-এ `code,nameBn,nameEn,localNamesBn,group,dmPercent,cpPercent,tdnPercent,mainPriceBdtPerKg,priceConfirmedAt`।
- GET `/feed/farm-list` → `codes,custom,prices,own,buy,preferred,limited,unavailable,inferred,updatedAt`।
- PUT একই পথে `{codes,custom?,prices?,own?,buy?,preferred?,limited?,unavailable?}`। POST `/feed/farm-list/add` → অনুরোধ `{codes}`, ফেরত তালিকা ও `updatedAt`।
- Custom ফিল্ড `code,nameBn,kind,dmPercent,cpPercent,tdnPercent?,meMjPerKgDm?,ndfPercent?,caPercent?,pPercent?,priceTkPerKg`। কোডে `CUSTOM_` prefix, kind `COMMERCIAL|OTHER`।
- POST `/feed/rations` → `livestockId,animal,ingredientCodes[]` এবং ঐচ্ছিক `budgetTkPerDay,budgetTkPerMonth,planningDays,supply,preferredCodes,limitedCodes,excludedCodes,customIngredients,availableKgPerDay,requiredMinPercentDm,farmerPrices,regionKey`।
- `animal`-এ `purpose,breedGroup,bodyWeightKg?,ageMonths?,milkKgPerDay?,milkFatPercent?,targetAdgKg?,gestationDay?`। জাত `CROSSBRED|EXOTIC`। উদ্দেশ্য `DAIRY|FATTENING|GROWING|CALF|DRY_PREGNANT|DRY_OPEN|HEIFER`।
- `supply`-এর প্রতি কোডে `ownStockKg?,ownKgPerDay?,ownValueTkPerKg?,canPurchase?,maxPurchaseKgPerMonth?,maxPurchaseKgPerDay?`।
- ফেরত `coefficientVersion,requirement,breakdown,requirementWarnings,rations,prices,unknownCodes,autoAdded,budget,nutrition,pdProducts,advice,weight`। `rations`-এ `rations[],roughageAlternatives,recommended,recommendationReasons,unqualifiedReasonsBn,addedCodes`। প্রতি রেশনে `tier,margin,result,withinBudget,sameAsEconomy,pros,cons,meals,safety,notices,qualified,unmetBn`।
- `result`-এ `status,lines[],totals,purchases,nutrients,shortfalls,roughagePercentDm,caPhosphorus?,warnings`। লাইনে `code,nameBn,nameEn?,klass,dmKg,asFedKg,costTk,marketValueTk,source,percentDm`। totals-এ `dmKg,asFedKg,costTk,marketValueTk,costPerKgDmTk`।
- `safety`-তে `concentratePercentDm,concentrateMaxPercentDm,roughagePercentDm,roughageMinPercentDm,status,blocked,blockReasonsBn`। `advice.kind` হলো `ADD_FEEDS|TARGET_TOO_HIGH`, সঙ্গে `addFeeds,maxMilkKgPerDay?,messageBn`। যোগের পরামর্শে `code,nameBn,klass,priceEstimated`।
- `nutrition` স্তরভিত্তিক। প্রতিটিতে `purpose,labelBn,basisBn,standardsVersion,confirmNoteBn,rows,sources,disclaimerBn`। সারিতে `nutrient,labelBn,unitBn,requiredMin,requiredMax,stdMin,stdIdeal,stdMax,achieved,state,adviceBn,confidence,sourceIds`।
- `pdProducts.fixed[]`-এ `code,nameBn,gramsPerDay,bandBn,kgPerMonth,priceTkPerKg,costTkPerDay,costTkPerMonth,priceEstimated,needsVetReview,caGramsPerDay,pGramsPerDay`। `warnings[]`-এ `code,messageBn`। দাম প্রদর্শনের অনুমতি না থাকলে UI দাম দেখায় না।
- POST `/feed/analyze` → `{livestockId,animal,amounts:[{code,asFedKgPerDay}],includeSuggestions?}`। ফেরত `coefficientVersion,requirement,requirementWarnings,analysis,prices,weight,suggestions,changes`।
- POST `/feed/plan` → রেশন স্কিমা সঙ্গে `tier,emergency?:{reason,noteBn?},qurbani?`। সার্ভার পুনরায় হিসাব করে। POST `/feed/draft` একই plan স্কিমা, ফেরত `savedAt`।
- GET `/feed/plan/:id` (প্রাণীর ID) → `plan,changeover,review,lock,lockReasons`। plan-এ `id,livestockId,selectedTier,recommendedTier,costBdtPerDay,ration,requirement,input,validFrom,status,kind,packageKey,versionNo,source,meta`। GET `/feed/plan/:id/nutrition` → `plan,nutrition,reason`।
- ৫০৩-এ `NO_ACTIVE_REQUIREMENT_SET|REQUIREMENT_SET_INVALID`। ওজনের জন্য `WEIGHT_REQUIRED|WEIGHT_STALE`। ভাণ্ডারে `FARM_LIBRARY_EMPTY|FEED_NOT_IN_LIBRARY|FEED_UNAVAILABLE`। লকে `RATION_LOCKED|EMERGENCY_REASON_NEEDED`। ৪২২-এ ইনপুট যাচাইয়ের নির্দেশ।

## মজুদ ও ওজন

- GET `/feed/store?horizon=` → `today,horizonDays,items,shopping,totals`। PUT `/feed/store/item` → `feedCode,nameBn?,priceTkPerKg?,reorderDays?,bagKg?,isActive?`। ফেরত `feedCode,nameBn,priceTkPerKg,reorderDays,bagKg,isActive,onHandKg`।
- POST `/feed/store/ledger` → `feedCode,nameBn?,kind,qtyKg?,countedKg?,unitPriceTk?,totalTk?,supplier?,note?,date?,idempotencyKey?,farmId?`। kind `OPENING|PURCHASE|USE|WASTE|ADJUST`। ফেরত `id,onHandKg,deltaKg,totalTk` অথবা `id,repeated`।
- GET ledger → `entries[]`-এ `id,feedCode,nameBn,kind,deltaKg,unitPriceTk,totalTk,supplier,note,date,createdAt`। POST `/feed/store/use-today` → `{date?}`, ফেরত `date,recorded,alreadyDone,short,noRation`।
- GET `/animals/:id/weight?purpose=FEED|FATTENING` → `animalId,purpose,current,gain,history,lastTape,rules`। current-এ `status: MISSING|OK|STALE,validDays,kg?,source?,measuredAt?,ageDays?,daysLeft?`।
- POST একই পথে `{method:KNOWN,weightKg,acknowledgeJump?}` অথবা `{method:TAPE,heartGirthCm,bodyLengthCm,weightKg,acknowledgeJump?}`। ফেরত WeightView।

## সেকশন ও আজকের খাবার

এই দফায় UI যোগ করা হয়নি। পরের দফার জন্য কোডের চুক্তি নথিভুক্ত করা হলো।

- GET `/feed/section-formula` query `farmId,group|stage,animalId?,library?,batchKg?,batchDays?`। ফেরত `farm,group,saved,chart,mine,groupLabelBn` অথবা `library,headCount`।
- POST একই পথে `farmId,group?,stage?,tier?,excludeCodes?,preferCodes?,limitCodes?,addCodes?,forceMin?,capMax?,breedGroup?,milkKgPerDay?,targetAdgKg?,batchKg?,batchDays?,save?`। ফেরত `farm,group,groupLabelBn,tier,tiers,formula,detail,analysis,library,params,chart,skipped,assumed,fixes,dmShare,savedAt`।
- GET `/feed/today?farmId=` → `farm,date,slots,groups,milkCalves,milkTotals`। slots-এ `index,name,time,percent,fed,fedAt`; groups-এ `group,labelBn,headCount,saved,tier,mixKgPerDay,mix,leftOut,animals,uncovered`। POST একই পথে `{farmId,slot?,fed?,slots?:[{name,time,percent}]}`।

## নথির অমিল

ডিজাইন নোটের নমুনা সংখ্যা ব্যবহার করা হয়নি। adapter-এ পরামর্শের discriminator `kind`। স্তরের margin কোডে ১/১.১৫/১.৩০। প্রতিটি রেশনের মাসিক খরচ আলাদা ফিল্ডে নেই, তাই দৈনিক সার্ভার-খরচ দেখানো হয়। দোকানের সমষ্টিগত মাসিক অনুমানকে প্রাণীভিত্তিক খরচ ধরা হয়নি।
