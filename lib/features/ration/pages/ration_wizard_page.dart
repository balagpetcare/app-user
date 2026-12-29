import 'package:material_ui/material_ui.dart';

import '../../pd_ui/pd_ui.dart';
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
    this.onReady,
    this.onOpenGroupRation,
    super.key,
  });
  final RationApi api;
  final Listenable session;
  final String? Function() userId;
  final RationCopy tr;
  final String? farmId;
  final Future<void> Function(RationController controller)? onReady;

  /// Optional: page 06's "add to a group" path (design page 20). Left null
  /// until the group ration flow (ধাপ ৬) exists.
  final Future<void> Function(Json animal)? onOpenGroupRation;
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
  bool intro = false;
  String search = '';
  RationTier? tier;
  String? inputError;

  String tr(String bn, String en) => widget.tr(bn, en);
  bool get bn => rationIsBn(tr);
  String get plural => tr('প্রাণী', 'animal');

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

  @override
  void initState() {
    super.initState();
    owner = widget.userId();
    final controller = c;
    widget.session.addListener(sessionChanged);
    controller.load().then((_) async {
      if (!mounted || controller.failure != null) return;
      await widget.onReady?.call(controller);
      if (!mounted || controller.animal == null || controller.result != null) {
        return;
      }
      if (controller.step == 1) {
        setState(() => intro = true);
        controller.go(0);
      }
    });
  }

  void sessionChanged() {
    final id = widget.userId();
    if (owner == id || !mounted) return;
    owner = id;
    setState(() {
      active = false;
      intro = false;
      tier = null;
      search = '';
    });
    if (id != null) c.load();
  }

  @override
  void dispose() {
    widget.session.removeListener(sessionChanged);
    c.dispose();
    super.dispose();
  }

  Future<void> openWeightPage() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RationWeightPage(controller: c, tr: tr),
      ),
    );
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool get weightOk => c.weight?['status'] == 'OK';

  bool get purposeValid {
    if (c.purpose.isEmpty) return false;
    if (c.purpose == 'DAIRY' &&
        (c.milk == null || c.milk! <= 0 || c.milk! > 60)) {
      return false;
    }
    if (c.purpose == 'DRY_PREGNANT' &&
        (c.gestation == null || c.gestation! <= 0 || c.gestation! > 320)) {
      return false;
    }
    if (c.purpose == 'DAIRY' && c.fat != null && (c.fat! < 2 || c.fat! > 8)) {
      return false;
    }
    if (c.age != null && (c.age! < 0 || c.age! > 300)) return false;
    if (c.gain != null && c.gain! < 0) return false;
    return true;
  }

  Future<void> next() async {
    if (c.busy) return;
    switch (c.step) {
      case 1:
        if (c.animal == null) return;
        c.go(2);
        if (c.weight == null) await c.readWeight();
      case 2:
        if (!weightOk) {
          await openWeightPage();
          return;
        }
        c.go(3);
      case 3:
        if (!purposeValid) {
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
        if (!weightOk) {
          c.go(2);
          await openWeightPage();
          return;
        }
        c.go(4);
        await c.loadStock();
      case 4:
        await calculate();
    }
  }

  void previous() {
    if (c.step > 1) {
      c.go(c.step - 1);
      return;
    }
    back();
  }

  void back() {
    if (c.step > 1) {
      c.go(c.step - 1);
    } else if (intro) {
      c.go(0);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> calculate() async {
    final ok = await c.calculate();
    if (!mounted) return;
    if (ok) {
      c.go(5);
    } else if (c.failure != null) {
      showMessage(tr(c.failure!.bn, c.failure!.en));
    }
  }

  Future<bool> save(RationTier chosen, {bool draft = false}) async {
    try {
      await c.save(chosen, draft: draft);
      if (!mounted) return false;
      if (draft) {
        showMessage(tr('খসড়া সংরক্ষিত হয়েছে', 'Draft saved'));
        return true;
      }
      setState(() => active = true);
      return true;
    } catch (e) {
      if (!mounted) return false;
      final failure = RationFailure.from(e);
      if (!draft && failure.recovery == RationRecovery.emergency) {
        final emergency = await emergencyDialog(context, tr);
        if (emergency != null && mounted) {
          try {
            await c.save(chosen, emergency: emergency);
            if (mounted) setState(() => active = true);
            return true;
          } catch (_) {
            showMessage(
              tr(
                'জরুরি বদল সংরক্ষণ হয়নি।',
                'Emergency change could not be saved.',
              ),
            );
            return false;
          }
        }
        return false;
      }
      showMessage(tr(failure.bn, failure.en));
      if (failure.recovery == RationRecovery.weight) {
        c.result = null;
        c.go(2);
        await openWeightPage();
      }
      return false;
    }
  }

  Future<void> saveFromDetail(RationTier chosen, {bool draft = false}) async {
    final ok = await save(chosen, draft: draft);
    if (!mounted || draft || !ok) return;
    Navigator.of(context).pop();
  }

  Future<void> openDetail(RationTier? chosen) async {
    final result = c.result;
    if (result == null || chosen == null) return;
    setState(() => tier = chosen);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RationResultPage(
          result: result,
          animalName: c.animalName,
          animalDescription: rationAnimalMeta(c.animal!, tr),
          tr: tr,
          tier: chosen,
          animal: c.animal,
          weight: c.weight,
          loader: c.api.auth.animalPhoto,
          onSave: (t) => saveFromDetail(t),
          onDraft: (t) => saveFromDetail(t, draft: true),
          onProduct: (code) => openProduct(code),
        ),
      ),
    );
  }

  Future<void> openProduct(String code) async {
    final fixed = c.result?.fixedProducts ?? const <Json>[];
    final row = fixed.where((p) => textOf(p['code']) == code).firstOrNull;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RationProductPage(
          controller: c,
          code: code,
          tr: tr,
          gramsPerDay: numberOf(row?['gramsPerDay']),
        ),
      ),
    );
  }

  Future<void> openLibrary() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RationLibraryPage(controller: c, tr: tr),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> recover() async {
    final recovery = c.failure?.recovery;
    c.failure = null;
    if (recovery == RationRecovery.weight && c.animalId != null) {
      c.go(2);
      await openWeightPage();
    } else if (recovery == RationRecovery.library && c.library != null) {
      c.go(4);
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
      tier = null;
      c.go(1);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => PopScope(
      canPop: !active && c.result == null && c.step <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (active || c.result != null) {
          returnToWizard();
        } else if (c.step > 1) {
          c.go(c.step - 1);
        }
      },
      child: _content(),
    ),
  );

  Widget _content() {
    if (widget.userId() == null) {
      return PdPage(
        title: tr('রেশন তৈরি', 'Create ration'),
        children: [
          PdEmpty(
            title: tr('লগইন প্রয়োজন', 'Sign-in required'),
            body: tr(
              'রেশন তৈরি করতে লগইন করুন।',
              'Sign in to create a ration.',
            ),
            icon: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    if (active && c.animalId != null) {
      return RationActivePage(
        controller: c,
        tr: tr,
        onRecalculate: returnToWizard,
      );
    }
    if (c.busy && c.animal == null) return _loading();
    final failure = c.failure;
    if (failure != null) return _failure(failure);
    final result = c.result;
    if (result != null && c.step == 5) {
      if (result.options.isEmpty) {
        return NoRationPage(
          advice: result.advice,
          animalName: c.animalName,
          description: rationAnimalMeta(c.animal ?? const {}, tr),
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
          onChoose: () {
            c.result = null;
            c.go(4);
          },
          onTarget: () {
            c.result = null;
            c.go(3);
          },
        );
      }
      return _compare(result);
    }
    if (c.step == 0) return _intro();
    return switch (c.step) {
      1 => _stepAnimal(),
      2 => _stepWeight(),
      3 => _stepPurpose(),
      _ => _stepFeeds(),
    };
  }

  Widget _loading() => PdPage(
    title: tr('রেশন বানান', 'Create a ration'),
    onBack: null,
    children: [PdLoading(label: tr('আনছি…', 'Loading…'))],
  );

  Widget _failure(RationFailure failure) {
    final unavailable = failure.recovery == RationRecovery.unavailable;
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      children: [
        PdEmpty(
          title: unavailable
              ? tr('রেশন সেবা এখনো চালু হয়নি', 'Ration service is unavailable')
              : tr('কাজটি সম্পন্ন হয়নি', 'Request unsuccessful'),
          body: unavailable
              ? tr(
                  'ডাক্তার যাচাই শেষ হলে সেবা চালু হবে।',
                  'The service will be available after veterinary review.',
                )
              : tr(failure.bn, failure.en),
          icon: unavailable
              ? Icons.info_outline_rounded
              : Icons.error_outline_rounded,
          actionLabel: switch (failure.recovery) {
            RationRecovery.weight => tr('ওজন নিশ্চিত করুন', 'Confirm weight'),
            RationRecovery.library => tr('ভাণ্ডার বদলান', 'Edit library'),
            _ => tr('আবার চেষ্টা করুন', 'Try again'),
          },
          onAction: recover,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ page 06

  Widget _intro() {
    final animal = c.animal;
    if (animal == null) return _stepAnimal();
    final weightOk = c.weight?['status'] == 'OK';
    final date = rationWeightDate(c.weight, tr);
    return PdPage(
      title: tr('রেশন', 'Ration'),
      subtitle: [
        c.animalName,
        rationAnimalTag(animal),
      ].where((v) => v.isNotEmpty).join(' · '),
      onBack: () => Navigator.of(context).maybePop(),
      children: [
        RationAnimalTile(
          animal: animal,
          weight: c.weight,
          tr: tr,
          loader: c.api.auth.animalPhoto,
        ),
        PdCard(
          child: Column(
            children: [
              const PdIconTile(
                icon: Icons.restaurant_rounded,
                tone: PdTone.ok,
                size: 48,
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  '${c.animalName}র রেশন এখনো নেই',
                  'No ration for ${c.animalName} yet',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  height: 24 / 17,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                  'দুইভাবে করতে পারেন। একই বয়স ও কাজের প্রাণী বেশি থাকলে দলের রেশন সুবিধার।',
                  'Two ways: a group ration is easier when many animals of the same age and job are on the farm.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 21 / 14,
                  color: PdColors.muted,
                ),
              ),
            ],
          ),
        ),
        if (widget.onOpenGroupRation != null)
          PdChoiceCard(
            title: tr('���লের রেশনে যোগ করুন', 'Add to a group ration'),
            subtitle: tr(
              'এক মিশ্রণ, প্রত্যেকের আলাদা পরিমাণ',
              'One mix, a separate amount for each animal',
            ),
            leading: const PdIconTile(
              icon: Icons.groups_rounded,
              tone: PdTone.ok,
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: PdColors.muted,
            ),
            onTap: () => widget.onOpenGroupRation!(animal),
          ),
        PdChoiceCard(
          title: tr(
            'শুধু ${c.animalName}র জন্য বানান',
            'Build one for ${c.animalName} only',
          ),
          subtitle: tr('৫ ধাপে শেষ হবে', 'Done in five steps'),
          leading: const PdIconTile(
            icon: Icons.tune_rounded,
            tone: PdTone.info,
          ),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: PdColors.muted,
          ),
          onTap: () => setState(() {
            intro = true;
            c.go(1);
          }),
        ),
        PdNotice(
          title: weightOk
              ? tr('ওজন ঠিক আছে', 'The weight is current')
              : tr('আগে ওজন মাপা থাকতে হবে', 'A weight is needed first'),
          body: weightOk
              ? tr(
                  '${c.animalName}র ওজন $date মাপা হয়েছে, তাই এখনই শুরু করা যাবে।',
                  '${c.animalName} was weighed on $date, so you can start now.',
                )
              : tr(
                  'ওজন ধরেই খাবারের পরিমাণ ঠিক হয়। ধাপ ২-এ ওজন মাপতে হবে।',
                  'Feed amounts follow the weight; step 2 will ask for it.',
                ),
          tone: weightOk ? PdTone.info : PdTone.warn,
          icon: weightOk
              ? Icons.info_outline_rounded
              : Icons.warning_amber_rounded,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ page 07

  Widget _stepAnimal() {
    final animals = c.animals.where((a) {
      if (widget.farmId != null &&
          a['farmId'] != widget.farmId &&
          objectOf(a['farm'])['id'] != widget.farmId) {
        return false;
      }
      if (search.trim().isEmpty) return true;
      final needle = search.trim().toLowerCase();
      return '${textOf(a['name']) ?? ''} ${textOf(a['tagNumber']) ?? ''}'
          .toLowerCase()
          .contains(needle);
    }).toList();
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      onBack: back,
      footer: PdStickyFooter(
        child: PdButton(
          label: tr('পরের ধাপ', 'Next step'),
          icon: Icons.arrow_forward_rounded,
          onPressed: c.animal == null ? null : next,
        ),
      ),
      children: [
        RationStepHead(
          title: tr('কোন প্রাণীর জন্য?', 'Which animal?'),
          step: 1,
          tr: tr,
        ),
        _searchField(),
        if (c.busy && c.animals.isEmpty)
          PdLoading(label: tr('প্রাণী আনছি…', 'Loading animals…'))
        else if (animals.isEmpty)
          PdEmpty(
            title: search.trim().isEmpty
                ? tr('প্রাণী পাওয়া যায়নি', 'No animals found')
                : tr('এই নামে প্রাণী নেই', 'No animal with that name'),
            body: tr(
              'আগে খামারে প্রাণী নিবন্ধন করুন।',
              'Register an animal in the farm first.',
            ),
            icon: Icons.pets_rounded,
          )
        else
          for (final a in animals)
            RationAnimalTile(
              animal: a,
              weight: c.animalId == a['id'] ? c.weight : null,
              tr: tr,
              loader: c.api.auth.animalPhoto,
              selected: c.animalId == a['id'],
              trailing: RationRadio(on: c.animalId == a['id']),
              onTap: () => c.chooseAnimal(a),
            ),
      ],
    );
  }

  Widget _searchField() => TextField(
    onChanged: (v) => setState(() => search = v),
    style: const TextStyle(fontSize: 15.5, color: PdColors.ink),
    decoration: InputDecoration(
      hintText: tr('নাম বা ট্যাগ খুঁজুন', 'Search name or tag'),
      hintStyle: const TextStyle(fontSize: 15.5, color: PdColors.muted),
      prefixIcon: const Icon(
        Icons.search_rounded,
        color: PdColors.muted,
        size: 22,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PdColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PdColors.primary, width: 2),
      ),
    ),
  );

  // ------------------------------------------------------------ page 08

  Widget _stepWeight() {
    final animal = c.animal;
    final kg = numberOf(c.weight?['kg']);
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      onBack: back,
      footer: PdStickyFooter(
        child: Row(
          children: [
            Expanded(
              child: PdButton(
                label: tr('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: c.busy ? null : previous,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PdButton(
                label: weightOk
                    ? tr('ওজন ঠিক আছে', 'The weight is correct')
                    : tr('ওজন মাপুন', 'Measure the weight'),
                icon: weightOk ? Icons.check_rounded : Icons.straighten_rounded,
                onPressed: c.busy ? null : next,
              ),
            ),
          ],
        ),
      ),
      children: [
        RationStepHead(
          title: tr('ওজন ঠিক আছে তো?', 'Is the weight correct?'),
          step: 2,
          tr: tr,
        ),
        if (animal != null)
          RationAnimalTile(
            animal: animal,
            tr: tr,
            loader: c.api.auth.animalPhoto,
          ),
        PdCard(
          child: Column(
            children: [
              Text(
                tr('শেষ মাপা ওজন', 'Last measured weight'),
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: PdColors.muted,
                ),
              ),
              const SizedBox(height: 2),
              _bigAmount(kg),
              const SizedBox(height: 4),
              PdStatusChip(
                rationWeightChip(c.weight, tr),
                tone: weightOk ? PdTone.ok : PdTone.warn,
                icon: weightOk
                    ? Icons.check_circle_outline_rounded
                    : Icons.schedule_rounded,
              ),
            ],
          ),
        ),
        PdButton(
          label: tr('নতুন করে ওজন মাপব', 'Measure the weight again'),
          icon: Icons.straighten_rounded,
          kind: PdButtonKind.outline,
          onPressed: openWeightPage,
        ),
        PdBanner(
          message: tr(
            'ওজন ধরেই খাবারের পরিমাণ ঠিক হয়। তাই পুরোনো ওজন দিয়ে রেশন বানানো যায় না।',
            'Feed amounts follow the weight, so an old weight cannot be used for a ration.',
          ),
          tone: PdTone.neutral,
        ),
      ],
    );
  }

  Widget _bigAmount(double? kg) {
    if (kg == null) {
      return Text(
        tr('তথ্য নেই', 'No data'),
        style: const TextStyle(
          fontSize: 20,
          height: 28 / 20,
          fontWeight: FontWeight.w700,
          color: PdColors.muted,
        ),
      );
    }
    final text = pdAmount(kg, bengali: bn);
    final split = text.lastIndexOf(' ');
    final value = split < 0 ? text : text.substring(0, split);
    final unit = split < 0 ? '' : text.substring(split + 1);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 44,
              height: 60 / 44,
              fontWeight: FontWeight.w700,
              color: PdColors.ink,
            ),
          ),
          TextSpan(
            text: ' $unit',
            style: const TextStyle(
              fontSize: 20,
              height: 28 / 20,
              fontWeight: FontWeight.w600,
              color: PdColors.muted,
            ),
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  // ------------------------------------------------------------ page 10

  Widget _stepPurpose() {
    final animal = c.animal;
    final growing = {'GROWING', 'HEIFER', 'CALF'}.contains(c.purpose);
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      onBack: back,
      footer: PdStickyFooter(
        child: Row(
          children: [
            Expanded(
              child: PdButton(
                label: tr('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: c.busy ? null : previous,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PdButton(
                label: tr('পরের ধাপ', 'Next step'),
                icon: Icons.arrow_forward_rounded,
                onPressed: c.busy || !purposeValid ? null : next,
              ),
            ),
          ],
        ),
      ),
      children: [
        RationStepHead(
          title: tr('জাত ও পালনের উদ্দেশ্য', 'Breed and purpose'),
          step: 3,
          tr: tr,
        ),
        if (animal != null)
          RationAnimalTile(
            animal: animal,
            weight: c.weight,
            tr: tr,
            loader: c.api.auth.animalPhoto,
          ),
        PdSectionTitle(tr('কী জন্য পালছেন?', 'What are you raising it for?')),
        for (final option in _purposes)
          PdChoiceCard(
            title: option.title(tr),
            subtitle: option.note(tr),
            selected:
                c.purpose == option.code ||
                (growing && option.code == 'GROWING'),
            leading: PdIconTile(
              icon: option.icon,
              tone:
                  c.purpose == option.code ||
                      (growing && option.code == 'GROWING')
                  ? PdTone.ok
                  : PdTone.neutral,
            ),
            trailing: RationRadio(
              on:
                  c.purpose == option.code ||
                  (growing && option.code == 'GROWING'),
            ),
            onTap: () => setState(() {
              c.purpose = option.code;
              inputError = null;
              if (option.code != 'DAIRY') {
                c.milk = null;
                c.fat = null;
              }
              if (option.code != 'DRY_PREGNANT') c.gestation = null;
              if (option.code != 'FATTENING' && option.code != 'GROWING') {
                c.gain = null;
              }
            }),
          ),
        if (growing)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final stage in const [
                ('GROWING', 'এঁড়ে', 'Bull calf'),
                ('HEIFER', 'বকনা', 'Heifer'),
                ('CALF', 'বাছুর', 'Calf'),
              ])
                PdChoiceChip(
                  label: tr(stage.$2, stage.$3),
                  selected: c.purpose == stage.$1,
                  onTap: () => setState(() => c.purpose = stage.$1),
                ),
            ],
          ),
        PdSectionTitle(tr('জাত', 'Breed')),
        PdSegmented(
          values: [tr('সংকর', 'Crossbred'), tr('বিদেশি', 'Exotic')],
          index: c.breed == 'EXOTIC' ? 1 : 0,
          onChanged: (i) =>
              setState(() => c.breed = i == 1 ? 'EXOTIC' : 'CROSSBRED'),
        ),
        if (c.purpose == 'DAIRY') ...[
          _numberField(
            tr('দিনে কত দুধ', 'Milk per day'),
            tr('কেজি', 'kg'),
            c.milk,
            (v) => c.milk = v,
          ),
          _numberField(
            tr(
              'দুধের ফ্যাট % (না জানলে খালি রাখুন)',
              'Milk fat % (leave blank if unknown)',
            ),
            '%',
            c.fat,
            (v) => c.fat = v,
          ),
        ],
        if (c.purpose == 'DRY_PREGNANT')
          _numberField(
            tr('গর্ভের দিন', 'Gestation day'),
            tr('দিন', 'days'),
            c.gestation,
            (v) => c.gestation = v,
          ),
        if (c.purpose == 'FATTENING' || c.purpose == 'GROWING')
          _numberField(
            tr('দিনে কত ওজন বাড়াতে চান', 'Target gain per day'),
            tr('কেজি', 'kg'),
            c.gain,
            (v) => c.gain = v,
          ),
        if (c.purpose.isNotEmpty)
          _numberField(
            tr('বয়স (না জানলে খালি রাখুন)', 'Age (leave blank if unknown)'),
            tr('মাস', 'months'),
            c.age,
            (v) => c.age = v,
          ),
        if (inputError != null)
          PdBanner(message: inputError!, tone: PdTone.error),
      ],
    );
  }

  static const _purposes = [
    _Purpose(
      'FATTENING',
      'মোটাতাজা করছি',
      'Fattening',
      'মাংস বা কোরবানির জন্য',
      'For meat or Qurbani',
      Icons.trending_up_rounded,
    ),
    _Purpose(
      'DAIRY',
      'দুধ দিচ্ছে',
      'Milking',
      'দুধের গাই',
      'A cow in milk',
      Icons.water_drop_rounded,
    ),
    _Purpose(
      'DRY_PREGNANT',
      'গাভিন, এখন দুধ বন্ধ',
      'Pregnant, dry',
      'বাচ্চা হওয়ার আগের সময়',
      'Before calving',
      Icons.favorite_rounded,
    ),
    _Purpose(
      'DRY_OPEN',
      'দুধ বন্ধ, গাভিন নয়',
      'Dry, not pregnant',
      'আবার গাভিন হওয়ার আগের সময়',
      'Before the next pregnancy',
      Icons.do_not_disturb_on_rounded,
    ),
    _Purpose(
      'GROWING',
      'বড় হচ্ছে',
      'Growing',
      'এঁড়ে, বকনা না বাছুর, পরে বেছে নেবেন',
      'Bull calf, heifer or calf — chosen next',
      Icons.child_care_rounded,
    ),
  ];

  Widget _numberField(
    String label,
    String unit,
    double? value,
    ValueChanged<double?> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          color: PdColors.muted,
        ),
      ),
      const SizedBox(height: 6),
      TextFormField(
        key: ValueKey(label),
        initialValue: value?.toString(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: PdColors.ink,
        ),
        decoration: InputDecoration(
          suffixText: unit,
          filled: true,
          fillColor: Colors.white,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: PdColors.fieldBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: PdColors.primary, width: 2),
          ),
        ),
        onChanged: (v) {
          change(rationInputNumber(v));
          c.update();
        },
      ),
    ],
  );

  // ------------------------------------------------------------ page 11

  Widget _stepFeeds() {
    final animal = c.animal;
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      onBack: back,
      footer: PdStickyFooter(
        top: Text(
          tr(
            '${tr(pdDigits('${c.tickedCount}'), '${c.tickedCount}')}টি খাবার বাছা হয়েছে',
            '${c.tickedCount} feeds chosen',
          ),
          style: const TextStyle(
            fontSize: 14,
            height: 21 / 14,
            color: PdColors.muted,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: PdButton(
                label: tr('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: c.busy ? null : previous,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PdButton(
                label: tr('রেশন হিসাব করুন', 'Calculate the ration'),
                icon: Icons.calculate_rounded,
                busy: c.busy,
                onPressed: c.busy || c.tickedCount == 0 ? null : calculate,
              ),
            ),
          ],
        ),
      ),
      children: [
        RationStepHead(
          title: tr('কোন কোন খাবার দেবেন?', 'Which feeds will you give?'),
          step: 4,
          tr: tr,
        ),
        if (animal != null)
          RationAnimalTile(
            animal: animal,
            weight: c.weight,
            tr: tr,
            loader: c.api.auth.animalPhoto,
          ),
        if (c.libraryEmpty)
          PdEmpty(
            title: tr('খাদ্য-ভাণ্ডার খালি', 'The feed library is empty'),
            body: tr(
              'ভাণ্ডারে খাবার যোগ না করলে রেশন বানানো যায় না।',
              'A ration cannot be built without feeds in the library.',
            ),
            icon: Icons.inventory_2_outlined,
            actionLabel: tr('ভাণ্ডার খুলুন', 'Open the library'),
            onAction: openLibrary,
          )
        else ...[
          ..._feedBlock(0, tr('ঘাস ও খড়', 'Roughage')),
          ..._feedBlock(1, tr('দানাদার খাবার', 'Concentrate')),
          PdButton(
            label: tr(
              'ভাণ্ডারে নতুন খাবার যোগ করুন',
              'Add a feed to the library',
            ),
            icon: Icons.add_rounded,
            kind: PdButtonKind.outline,
            onPressed: openLibrary,
          ),
        ],
      ],
    );
  }

  List<Widget> _feedBlock(int block, String title) {
    final feeds = c.blockFeeds(block);
    if (feeds.isEmpty) return const [];
    return [
      PdSectionTitle(
        title,
        action: tr('সব বাছুন', 'Select all'),
        onAction: () => c.tickBlock(block, true),
      ),
      PdCard(
        flush: true,
        child: Column(
          children: [
            for (var i = 0; i < feeds.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, thickness: 1, color: PdColors.rowLine),
              _feedRow(feeds[i]),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _feedRow(FeedIngredient feed) {
    final ticked = c.isTicked(feed.code);
    final own = c.own.contains(feed.code);
    final stock = c.stock[feed.code];
    final onHand = numberOf(stock?['onHandKg']);
    final price = c.prices[feed.code] ?? feed.price;
    final note = !ticked
        ? tr('এবার দেব না', 'Not this time')
        : own
        ? tr('নিজের জমির', 'Own stock')
        : onHand == null
        ? tr('মজুদ নেই, কিনতে হবে', 'Not in stock, buy it')
        : tr(
            'মজুদ ${pdAmount(onHand, bengali: bn)}',
            'In stock ${pdAmount(onHand, bengali: false)}',
          );
    return PdLineRow(
      leading: RationCheck(on: ticked),
      label: feed.label(bn),
      note: note,
      onTap: () => c.includeFeed(feed.code, !ticked),
      value: own
          ? null
          : price == null
          ? null
          : '৳ ${bn ? pdDigits(_money(price)) : _money(price)}',
    );
  }

  String _money(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);

  // ------------------------------------------------------------ page 12

  Widget _compare(RationResult result) {
    final animal = c.animal;
    final selected =
        result.optionFor(tier) ??
        result.optionFor(result.recommended) ??
        result.options.first;
    final chosen = selected.tier!;
    tier = chosen;
    return PdPage(
      title: tr('রেশন বানান', 'Create a ration'),
      onBack: back,
      footer: PdStickyFooter(
        child: Row(
          children: [
            Expanded(
              child: PdButton(
                label: tr('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: c.busy ? null : previous,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PdButton(
                label: tr(
                  '${tierTitle(chosen, tr)} রেশন নিন',
                  'Take the ${tierTitle(chosen, tr).toLowerCase()} ration',
                ),
                icon: Icons.check_circle_outline_rounded,
                onPressed: c.busy ? null : () => openDetail(chosen),
              ),
            ),
          ],
        ),
      ),
      children: [
        RationStepHead(
          title: tr('আপনার পছন্দের রেশন বাছুন', 'Choose your ration'),
          step: 5,
          tr: tr,
        ),
        if (animal != null)
          RationAnimalTile(
            animal: animal,
            weight: c.weight,
            tr: tr,
            loader: c.api.auth.animalPhoto,
          ),
        for (final option in result.options)
          _tierCard(option, recommended: option.tier == result.recommended),
        PdBanner(
          message: tr(
            'সবগুলোই ${c.animalName}র ওজন আর আপনার বাছা খাবার দিয়ে হিসাব করা।',
            'Each one is worked out from ${c.animalName}’s weight and the feeds you chose.',
          ),
          tone: PdTone.neutral,
        ),
      ],
    );
  }

  Widget _tierCard(RationOption option, {required bool recommended}) {
    final t = option.tier!;
    final isSelected = (tier ?? recommended) == t;
    final roughage = option.roughage;
    final concentrate = option.concentrate;
    return PdCard(
      selected: isSelected,
      onTap: () => setState(() => tier = t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: RationRadio(on: isSelected),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tierTitle(t, tr),
                          style: const TextStyle(
                            fontSize: 18,
                            height: 26 / 18,
                            fontWeight: FontWeight.w700,
                            color: PdColors.ink,
                          ),
                        ),
                        if (recommended)
                          PdStatusChip(tr('সুষম', 'Balanced'), tone: PdTone.ok),
                      ],
                    ),
                    Text(
                      tierNote(t, tr),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rationMoney(option.dailyCost),
                    style: const TextStyle(
                      fontSize: 21,
                      height: 28 / 21,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  Text(
                    tr('দিনে', 'per day'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (roughage != null && concentrate != null) ...[
            const SizedBox(height: 10),
            _miniBar(roughage, concentrate),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      'ঘাস-খড় ${_percent(roughage)}',
                      'Roughage ${_percent(roughage)}',
                    ),
                    style: _metaStyle,
                  ),
                ),
                Text(
                  tr(
                    'দানাদার ${_percent(concentrate)}',
                    'Concentrate ${_percent(concentrate)}',
                  ),
                  style: _metaStyle,
                ),
              ],
            ),
          ],
          if (option.pros.isNotEmpty || option.cons.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final line in [...option.pros, ...option.cons])
              Text(
                line,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: PdColors.softInk,
                ),
              ),
          ],
          const SizedBox(height: 10),
          PdButton(
            label: tr('খাবারের তালিকা দেখুন', 'See the feed list'),
            icon: Icons.receipt_long_rounded,
            kind: PdButtonKind.outline,
            small: true,
            onPressed: () => openDetail(t),
          ),
        ],
      ),
    );
  }

  static const _metaStyle = TextStyle(
    fontSize: 13.5,
    height: 20 / 13.5,
    color: PdColors.muted,
  );

  String _percent(double value) {
    final text = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1);
    return '${bn ? pdDigits(text) : text}%';
  }

  Widget _miniBar(double roughage, double concentrate) {
    final total = roughage + concentrate;
    final share = total <= 0 ? 0.5 : roughage / total;
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Row(
        children: [
          Expanded(
            flex: (share * 1000).round().clamp(1, 999),
            child: Container(height: 10, color: PdColors.okBar),
          ),
          Expanded(
            flex: ((1 - share) * 1000).round().clamp(1, 999),
            child: Container(height: 10, color: PdColors.accent),
          ),
        ],
      ),
    );
  }
}

class _Purpose {
  const _Purpose(
    this.code,
    this.bnTitle,
    this.enTitle,
    this.bnNote,
    this.enNote,
    this.icon,
  );
  final String code, bnTitle, enTitle, bnNote, enNote;
  final IconData icon;
  String title(RationCopy tr) => tr(bnTitle, enTitle);
  String note(RationCopy tr) => tr(bnNote, enNote);
}
