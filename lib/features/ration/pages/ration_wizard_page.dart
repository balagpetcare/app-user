import 'package:material_ui/material_ui.dart';

import '../data/ration_api.dart';
import '../data/ration_errors.dart';
import '../models/ration_models.dart';
import '../state/ration_controller.dart';
import '../widgets/ration_widgets.dart';
import 'ration_result_page.dart';
import 'ration_support_pages.dart';
import 'ration_library_page.dart';

class RationFlow extends StatefulWidget {
  const RationFlow({
    required this.api,
    required this.session,
    required this.userId,
    required this.tr,
    this.farmId,
    super.key,
  });
  final RationApi api;
  final Listenable session;
  final String? Function() userId;
  final RationCopy tr;
  final String? farmId;
  @override
  State<RationFlow> createState() => _RationFlowState();
}

class _RationFlowState extends State<RationFlow> {
  late final RationController c = RationController(
    widget.api,
    widget.session,
    widget.userId,
  );
  String? owner;
  bool active = false;
  String? inputError;
  String get description => [
    if (c.step >= 4) purposeLabel(c.purpose),
    if (numberOf(c.weight?['kg']) != null)
      '${rationNumber(numberOf(c.weight?['kg']))} kg',
    if (c.purpose == 'DAIRY' && c.milk != null) '${c.milk} kg/day',
  ].join(' · ');
  String tr(String bn, String en) => widget.tr(bn, en);
  String purposeLabel(String v) => switch (v) {
    'DAIRY' => tr('দুধেল', 'Dairy'),
    'FATTENING' => tr('ফ্যাটেনিং', 'Fattening'),
    'GROWING' => tr('বাড়ন্ত', 'Growing'),
    'CALF' => tr('বাছুর', 'Calf'),
    'DRY_PREGNANT' => tr('গর্ভবতী শুকনা', 'Dry pregnant'),
    'DRY_OPEN' => tr('শুকনা', 'Dry open'),
    'HEIFER' => tr('বকনা', 'Heifer'),
    _ => v,
  };
  Widget _animalDetails(Json a) {
    final measurement = objectOf(a['latestMeasurement']);
    final purpose = textOf(a['purpose']) ?? textOf(a['productionPurpose']);
    final kg = numberOf(measurement['weightKg']);
    final milk = numberOf(a['milkKgPerDay']);
    final measuredAt = textOf(measurement['measuredAt']);
    final details = [
      purpose == null
          ? tr('উদ্দেশ্য নেই', 'Purpose unavailable')
          : purposeLabel(purpose),
      kg == null
          ? tr('ওজন নেই', 'No weight')
          : '${rationBengaliNumber(rationNumber(kg))} kg',
      milk == null
          ? tr('দুধ নেই', 'No milk')
          : '${rationBengaliNumber(rationNumber(milk))} ${tr('লিটার', 'litres')}',
    ].join(' · ');
    final measured = measuredAt == null
        ? tr('ওজন মাপার তারিখ নেই', 'Weight date unavailable')
        : '${tr('ওজন মাপা হয়েছে', 'Weight measured')}: ${measuredAt.split('T').first}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(details), Text(measured)],
    );
  }

  @override
  void initState() {
    super.initState();
    owner = widget.userId();
    final controller = c;
    widget.session.addListener(sessionChanged);
    controller.load();
  }

  void sessionChanged() {
    final id = widget.userId();
    if (owner == id || !mounted) return;
    owner = id;
    setState(() => active = false);
    if (id != null) c.load();
  }

  @override
  void dispose() {
    widget.session.removeListener(sessionChanged);
    c.dispose();
    super.dispose();
  }

  Future<void> weightPage() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RationWeightPage(controller: c, tr: tr),
      ),
    );
  }

  Future<void> next() async {
    if (c.busy) return;
    if (c.step == 1) {
      if (c.animal == null) return;
      c.go(2);
      if (c.weight == null) await c.readWeight();
      return;
    }
    if (c.step == 2 && c.weight?['status'] != 'OK') {
      await weightPage();
      return;
    }
    if (c.step == 4) {
      if ((c.purpose == 'DAIRY' &&
              (c.milk == null || c.milk! <= 0 || c.milk! > 60)) ||
          (c.purpose == 'DRY_PREGNANT' &&
              (c.gestation == null ||
                  c.gestation! <= 0 ||
                  c.gestation! > 320)) ||
          (c.fat != null &&
              c.purpose == 'DAIRY' &&
              (c.fat! < 2 || c.fat! > 8)) ||
          (c.age != null && (c.age! < 0 || c.age! > 300)) ||
          (c.gain != null && c.gain! < 0)) {
        setState(
          () => inputError = tr(
            'দুধ, গর্ভের দিন বা অন্যান্য তথ্যের মান যাচাই করুন।',
            'Check the milk, gestation and other input values.',
          ),
        );
        return;
      }
      setState(() => inputError = null);
      await c.readWeight();
      if (!mounted) return;
      if (c.failure != null) return;
      if (c.weight?['status'] != 'OK') {
        c.go(2);
        await weightPage();
        return;
      }
    }
    var s = c.step + 1;
    while (s >= 5 && s <= 8 && c.hasGroup(s)) {
      s++;
    }
    if (s <= 9) c.go(s);
  }

  void previous() {
    var s = c.step - 1;
    while (s >= 5 && s <= 8 && c.hasGroup(s)) {
      s--;
    }
    if (s >= 1) c.go(s);
  }

  Future<void> calculate() async {
    if (c.selected.isEmpty) {
      c.go(5);
      return;
    }
    await c.calculate();
  }

  Future<void> save(RationTier tier, {bool draft = false}) async {
    try {
      await c.save(tier, draft: draft);
      if (!mounted) return;
      if (draft) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('খসড়া সংরক্ষিত হয়েছে', 'Draft saved'))),
        );
      } else {
        setState(() => active = true);
      }
    } catch (e) {
      if (!mounted) return;
      final failure = RationFailure.from(e);
      if (!draft && failure.recovery == RationRecovery.emergency) {
        final emergency = await emergencyDialog(context, tr);
        if (emergency != null && mounted) {
          try {
            await c.save(tier, emergency: emergency);
            if (mounted) setState(() => active = true);
          } catch (_) {
            if (mounted) {
              showMessage(
                tr(
                  'জরুরি বদল সংরক্ষণ হয়নি।',
                  'Emergency change could not be saved.',
                ),
              );
            }
          }
        }
      } else {
        showMessage(widget.tr(failure.bn, failure.en));
        if (failure.recovery == RationRecovery.weight) {
          c.result = null;
          c.go(2);
          await weightPage();
        }
      }
    }
  }

  void showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  void chooseOther() {
    c.result = null;
    c.go(5);
    openLibrary();
  }

  Future<void> openLibrary() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RationLibraryPage(controller: c, tr: tr),
      ),
    );
  }

  Future<void> recover() async {
    final recovery = c.failure?.recovery;
    c.failure = null;
    if (recovery == RationRecovery.weight && c.animalId != null) {
      c.go(2);
      await weightPage();
    } else if (recovery == RationRecovery.library && c.library != null) {
      c.go(5);
      await openLibrary();
    } else if (c.library == null) {
      await c.load();
    } else {
      c.update();
    }
  }

  void returnToWizard() {
    setState(() {
      active = false;
      c.result = null;
      c.go(1);
    });
  }

  String stepTitle(int step) => switch (step) {
    1 => tr('প্রাণী', 'Animal'),
    2 => tr('ওজন', 'Weight'),
    3 => tr('জাত', 'Breed'),
    4 => tr('উদ্দেশ্য ও অবস্থা', 'Purpose and condition'),
    5 => tr('কাঁচা ঘাস ও সাইলেজ', 'Green fodder and silage'),
    6 => tr('শুকনো আঁশ', 'Dry roughage'),
    7 => tr('দানাদার', 'Concentrates'),
    8 => tr('কোম্পানির খাবার ও খনিজ', 'Commercial feed and minerals'),
    _ => tr('নিশ্চিত করুন', 'Review'),
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => PopScope(
      canPop: !active && c.result == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (active || c.result != null)) returnToWizard();
      },
      child: _content(context),
    ),
  );

  Widget _content(BuildContext context) => RationTheme(
    child: ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (active && c.animalId != null) {
          return RationActivePage(
            controller: c,
            tr: tr,
            onRecalculate: returnToWizard,
          );
        }
        final result = c.result;
        if (result != null) {
          if (result.options.isEmpty) {
            return NoRationPage(
              advice: result.advice,
              animalName: c.animalName,
              description: description,
              catalogue: c.catalogue,
              tr: tr,
              onAdd: (codes) async {
                final ok = await c.addAndCalculate(codes);
                if (!ok && mounted) {
                  showMessage(
                    tr(
                      c.failure?.bn ?? 'সংরক্ষণ হয়নি।',
                      c.failure?.en ?? 'Could not save.',
                    ),
                  );
                }
              },
              onChoose: chooseOther,
              onTarget: () {
                c.result = null;
                c.go(4);
              },
            );
          }
          return RationResultPage(
            key: ValueKey(result),
            result: result,
            animalName: c.animalName,
            animalDescription: description,
            tr: tr,
            onSave: (tier) => save(tier),
            onDraft: (tier) => save(tier, draft: true),
            onProduct: (code) => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) =>
                    RationProductPage(controller: c, code: code, tr: tr),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            centerTitle: false,
            title: Text(tr('রেশন তৈরি', 'Create ration')),
          ),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${tr('ধাপ', 'Step')} ${rationBengaliNumber(c.step)} / ${rationBengaliNumber(9)} — ${stepTitle(c.step)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          RationProgress(c.step),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (widget.userId() == null)
                            RationStateCard(
                              title: tr('লগইন প্রয়োজন', 'Sign-in required'),
                              message: tr(
                                'রেশন তৈরি করতে লগইন করুন।',
                                'Sign in to create a ration.',
                              ),
                              icon: Icons.lock_outline,
                            )
                          else if (c.busy)
                            const RationLoading()
                          else if (c.failure?.recovery ==
                              RationRecovery.unavailable)
                            RationStateCard(
                              title: tr(
                                'রেশন সেবা এখনো চালু হয়নি',
                                'Ration service is unavailable',
                              ),
                              message: tr(
                                'ডাক্তার যাচাই শেষ হলে সেবা চালু হবে।',
                                'The service will be available after veterinary review.',
                              ),
                              icon: Icons.info_outline,
                              tone: RationTone.info,
                            )
                          else if (c.failure != null)
                            RationStateCard(
                              title: tr(
                                'কাজটি সম্পন্ন হয়নি',
                                'Request unsuccessful',
                              ),
                              message: tr(c.failure!.bn, c.failure!.en),
                              icon: Icons.error_outline,
                              tone: RationTone.error,
                              action: recover,
                              actionLabel: switch (c.failure!.recovery) {
                                RationRecovery.weight => tr(
                                  'ওজন নিশ্চিত করুন',
                                  'Confirm weight',
                                ),
                                RationRecovery.library => tr(
                                  'ভাণ্ডার বদলান',
                                  'Edit library',
                                ),
                                _ => tr('আবার চেষ্টা করুন', 'Try again'),
                              },
                            )
                          else ...[
                            if (c.animal != null && c.step > 1) ...[
                              RationAnimalCard(
                                name: c.animalName,
                                description: description,
                                measuredAt:
                                    textOf(c.weight?['measuredAt']) == null
                                    ? null
                                    : '${tr('ওজন মাপার তারিখ', 'Weight measured')}: ${textOf(c.weight?['measuredAt'])!.split('T').first}',
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (c.step < 5 || c.step == 9) ...[
                              Text(
                                stepTitle(c.step),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                            ],
                            ...stepContent(),
                          ],
                        ],
                      ),
                    ),
                    if (widget.userId() != null && c.failure == null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            if (c.step >= 5 &&
                                c.step <= 8 &&
                                c.selected.isNotEmpty) ...[
                              Text(
                                '${tr('বাছাই করা', 'Selected')}: ${c.selected.length}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              children: [
                                if (c.step > 1) ...[
                                  Expanded(
                                    child: RationButton(
                                      tr('আগের ধাপ', 'Back'),
                                      kind: RationButtonKind.outline,
                                      onPressed: c.busy ? null : previous,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  flex: 2,
                                  child: RationButton(
                                    c.step == 9
                                        ? tr('রেশন দেখুন', 'View rations')
                                        : tr('পরের ধাপ', 'Next'),
                                    onPressed:
                                        c.busy ||
                                            (c.step == 1 && c.animal == null)
                                        ? null
                                        : c.step == 9
                                        ? calculate
                                        : next,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> stepContent() {
    if (c.step == 1) {
      final animals = c.animals.where(
        (a) =>
            widget.farmId == null ||
            a['farmId'] == widget.farmId ||
            objectOf(a['farm'])['id'] == widget.farmId,
      );
      if (animals.isEmpty) {
        return [
          RationStateCard(
            title: tr('প্রাণী পাওয়া যায়নি', 'No animals found'),
            message: tr(
              'আগে খামারে প্রাণী নিবন্ধন করুন।',
              'Register an animal in the farm first.',
            ),
            icon: Icons.pets_outlined,
          ),
        ];
      }
      return [
        for (final a in animals) ...[
          RationCard(
            selected: c.animalId == a['id'],
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.pets_outlined),
              title: Text(
                textOf(a['name']) ??
                    textOf(a['tagNumber']) ??
                    textOf(a['id']) ??
                    '',
              ),
              subtitle: _animalDetails(a),
              trailing: c.animalId == a['id'] ? const Icon(Icons.check) : null,
              onTap: () => c.chooseAnimal(a),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (c.animalId != null)
          RationButton(
            tr('চালু রেশন দেখুন', 'View active ration'),
            kind: RationButtonKind.outline,
            onPressed: () => setState(() => active = true),
          ),
      ];
    }
    if (c.step == 2) {
      return [
        RationStateCard(
          title: c.weight?['status'] == 'OK'
              ? tr('ওজন নিশ্চিত', 'Weight confirmed')
              : tr('নতুন ওজন প্রয়োজন', 'Current weight required'),
          message: c.weight?['kg'] == null
              ? tr('মাপা ওজন লিখুন।', 'Record the measured weight.')
              : '${rationNumber(numberOf(c.weight?['kg']))} kg',
          icon: c.weight?['status'] == 'OK'
              ? Icons.check_circle_outline
              : Icons.scale_outlined,
          action: weightPage,
          actionLabel: tr('ওজন পাতায় যান', 'Open weight page'),
        ),
      ];
    }
    if (c.step == 3) {
      return [
        for (final b in ['CROSSBRED', 'EXOTIC']) ...[
          RationCard(
            selected: c.breed == b,
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.pets_outlined),
              title: Text(
                b == 'CROSSBRED'
                    ? tr('সংকর', 'Crossbred')
                    : tr('বিদেশি', 'Exotic'),
              ),
              trailing: c.breed == b ? const Icon(Icons.check) : null,
              onTap: () {
                c.breed = b;
                c.update();
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ];
    }
    if (c.step == 4) {
      return [
        DropdownButtonFormField<String>(
          initialValue: c.purpose,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('খাদ্য দেওয়ার উদ্দেশ্য', 'Feeding purpose'),
          ),
          items: [
            for (final p in [
              'DAIRY',
              'FATTENING',
              'GROWING',
              'CALF',
              'DRY_PREGNANT',
              'DRY_OPEN',
              'HEIFER',
            ])
              DropdownMenuItem(value: p, child: Text(purposeLabel(p))),
          ],
          onChanged: (v) {
            if (v != null) {
              c.purpose = v;
              c.update();
            }
          },
        ),
        if (c.purpose == 'DAIRY') ...[
          _numberField(
            tr('দুধ (কেজি/দিন)', 'Milk (kg/day)'),
            c.milk,
            (v) => c.milk = v,
          ),
          _numberField(
            tr('দুধের ফ্যাট % (ঐচ্ছিক)', 'Milk fat % (optional)'),
            c.fat,
            (v) => c.fat = v,
          ),
        ],
        if (c.purpose == 'DRY_PREGNANT')
          _numberField(
            tr('গর্ভের দিন', 'Gestation day'),
            c.gestation,
            (v) => c.gestation = v,
          ),
        if (c.purpose == 'FATTENING' || c.purpose == 'GROWING')
          _numberField(
            tr('লক্ষ্য বৃদ্ধি (কেজি/দিন)', 'Target gain (kg/day)'),
            c.gain,
            (v) => c.gain = v,
          ),
        _numberField(
          tr('বয়স (মাস, ঐচ্ছিক)', 'Age (months, optional)'),
          c.age,
          (v) => c.age = v,
        ),
        if (inputError != null)
          Text(
            inputError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ];
    }
    if (c.step >= 5 && c.step <= 8) {
      return [
        if (c.purpose == 'DAIRY' && c.step <= 6) ...[
          RationNoticeBar(
            tr(
              'দুধেল গাভীর জন্য কাঁচা ঘাস বা সাইলেজ এবং শুকনো খড় দুটোই লাগবে।',
              'Dairy cows need green fodder or silage and dry straw.',
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          tr('আপনার কাছে কোনটি আছে?', 'Which feeds do you have?'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (final f in c.catalogue.where(
          (f) => c.inGroup(f.group, c.step),
        )) ...[
          RationCard(
            selected:
                c.selected.contains(f.code) && !c.excluded.contains(f.code),
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: () => c.includeFeed(
                f.code,
                !c.selected.contains(f.code) || c.excluded.contains(f.code),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value:
                        c.selected.contains(f.code) &&
                        !c.excluded.contains(f.code),
                    onChanged: (v) => c.includeFeed(f.code, v == true),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.label(tr('বাংলা', 'English') == 'বাংলা'),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            groupLabel(f.group),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (c.selected.contains(f.code) &&
                              !c.excluded.contains(f.code))
                            RationStatus(
                              c.own.contains(f.code)
                                  ? tr('নিজের আছে', 'Own stock')
                                  : tr('কিনব', 'Purchase'),
                              c.own.contains(f.code)
                                  ? Icons.check
                                  : Icons.shopping_cart_outlined,
                              tone: c.own.contains(f.code)
                                  ? RationTone.success
                                  : RationTone.info,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (!c.catalogue.any((f) => c.inGroup(f.group, c.step)))
          Text(
            tr(
              'এই শ্রেণির খাবার এখন পাওয়া যাচ্ছে না।',
              'No feeds are currently available in this category.',
            ),
          ),
        RationButton(
          tr(
            'খাদ্য-ভাণ্ডার বদলান বা নিজের খাবার যোগ করুন',
            'Edit library or add a custom feed',
          ),
          kind: RationButtonKind.text,
          onPressed: openLibrary,
        ),
      ];
    }
    return [
      RationStateCard(
        title: tr('ভাণ্ডার আগে সংরক্ষণ হবে', 'Save library first'),
        message: tr(
          'এরপর সার্ভার আপনার বাছাই করা খাবার দিয়ে রেশন তৈরি করবে।',
          'The server will calculate using your saved feeds.',
        ),
        icon: Icons.info_outline,
      ),
      const SizedBox(height: 12),
      Text(
        tr(
          'এই প্রাণীর জন্য খাবার বাদ দিতে পারেন।',
          'You can exclude feeds for this animal.',
        ),
      ),
      for (final code in c.selected)
        CheckboxListTile(
          value: !c.excluded.contains(code),
          onChanged: (v) => c.includeFeed(code, v == true),
          title: Text(
            c.catalogue
                    .where((f) => f.code == code)
                    .firstOrNull
                    ?.label(tr('বাংলা', 'English') == 'বাংলা') ??
                code,
          ),
        ),
      RationButton(
        tr('খাদ্য-ভাণ্ডার বদলান', 'Edit feed library'),
        kind: RationButtonKind.outline,
        onPressed: openLibrary,
      ),
    ];
  }

  String groupLabel(String? group) => switch (group) {
    'GREEN_FODDER' => tr('কাঁচা ঘাস', 'Green fodder'),
    'SILAGE' => tr('সাইলেজ', 'Silage'),
    'DRY_ROUGHAGE' => tr('শুকনো আঁশ', 'Dry roughage'),
    'COMPOUND_FEED' => tr('কোম্পানির খাবার', 'Commercial feed'),
    'MINERAL' || 'ADDITIVE' => tr('খনিজ ও সংযোজন', 'Mineral and additive'),
    _ => tr('দানাদার', 'Concentrate'),
  };
  Widget _numberField(
    String label,
    double? initial,
    ValueChanged<double?> change,
  ) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      key: ValueKey(label),
      initialValue: initial?.toString(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      onChanged: (v) => change(rationInputNumber(v)),
    ),
  );
}

Future<Json?> emergencyDialog(BuildContext context, RationCopy tr) async {
  String? reason;
  String note = '';
  return showDialog<Json>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => AlertDialog(
        title: Text(tr('জরুরি বদলের কারণ', 'Emergency change reason')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in {
                'NOT_AVAILABLE': tr(
                  'এই খাবার পাওয়া যাচ্ছে না',
                  'Feed unavailable',
                ),
                'ANIMAL_SICK': tr('পশু অসুস্থ', 'Animal sick'),
                'BLOAT_OR_LOOSE_DUNG': tr(
                  'পেট ফোলা বা গোবর পাতলা',
                  'Bloat or loose dung',
                ),
                'OTHER': tr('অন্য কারণ', 'Other reason'),
              }.entries)
                ListTile(
                  leading: Icon(
                    reason == entry.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  selected: reason == entry.key,
                  title: Text(entry.value),
                  onTap: () => set(() => reason = entry.key),
                ),
              if (reason == 'OTHER')
                TextField(
                  decoration: InputDecoration(
                    labelText: tr('কারণ লিখুন', 'Enter reason'),
                  ),
                  onChanged: (v) => set(() => note = v),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed:
                reason == null || (reason == 'OTHER' && note.trim().length < 5)
                ? null
                : () => Navigator.pop(context, {
                    'reason': reason,
                    if (note.isNotEmpty) 'noteBn': note.trim(),
                  }),
            child: Text(tr('নিশ্চিত করুন', 'Confirm')),
          ),
        ],
      ),
    ),
  );
}
