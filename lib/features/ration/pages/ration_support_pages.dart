import 'package:material_ui/material_ui.dart';

import '../../pd_ui/pd_ui.dart';
import '../models/ration_models.dart';
import '../state/ration_controller.dart';
import '../widgets/ration_widgets.dart';

double? rationInputNumber(String value) {
  final normalized = value.trim().replaceAllMapped(
    RegExp('[০-৯]'),
    (m) => (m[0]!.codeUnitAt(0) - 0x09e6).toString(),
  );
  final n = double.tryParse(normalized);
  return n != null && n.isFinite ? n : null;
}

/// The concentrate lock, explained (design page 15).
Future<void> showRationLockInfo(
  BuildContext context,
  RationCopy tr, {
  String? until,
}) => showPdSheet<void>(
  context: context,
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PdIconTile(icon: Icons.lock_clock_rounded, tone: PdTone.warn),
      const SizedBox(height: 10),
      Text(
        tr('এখন দানাদার বদলানো যাবে না', 'Concentrate cannot be changed now'),
        style: const TextStyle(
          fontSize: 18,
          height: 26 / 18,
          fontWeight: FontWeight.w700,
          color: PdColors.ink,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        until == null
            ? tr(
                'দানাদার ঠিক করার পর কিছুদিন একই রাখলে গরুর পেট মানিয়ে নেয়।',
                'Keeping the concentrate unchanged for a while lets the rumen adapt.',
              )
            : tr(
                'দানাদার ঠিক করার পর কিছুদিন একই রাখলে গরুর পেট মানিয়ে নেয়। বদলানো যাবে ${pdDate(until, bengali: rationIsBn(tr))} থেকে।',
                'Keeping the concentrate unchanged lets the rumen adapt. It can be changed from ${pdDate(until, bengali: false)}.',
              ),
        style: const TextStyle(
          fontSize: 14.5,
          height: 22 / 14.5,
          color: PdColors.softInk,
        ),
      ),
      const SizedBox(height: 12),
      PdNotice(
        title: tr('জরুরি হলে জানান', 'Tell us if it is urgent'),
        body: tr(
          'খাবার শেষ হয়ে গেলে বা গরু না খেলে কারণ লিখে পাঠান। অনুমোদন না আসা পর্যন্ত আগের রেশন চলবে।',
          'If the feed runs out or the animal stops eating, send the reason. The old ration continues until it is approved.',
        ),
        tone: PdTone.error,
      ),
      const SizedBox(height: 12),
      PdButton(
        label: tr('জরুরি বদলের কারণ লিখুন', 'Write the emergency reason'),
        icon: Icons.report_outlined,
        onPressed: () async {
          final reason = await emergencyDialog(context, tr);
          if (reason != null && context.mounted) Navigator.of(context).pop();
        },
      ),
      const SizedBox(height: 8),
      PdButton(
        label: tr('ঠিক আছে, বুঝেছি', 'Okay, understood'),
        kind: PdButtonKind.outline,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  ),
);

/// Page 09: scale or tape, with the server's own tape estimate.
class RationWeightPage extends StatefulWidget {
  const RationWeightPage({
    required this.controller,
    required this.tr,
    super.key,
  });
  final RationController controller;
  final RationCopy tr;
  @override
  State<RationWeightPage> createState() => _RationWeightPageState();
}

class _RationWeightPageState extends State<RationWeightPage> {
  final kgField = TextEditingController();
  final girthField = TextEditingController();
  final lengthField = TextEditingController();
  int mode = 0;
  Json? estimate;
  bool previewing = false;
  String? error;

  @override
  void dispose() {
    kgField.dispose();
    girthField.dispose();
    lengthField.dispose();
    super.dispose();
  }

  String tr(String bn, String en) => widget.tr(bn, en);
  bool get bn => rationIsBn(widget.tr);
  double? get girthCm => _cm(girthField.text);
  double? get lengthCm => _cm(lengthField.text);
  double? get estimateKg => numberOf(estimate?['kg']);

  /// The farm's weight form measures in inches; the server wants centimetres.
  static double? _cm(String text) {
    final inches = rationInputNumber(text);
    return inches == null || inches <= 0 ? null : inches * 2.54;
  }

  Future<void> refreshEstimate() async {
    final girth = girthCm, length = lengthCm;
    if (girth == null || length == null) {
      if (estimate != null) setState(() => estimate = null);
      return;
    }
    setState(() => previewing = true);
    final data = await widget.controller.previewTape(girth, length);
    if (!mounted) return;
    setState(() {
      previewing = false;
      estimate = data?['estimate'] is Map ? objectOf(data!['estimate']) : data;
    });
  }

  Future<void> save() async {
    final controller = widget.controller;
    setState(() => error = null);
    final kg = mode == 0 ? rationInputNumber(kgField.text) : estimateKg;
    final girth = girthCm, length = lengthCm;
    if (kg == null || kg <= 0) {
      setState(
        () => error = tr('মাপা ওজন লিখুন।', 'Enter the measured weight.'),
      );
      return;
    }
    var ok = mode == 0
        ? await controller.recordWeight(kg)
        : await controller.recordTape(
            kg,
            heartGirthCm: girth!,
            bodyLengthCm: length!,
          );
    if (!mounted) return;
    if (!ok && controller.weightJump) {
      final confirmed = await _confirmJump();
      if (confirmed && mounted) {
        ok = mode == 0
            ? await controller.recordWeight(kg, acknowledge: true)
            : await controller.recordTape(
                kg,
                heartGirthCm: girth!,
                bodyLengthCm: length!,
                acknowledge: true,
              );
      }
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(
        () => error =
            controller.failure?.bn ??
            tr('ওজন যাচাই করুন।', 'Check the weight.'),
      );
    }
  }

  Future<bool> _confirmJump() async {
    final answer = await showPdSheet<bool>(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('ওজনের পরিবর্তন যাচাই করুন', 'Verify weight change'),
            style: const TextStyle(
              fontSize: 17,
              height: 24 / 17,
              fontWeight: FontWeight.w700,
              color: PdColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'শেষ ওজনের তুলনায় পরিবর্তন বেশি। মাপটি আবার যাচাই করে নিশ্চিত করুন।',
              'The change from the last weight is large. Check the measurement before confirming.',
            ),
            style: const TextStyle(
              fontSize: 14.5,
              height: 22 / 14.5,
              color: PdColors.softInk,
            ),
          ),
          const SizedBox(height: 12),
          PdButton(
            label: tr('নিশ্চিত করুন', 'Confirm'),
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 8),
          PdButton(
            label: tr('বাতিল', 'Cancel'),
            kind: PdButtonKind.outline,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
    return answer == true;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final animal = widget.controller.animal;
      final saving = widget.controller.busy;
      return PdPage(
        title: tr('ওজন লিখুন', 'Enter the weight'),
        footer: PdStickyFooter(
          child: PdButton(
            label: tr('ওজন সংরক্ষণ করুন', 'Save the weight'),
            icon: Icons.check_rounded,
            busy: saving,
            onPressed: saving ? null : save,
          ),
        ),
        children: [
          if (animal != null) RationAnimalTile(animal: animal, tr: widget.tr),
          PdSegmented(
            values: [
              tr('স্কেলে মাপা', 'On a scale'),
              tr('ফিতা দিয়ে', 'With a tape'),
            ],
            index: mode,
            onChanged: (i) => setState(() {
              mode = i;
              error = null;
            }),
          ),
          if (mode == 0)
            _field(
              label: tr('ওজন', 'Weight'),
              unit: tr('কেজি', 'kg'),
              field: kgField,
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _field(
                    label: tr('বুকের বেড়', 'Heart girth'),
                    unit: tr('ইঞ্চি', 'inch'),
                    field: girthField,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    label: tr('শরীরের দৈর্ঘ্য', 'Body length'),
                    unit: tr('ইঞ্চি', 'inch'),
                    field: lengthField,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _guide('assets/images/animals/guide-girth.jpg'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _guide('assets/images/animals/guide-length.jpg'),
                ),
              ],
            ),
            PdCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('ফিতার মাপে ওজন প্রায়', 'Tape estimate'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: PdColors.muted,
                          ),
                        ),
                        Text(
                          previewing && estimateKg == null
                              ? '…'
                              : pdAmount(estimateKg, bengali: bn),
                          style: const TextStyle(
                            fontSize: 28,
                            height: 38 / 28,
                            fontWeight: FontWeight.w700,
                            color: PdColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (estimateKg != null)
                    PdStatusChip(
                      tr('আনুমানিক', 'Approximate'),
                      tone: PdTone.warn,
                    ),
                ],
              ),
            ),
          ],
          PdNotice(
            title: tr('কীভাবে মাপবেন', 'How to measure'),
            body: tr(
              'সকালে খালি পেটে, গরু সোজা দাঁড়ানো অবস্থায় মাপুন।',
              'Measure in the morning before feeding, with the animal standing straight.',
            ),
            tone: PdTone.neutral,
          ),
          if (error != null) PdBanner(message: error!, tone: PdTone.error),
        ],
      );
    },
  );

  Widget _field({
    required String label,
    required String unit,
    required TextEditingController field,
  }) => Column(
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
      TextField(
        controller: field,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(
          fontSize: 18,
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
        onChanged: (_) {
          if (mode == 1) refreshEstimate();
        },
      ),
    ],
  );

  Widget _guide(String path) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Image.asset(
      path,
      height: 96,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}

/// Pages 14 and 15: the ration that is running now.
class RationActivePage extends StatefulWidget {
  const RationActivePage({
    required this.controller,
    required this.tr,
    required this.onRecalculate,
    super.key,
  });
  final RationController controller;
  final RationCopy tr;
  final VoidCallback onRecalculate;
  @override
  State<RationActivePage> createState() => _RationActivePageState();
}

class _RationActivePageState extends State<RationActivePage> {
  ActiveRation? active;
  bool failed = false;
  bool showAll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  String tr(String bn, String en) => widget.tr(bn, en);
  bool get bn => rationIsBn(widget.tr);

  Future<void> load() async {
    final id = widget.controller.animalId;
    if (id == null) return;
    setState(() {
      active = null;
      failed = false;
    });
    try {
      final a = await widget.controller.run(
        () => widget.controller.api.active(id),
      );
      if (mounted && a != null) setState(() => active = a);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  /// Day N of the seven-day changeover, from the plan's own start date.
  int? get changeoverDay {
    final from = DateTime.tryParse(active?.validFrom ?? '');
    if (from == null) return null;
    final days = DateTime.now().difference(from).inDays + 1;
    return days.clamp(1, 7);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final a = active;
      final animal = widget.controller.animal;
      return PdPage(
        title: tr('চলতি রেশন', 'Current ration'),
        subtitle: animal == null
            ? null
            : [
                widget.controller.animalName,
                rationAnimalTag(animal),
              ].where((v) => v.isNotEmpty).join(' · '),
        onBack: () => Navigator.of(context).maybePop(),
        footer: PdStickyFooter(
          child: PdButton(
            label: tr('নতুন করে হিসাব করুন', 'Recalculate'),
            icon: Icons.refresh_rounded,
            kind: PdButtonKind.outline,
            onPressed: widget.onRecalculate,
          ),
        ),
        children: [
          if (animal != null)
            RationAnimalTile(
              animal: animal,
              weight: widget.controller.weight,
              tr: widget.tr,
              loader: widget.controller.api.auth.animalPhoto,
            ),
          if (widget.controller.animalId == null)
            PdEmpty(
              title: tr('সেশন শেষ হয়েছে।', 'Session ended.'),
              icon: Icons.lock_outline_rounded,
            )
          else if (failed)
            PdEmpty(
              title: tr('দেখানো যায়নি', 'Could not load'),
              body: tr('আবার চেষ্টা করুন।', 'Try again.'),
              icon: Icons.error_outline_rounded,
              actionLabel: tr('আবার চেষ্টা', 'Retry'),
              onAction: load,
            )
          else if (a == null)
            PdLoading(label: tr('রেশন আনছি…', 'Loading the ration…'))
          else if (a.plan == null)
            PdEmpty(
              title: tr('চালু রেশন নেই', 'No active ration'),
              body: tr('নতুন রেশন তৈরি করুন।', 'Create a new ration.'),
              icon: Icons.info_outline_rounded,
              actionLabel: tr('রেশন তৈরি', 'Create a ration'),
              onAction: widget.onRecalculate,
            )
          else if (a.suspended)
            PdEmpty(
              title: tr('রেশন স্থগিত', 'Ration suspended'),
              body: a.reasons.isEmpty
                  ? tr(
                      'সার্ভারের কারণে রেশন স্থগিত। ডাক্তার বা খাদ্য বিশেষজ্ঞের পরামর্শ নিন।',
                      'Ration suspended by server review. Contact a veterinarian or nutrition specialist.',
                    )
                  : a.reasons.join('\n'),
              icon: Icons.pause_circle_outline_rounded,
              actionLabel: tr('নতুন রেশন বানান', 'Create new ration'),
              onAction: widget.onRecalculate,
            )
          else ...[
            if (a.severity == 'SOFT' || a.severity == 'HARD')
              PdNotice(
                title: tr('পুনর্মূল্যায়ন দরকার', 'Review required'),
                body: a.reasons.isEmpty
                    ? tr(
                        'ওজন বা খাবারের হিসাব বদলেছে।',
                        'The weight or feed figures have changed.',
                      )
                    : a.reasons.join('\n'),
                tone: PdTone.warn,
              ),
            if (a.changeover) _changeover(),
            PdSectionTitle(
              tr('আজ কোন বেলায় কী', 'What to give, when'),
              action: tr('পুরো তালিকা', 'Full list'),
              onAction: () => setState(() => showAll = !showAll),
            ),
            for (final meal in a.meals.list) _mealCard(meal),
            PdCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PdIconTile(
                        icon: Icons.info_outline_rounded,
                        tone: PdTone.warn,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(
                                'দানাদার এখন বদলাবেন না',
                                'Do not change the concentrate now',
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                height: 23 / 16,
                                fontWeight: FontWeight.w700,
                                color: PdColors.ink,
                              ),
                            ),
                            Text(
                              tr(
                                'ঘন ঘন বদলালে পেটের সমস্যা হতে পারে',
                                'Changing it often can upset the rumen',
                              ),
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                color: PdColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: tr('লকের নিয়ম', 'Lock rules'),
                        onPressed: () => showRationLockInfo(
                          context,
                          widget.tr,
                          until: a.locked ? a.lockedUntil : null,
                        ),
                        icon: const Icon(
                          Icons.lock_outline_rounded,
                          color: PdColors.muted,
                        ),
                      ),
                    ],
                  ),
                  if (a.locked)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PdButton(
                        label: tr('বিস্তারিত', 'Details'),
                        kind: PdButtonKind.outline,
                        small: true,
                        onPressed: () => showRationLockInfo(
                          context,
                          widget.tr,
                          until: a.lockedUntil,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            PdBanner(
              message: tr(
                'গুরুতর অসুস্থ প্রাণীর জন্য রেশনের আগে ডাক্তারকে দেখান। দানাদার বদলানোর সময় লকের নিয়ম প্রযোজ্য।',
                'Consult a veterinarian for seriously ill animals. Concentrate changes may be locked.',
              ),
              tone: PdTone.neutral,
            ),
          ],
        ],
      );
    },
  );

  Widget _changeover() {
    final day = changeoverDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PdNotice(
          title: day == null
              ? tr('ধীরে ধীরে খাবার বদলান', 'Change the feed gradually')
              : tr(
                  'নতুন রেশন শুরুর ${pdDigits('$day', bengali: bn)}য় দিন',
                  'Day $day of the new ration',
                ),
          body: tr(
            '৭ দিনের মধ্যে ধীরে ধীরে পুরো মাত্রায় যাবে।',
            'It reaches the full amount within seven days.',
          ),
          tone: PdTone.info,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: (day ?? 1) / 7,
              minHeight: 10,
              backgroundColor: PdColors.barBg,
              color: PdColors.infoInk,
            ),
          ),
        ),
      ],
    );
  }

  Widget _mealCard(Json meal) {
    final label = textOf(meal['labelBn']) ?? '';
    final from = textOf(meal['from']) ?? '';
    final to = textOf(meal['to']) ?? '';
    final total = numberOf(meal['totalAsFedKg']);
    final items = objectsOf(meal['items']);
    final tips = stringsOf(meal['tipsBn']);
    final tone = _mealTone(from, to);
    return PdCard(
      flush: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                PdIconTile(
                  icon: tone == PdTone.warn
                      ? Icons.schedule_rounded
                      : tone == PdTone.ok
                      ? Icons.check_circle_outline_rounded
                      : Icons.nightlight_round,
                  tone: tone,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 23 / 16,
                          fontWeight: FontWeight.w700,
                          color: PdColors.ink,
                        ),
                      ),
                      Text(
                        tr(
                          '${pdDigits(from, bengali: bn)}টা–${pdDigits(to, bengali: bn)}টা · মোট ${pdAmount(total, bengali: bn)}',
                          '$from–$to · total ${pdAmount(total, bengali: false)}',
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 20 / 13.5,
                          color: PdColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (tone == PdTone.warn)
                  PdStatusChip(tr('এখন দিন', 'Give now'), tone: PdTone.warn)
                else if (tone == PdTone.neutral)
                  PdStatusChip(tr('পরে', 'Later')),
              ],
            ),
          ),
          if (showAll || tone == PdTone.warn)
            for (final item in items)
              PdLineRow(
                label: textOf(item['nameBn']) ?? textOf(item['code']) ?? '',
                value: pdAmount(numberOf(item['asFedKg']), bengali: bn),
              ),
          if (showAll && tips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Text(
                tips.join(' · '),
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: PdColors.softInk,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The server's own meal windows decide what is due now.
  PdTone _mealTone(String from, String to) {
    int? minutes(String value) {
      final parts = value.split(':');
      if (parts.length < 2) return null;
      final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
      return h == null || m == null ? null : h * 60 + m;
    }

    final start = minutes(from), end = minutes(to);
    if (start == null || end == null) return PdTone.neutral;
    final now = DateTime.now();
    final current = now.hour * 60 + now.minute;
    if (current >= start && current <= end) return PdTone.warn;
    if (current < start) return PdTone.neutral;
    return PdTone.ok;
  }
}

/// Page 16: one PraniDoctor product, as the server describes it.
class RationProductPage extends StatefulWidget {
  const RationProductPage({
    required this.controller,
    required this.code,
    required this.tr,
    this.gramsPerDay,
    this.animalName,
    super.key,
  });
  final RationController controller;
  final String code;
  final RationCopy tr;
  final double? gramsPerDay;
  final String? animalName;
  @override
  State<RationProductPage> createState() => _RationProductPageState();
}

class _RationProductPageState extends State<RationProductPage> {
  late final String? owner = widget.controller.userId();
  late Future<Json> product = widget.controller.api.product(widget.code);

  String tr(String bn, String en) => widget.tr(bn, en);
  bool get bn => rationIsBn(widget.tr);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => FutureBuilder<Json>(
      future: product,
      builder: (context, snapshot) {
        final item = snapshot.hasData
            ? objectOf(snapshot.data!['item'])
            : const <String, dynamic>{};
        final farmer = objectOf(item['farmer']);
        return PdPage(
          title: tr('পণ্যের বিস্তারিত', 'Product details'),
          children: [
            if (owner != widget.controller.userId())
              PdEmpty(
                title: tr('সেশন শেষ হয়েছে।', 'Session ended.'),
                icon: Icons.lock_outline_rounded,
              )
            else if (snapshot.hasError)
              PdEmpty(
                title: tr('দেখানো যায়নি', 'Could not load'),
                body: tr('আবার চেষ্টা করুন।', 'Try again.'),
                icon: Icons.error_outline_rounded,
                actionLabel: tr('আবার চেষ্টা', 'Retry'),
                onAction: () => setState(
                  () => product = widget.controller.api.product(widget.code),
                ),
              )
            else if (!snapshot.hasData)
              PdLoading(label: tr('পণ্য আনছি…', 'Loading the product…'))
            else ...[
              PdCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const PdIconTile(
                          icon: Icons.science_outlined,
                          tone: PdTone.warn,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                textOf(item['nameBn']) ?? widget.code,
                                style: const TextStyle(
                                  fontSize: 19,
                                  height: 27 / 19,
                                  fontWeight: FontWeight.w700,
                                  color: PdColors.ink,
                                ),
                              ),
                              Text(
                                tr(
                                  'প্রাণী ডাক্তার পণ্য · গুঁড়া',
                                  'PraniDoctor product · powder',
                                ),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 20 / 13.5,
                                  color: PdColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.gramsPerDay != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: PdColors.warnBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Text(
                                tr(
                                  '${widget.animalName ?? 'প্রাণীর'} দিনে লাগবে',
                                  'Per day for ${widget.animalName ?? 'the animal'}',
                                ),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: PdColors.warnInk,
                                ),
                              ),
                              Text(
                                '${pdDigits(widget.gramsPerDay!.round().toString(), bengali: bn)} ${tr('গ্রাম', 'g')}',
                                style: const TextStyle(
                                  fontSize: 28,
                                  height: 38 / 28,
                                  fontWeight: FontWeight.w700,
                                  color: PdColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (textOf(item['aimBn']) != null)
                _section(
                  Icons.track_changes_rounded,
                  PdTone.ok,
                  tr('কী কাজে লাগে', 'What it does'),
                  textOf(item['aimBn'])!,
                ),
              for (final line in stringsOf(farmer['howToFeedBn']))
                _section(
                  Icons.restaurant_rounded,
                  PdTone.ok,
                  tr('কীভাবে খাওয়াবেন', 'How to feed'),
                  line,
                ),
              if (textOf(farmer['storageBn']) != null)
                _section(
                  Icons.inventory_2_outlined,
                  PdTone.neutral,
                  tr('কোথায় রাখবেন', 'Where to keep it'),
                  textOf(farmer['storageBn'])!,
                ),
              for (final line in stringsOf(farmer['cautionsBn']))
                _section(
                  Icons.warning_amber_rounded,
                  PdTone.error,
                  tr('সাবধান', 'Caution'),
                  line,
                ),
              PdBanner(
                message: tr(
                  'এটি একা সব চাহিদা মেটায় না। ঘাস-খড় ও পরিষ্কার পানি আগের মতোই দিন।',
                  'This alone does not meet every need. Keep giving roughage and clean water.',
                ),
                tone: PdTone.neutral,
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _section(IconData icon, PdTone tone, String title, String body) =>
      PdCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PdIconTile(icon: icon, tone: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 23 / 16,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  Text(
                    body,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 21 / 14,
                      color: PdColors.softInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

Future<Json?> emergencyDialog(BuildContext context, RationCopy tr) async {
  String? reason;
  String note = '';
  return showPdSheet<Json>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('জরুরি বদলের কারণ', 'Emergency change reason'),
              style: const TextStyle(
                fontSize: 17,
                height: 24 / 17,
                fontWeight: FontWeight.w700,
                color: PdColors.ink,
              ),
            ),
            const SizedBox(height: 12),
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
            }.entries) ...[
              PdChoiceCard(
                title: entry.value,
                selected: reason == entry.key,
                trailing: RationRadio(on: reason == entry.key),
                onTap: () => set(() => reason = entry.key),
              ),
              const SizedBox(height: 8),
            ],
            if (reason == 'OTHER')
              TextField(
                decoration: InputDecoration(
                  labelText: tr('কারণ লিখুন', 'Write the reason'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => set(() => note = v),
              ),
            const SizedBox(height: 12),
            PdButton(
              label: tr('নিশ্চিত করুন', 'Confirm'),
              onPressed:
                  reason == null ||
                      (reason == 'OTHER' && note.trim().length < 5)
                  ? null
                  : () => Navigator.pop(context, {
                      'reason': reason,
                      if (note.isNotEmpty) 'noteBn': note.trim(),
                    }),
            ),
            const SizedBox(height: 8),
            PdButton(
              label: tr('বাতিল', 'Cancel'),
              kind: PdButtonKind.outline,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}
