import 'package:material_ui/material_ui.dart';

import '../../pd_ui/pd_ui.dart';
import '../models/ration_models.dart';
import '../widgets/ration_widgets.dart';

String rationNumber(double? n) => n == null
    ? '—'
    : rationBengaliNumber(n.toStringAsFixed(n == n.truncateToDouble() ? 0 : 1));
String rationMoney(double? n) => n == null ? '—' : '৳ ${rationNumber(n)}';

/// Feed classes the ration page shows under "ঘাস ও খড়".
const rationRoughageClasses = {
  'GREEN_FODDER',
  'SILAGE',
  'DRY_ROUGHAGE',
  'ROUGHAGE',
};

/// Short nutrient code shown beside the Bengali name (design page 13).
const _nutrientCodes = {
  'me': 'ME',
  'tdn': 'TDN',
  'cp': 'CP',
  'ndf': 'NDF',
  'ca': 'Ca',
  'p': 'P',
};

class RationResultPage extends StatefulWidget {
  const RationResultPage({
    required this.result,
    required this.animalName,
    required this.animalDescription,
    required this.tr,
    required this.onSave,
    this.onDraft,
    this.onProduct,
    this.tier,
    this.animal,
    this.weight,
    this.loader,
    super.key,
  });
  final RationResult result;
  final String animalName, animalDescription;
  final RationCopy tr;
  final Future<void> Function(RationTier tier) onSave;
  final Future<void> Function(RationTier tier)? onDraft;
  final ValueChanged<String>? onProduct;
  final RationTier? tier;
  final Json? animal, weight;
  final PdPhotoLoader? loader;
  @override
  State<RationResultPage> createState() => _RationResultPageState();
}

class _RationResultPageState extends State<RationResultPage> {
  RationTier? selected;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final recommended = widget.result.recommended;
    selected =
        widget.tier ??
        (widget.result.options.any((o) => o.tier == recommended)
            ? recommended
            : widget.result.options.isEmpty
            ? null
            : widget.result.options.first.tier);
  }

  String tr(String bn, String en) => widget.tr(bn, en);
  bool get bn => rationIsBn(widget.tr);

  Future<void> submit(bool draft) async {
    if (selected == null || busy) return;
    setState(() => busy = true);
    try {
      await (draft ? widget.onDraft! : widget.onSave)(selected!);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  RationOption? get option =>
      widget.result.optionFor(selected) ??
      widget.result.options.where((o) => o.tier == selected).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final animal = widget.animal;
    final current = option;
    final meals = objectsOf(current?.meals['meals']).length;
    return PdPage(
      title: selected == null
          ? tr('আপনার রেশন', 'Your ration')
          : '${tierTitle(selected!, widget.tr)} ${tr('রেশন', 'ration')}',
      subtitle: animal == null
          ? widget.animalDescription
          : [
              widget.animalName,
              rationAnimalTag(animal),
            ].where((v) => v.isNotEmpty).join(' · '),
      footer: PdStickyFooter(
        child: Row(
          children: [
            if (widget.onDraft != null) ...[
              Expanded(
                child: PdButton(
                  label: tr('রেখে দিন', 'Save draft'),
                  kind: PdButtonKind.outline,
                  onPressed: busy || selected == null
                      ? null
                      : () => submit(true),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: PdButton(
                label: tr('এই রেশন চালু করুন', 'Save this ration'),
                icon: Icons.check_circle_outline_rounded,
                busy: busy,
                onPressed: selected == null ? null : () => submit(false),
              ),
            ),
          ],
        ),
      ),
      children: [
        if (animal != null)
          RationAnimalTile(
            animal: animal,
            weight: widget.weight,
            tr: widget.tr,
            loader: widget.loader,
          )
        else
          PdCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.animalName,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 23 / 16,
                    fontWeight: FontWeight.w700,
                    color: PdColors.ink,
                  ),
                ),
                if (widget.animalDescription.trim().isNotEmpty)
                  Text(widget.animalDescription, style: _meta),
              ],
            ),
          ),
        if (current != null) _totals(current, meals),
        ..._group(
          tr('ঘাস ও খড়', 'Roughage'),
          current?.lines.where((l) => _isRoughage(l)).toList() ?? const [],
        ),
        ..._group(
          tr('দানাদার', 'Concentrate'),
          current?.lines.where((l) => !_isRoughage(l)).toList() ?? const [],
        ),
        if (current != null) _products(),
        ..._nutrition(),
        PdNotice(
          title: tr('৭ দিনে ধীরে ধীরে শুরু করুন', 'Start slowly over 7 days'),
          body: tr(
            'প্রথম দিন থেকেই পুরো দানাদার দেবেন না। প্রতিদিন কতটুকু, অ্যাপ বলে দেবে।',
            'Do not give the whole concentrate on the first day. The app tells you how much each day.',
          ),
          tone: PdTone.warn,
        ),
        PdBanner(
          message: tr(
            'গুরুতর অসুস্থ প্রাণীর জন্য রেশনের আগে ডাক্তারকে দেখান। দানাদার বদলানোর সময় লকের নিয়ম প্রযোজ্য।',
            'Consult a veterinarian for seriously ill animals. Concentrate changes may be locked.',
          ),
          tone: PdTone.neutral,
        ),
        for (final warning in widget.result.productWarnings)
          if (textOf(warning['messageBn']) != null)
            PdBanner(message: textOf(warning['messageBn'])!, tone: PdTone.warn),
      ],
    );
  }

  static const _meta = TextStyle(
    fontSize: 13.5,
    height: 20 / 13.5,
    color: PdColors.muted,
  );

  bool _isRoughage(RationLine line) =>
      line.klass == null || rationRoughageClasses.contains(line.klass);

  Widget _totals(RationOption current, int meals) => PdCard(
    flush: true,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: PdColors.rowLine)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: _TotalCell(
                value: pdAmount(current.totalAsFed, bengali: bn),
                label: tr('সারা দিনে', 'Per day'),
              ),
            ),
            Expanded(
              child: _TotalCell(
                value: rationMoney(current.dailyCost),
                label: tr('দিনের খরচ', 'Daily cost'),
              ),
            ),
            if (meals > 0)
              Expanded(
                child: _TotalCell(
                  value: tr(
                    '${pdDigits('$meals', bengali: bn)} বেলা',
                    '$meals meals',
                  ),
                  label: tr('ভাগ করে', 'Split'),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _group(String title, List<RationLine> lines) {
    if (lines.isEmpty) return const [];
    return [
      PdSectionTitle(title),
      PdCard(
        flush: true,
        child: Column(
          children: [
            for (var i = 0; i < lines.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, thickness: 1, color: PdColors.rowLine),
              PdLineRow(
                label: lines[i].label(bn),
                value: pdAmount(lines[i].asFedKg, bengali: bn),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _products() {
    final products = widget.result.fixedProducts;
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (var i = 0; i < products.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: PdColors.rowLine,
                  ),
                _productRow(products[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _productRow(Json product) {
    final code = textOf(product['code']);
    final grams = numberOf(product['gramsPerDay']);
    return PdLineRow(
      label: textOf(product['nameBn']) ?? code ?? '',
      note: tr('প্রাণী ডাক্তার পণ্য', 'PraniDoctor product'),
      value: grams == null
          ? null
          : '${pdDigits(grams.round().toString(), bengali: bn)} ${tr('গ্রাম', 'g')}',
      onTap: code != null && widget.onProduct != null
          ? () => widget.onProduct!(code)
          : null,
    );
  }

  List<Widget> _nutrition() {
    final tier = selected;
    if (tier == null) return const [];
    final rows = objectsOf(widget.result.nutrition(tier)?['rows']);
    if (rows.isEmpty) return const [];
    return [
      PdSectionTitle(tr('শরীরের চাহিদা মিটছে?', 'Does it meet the needs?')),
      PdCard(
        flush: true,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, thickness: 1, color: PdColors.rowLine),
              _nutrientRow(rows[i]),
            ],
          ],
        ),
      ),
      Text(
        tr('কালো দাগ পর্যন্ত থাকা দরকার।', 'Reach the black marker.'),
        style: _meta,
      ),
    ];
  }

  Widget _nutrientRow(Json row) {
    final state = textOf(row['state']) ?? '';
    final achieved = numberOf(row['achieved']);
    final scale =
        numberOf(row['stdMax']) ??
        numberOf(row['requiredMax']) ??
        numberOf(row['stdIdeal']) ??
        achieved;
    final min = numberOf(row['requiredMin']) ?? numberOf(row['stdMin']);
    final key = textOf(row['nutrient']) ?? '';
    return PdNutrientBar(
      label: textOf(row['labelBn']) ?? textOf(row['nutrient']) ?? '',
      code: _nutrientCodes[key] ?? '',
      tone: switch (state) {
        'LOW' => PdTone.error,
        'HIGH' => PdTone.warn,
        _ => PdTone.ok,
      },
      toneLabel: switch (state) {
        'LOW' => tr('কম', 'Low'),
        'HIGH' => tr('বেশি', 'High'),
        'OK' => tr('ঠিক আছে', 'OK'),
        _ => null,
      },
      valuePercent: achieved == null || scale == null || scale <= 0
          ? null
          : (achieved / scale * 100).clamp(0, 100).toDouble(),
      minPercent: min == null || scale == null || scale <= 0
          ? null
          : (min / scale * 100).clamp(0, 100).toDouble(),
    );
  }
}

class _TotalCell extends StatelessWidget {
  const _TotalCell({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 16,
          height: 23 / 16,
          fontWeight: FontWeight.w700,
          color: PdColors.ink,
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          color: PdColors.muted,
        ),
      ),
    ],
  );
}

/// Shown when the engine cannot build a ration from the chosen feeds
/// (design: advice page). Unchanged apart from living beside the v2 result.
class NoRationPage extends StatefulWidget {
  const NoRationPage({
    required this.advice,
    required this.animalName,
    required this.description,
    required this.catalogue,
    required this.tr,
    required this.onAdd,
    required this.onChoose,
    required this.onTarget,
    super.key,
  });
  final RationAdvice? advice;
  final String animalName, description;
  final List<FeedIngredient> catalogue;
  final RationCopy tr;
  final Future<void> Function(List<String>) onAdd;
  final VoidCallback onChoose, onTarget;
  @override
  State<NoRationPage> createState() => _NoRationPageState();
}

class _NoRationPageState extends State<NoRationPage> {
  final selected = <String>{};
  bool busy = false;
  @override
  void initState() {
    super.initState();
    selected.addAll(
      (widget.advice?.feeds ?? [])
          .map((f) => textOf(f['code']))
          .whereType<String>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final target = widget.advice?.kind == 'TARGET_TOO_HIGH';
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(tr('আপনার রেশন', 'Your ration')),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                RationAnimalCard(
                  name: widget.animalName,
                  description: widget.description,
                ),
                const SizedBox(height: 16),
                RationStateCard(
                  title: target
                      ? tr('দুধের লক্ষ্য বেশি', 'Milk target is too high')
                      : tr(
                          'এই খাবার দিয়ে রেশন হচ্ছে না',
                          'No ration with these feeds',
                        ),
                  message: target && widget.advice?.maxMilk != null
                      ? '${tr('সম্ভব সর্বোচ্চ দুধ', 'Maximum feasible milk')}: ${rationNumber(widget.advice!.maxMilk)} kg/day'
                      : widget.advice?.messageBn ??
                            tr(
                              'অন্য খাবার বেছে আবার চেষ্টা করুন।',
                              'Choose other feeds and retry.',
                            ),
                  icon: Icons.warning_amber_rounded,
                  tone: RationTone.warning,
                ),
                if (!target && (widget.advice?.feeds.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 16),
                  RationCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('এগুলো যোগ করুন', 'Add these feeds'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final feed in widget.advice!.feeds)
                          Builder(
                            builder: (context) {
                              final code = textOf(feed['code']) ?? '';
                              final matches = widget.catalogue.where(
                                (f) => f.code == code,
                              );
                              final price = matches.isEmpty
                                  ? null
                                  : matches.first.price;
                              return CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: selected.contains(code),
                                title: Text(textOf(feed['nameBn']) ?? code),
                                subtitle: Text(
                                  price == null
                                      ? textOf(feed['klass']) ?? ''
                                      : '${rationMoney(price)}/kg',
                                ),
                                onChanged: busy
                                    ? null
                                    : (v) => setState(
                                        () => v == true
                                            ? selected.add(code)
                                            : selected.remove(code),
                                      ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (target)
                  RationButton(
                    tr('লক্ষ্য যাচাই করুন', 'Review target'),
                    onPressed: widget.onTarget,
                  )
                else if (widget.advice?.kind == 'ADD_FEEDS')
                  RationButton(
                    tr(
                      'ভাণ্ডারে যোগ করে আবার হিসাব করুন',
                      'Add to library and calculate again',
                    ),
                    onPressed: busy || selected.isEmpty
                        ? null
                        : () async {
                            setState(() => busy = true);
                            try {
                              await widget.onAdd(selected.toList());
                            } finally {
                              if (mounted) setState(() => busy = false);
                            }
                          },
                  ),
                RationButton(
                  tr('অন্য খাবার বাছুন', 'Choose other feeds'),
                  kind: RationButtonKind.outline,
                  onPressed: widget.onChoose,
                ),
                Text(
                  tr(
                    'যোগ করা খাবার খামারের খাদ্য-ভাণ্ডারে সংরক্ষিত হবে।',
                    'Added feeds are saved to the farm library.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
