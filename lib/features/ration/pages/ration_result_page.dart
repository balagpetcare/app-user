import 'package:material_ui/material_ui.dart';

import '../models/ration_models.dart';
import '../widgets/ration_widgets.dart';

String rationNumber(double? n) =>
    n == null ? '—' : n.toStringAsFixed(n == n.truncateToDouble() ? 0 : 1);
String rationMoney(double? n) => n == null ? '—' : '৳ ${rationNumber(n)}';

class RationResultPage extends StatefulWidget {
  const RationResultPage({
    required this.result,
    required this.animalName,
    required this.animalDescription,
    required this.tr,
    required this.onSave,
    this.onDraft,
    this.onProduct,
    super.key,
  });
  final RationResult result;
  final String animalName, animalDescription;
  final RationCopy tr;
  final Future<void> Function(RationTier tier) onSave;
  final Future<void> Function(RationTier tier)? onDraft;
  final ValueChanged<String>? onProduct;
  @override
  State<RationResultPage> createState() => _RationResultPageState();
}

class _RationResultPageState extends State<RationResultPage> {
  RationTier? selected;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final recommended = RationTierWire.parse(
      objectOf(widget.result.raw['rations'])['recommended'],
    );
    selected = widget.result.options.any((o) => o.tier == recommended)
        ? recommended
        : widget.result.options.isEmpty
        ? null
        : widget.result.options.first.tier;
  }

  Future<void> submit(bool draft) async {
    if (selected == null || busy) return;
    setState(() => busy = true);
    try {
      await (draft ? widget.onDraft! : widget.onSave)(selected!);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final t = Theme.of(context);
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
                  description: widget.animalDescription,
                  measuredAt:
                      textOf(
                            objectOf(widget.result.raw['weight'])['measuredAt'],
                          ) ==
                          null
                      ? null
                      : '${tr('ওজন মাপার তারিখ', 'Weight measured')}: ${textOf(objectOf(widget.result.raw['weight'])['measuredAt'])!.split('T').first}',
                ),
                const SizedBox(height: 16),
                Text(
                  tr('রেশন বেছে নিন', 'Choose a ration'),
                  style: t.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final option in widget.result.options) ...[
                  RationCard(
                    selected: selected == option.tier,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TierMark(option.tier!),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tierLabel(option.tier!, tr),
                                    style: t.textTheme.titleMedium,
                                  ),
                                  Text(
                                    tierName(option.tier!, tr),
                                    style: t.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    rationMoney(option.dailyCost),
                                    style: t.textTheme.titleLarge,
                                  ),
                                  Text(
                                    tr('প্রতিদিন', 'Per day'),
                                    style: t.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${tr('রুক্ষ', 'Roughage')} ${rationNumber(option.roughage)}% · ${tr('দানাদার', 'Concentrate')} ${rationNumber(option.concentrate)}%',
                          style: t.textTheme.bodyMedium,
                        ),
                        if (selected == option.tier) ...[
                          const SizedBox(height: 8),
                          RationStatus(
                            tr('বেছে নেওয়া হয়েছে', 'Selected'),
                            Icons.check,
                            tone: RationTone.success,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            tr(
                              'দৈনিক খাবার (যেমন আছে, কেজি)',
                              'Daily feed (as-fed, kg)',
                            ),
                            style: t.textTheme.titleSmall,
                          ),
                          for (final line in option.lines)
                            _ValueRow(
                              line.label(
                                Localizations.localeOf(context).languageCode ==
                                        'bn' ||
                                    tr('হ্যাঁ', 'না') == 'হ্যাঁ',
                              ),
                              rationNumber(line.asFedKg),
                            ),
                          for (final product
                              in widget.result.fixedProducts) ...[
                            const SizedBox(height: 8),
                            RationCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RationStatus(
                                    textOf(product['nameBn']) ??
                                        textOf(product['code']) ??
                                        '',
                                    Icons.science_outlined,
                                    tone: RationTone.warning,
                                  ),
                                  Text(
                                    '${rationNumber(numberOf(product['gramsPerDay']))} ${tr('গ্রাম/দিন', 'g/day')}',
                                  ),
                                  if (widget.onProduct != null &&
                                      textOf(product['code']) != null)
                                    RationButton(
                                      tr('বিস্তারিত', 'Details'),
                                      kind: RationButtonKind.text,
                                      onPressed: () => widget.onProduct!(
                                        product['code'] as String,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          for (final warning in widget.result.productWarnings)
                            if (textOf(warning['messageBn']) != null)
                              Text(textOf(warning['messageBn'])!),
                          if (widget.result.nutrition(option.tier!) !=
                              null) ...[
                            const SizedBox(height: 16),
                            Text(
                              tr(
                                'এই প্রাণীর চাহিদা বনাম রেশন',
                                'Animal requirements vs ration',
                              ),
                              style: t.textTheme.titleSmall,
                            ),
                            for (final row in objectsOf(
                              widget.result.nutrition(option.tier!)!['rows'],
                            ))
                              _ValueRow(
                                textOf(row['labelBn']) ??
                                    textOf(row['nutrient']) ??
                                    '',
                                switch (row['state']) {
                                  'OK' => tr('ঠিক আছে', 'OK'),
                                  'LOW' => tr('কম', 'Low'),
                                  'HIGH' => tr('বেশি', 'High'),
                                  _ => '—',
                                },
                              ),
                          ],
                          const SizedBox(height: 12),
                          RationButton(
                            tr('এই রেশনটি সংরক্ষণ করুন', 'Save this ration'),
                            onPressed: busy ? null : () => submit(false),
                          ),
                          if (widget.onDraft != null)
                            RationButton(
                              tr('খসড়া রাখুন', 'Save draft'),
                              kind: RationButtonKind.text,
                              onPressed: busy ? null : () => submit(true),
                            ),
                        ] else ...[
                          const SizedBox(height: 12),
                          RationButton(
                            tr('বিস্তারিত দেখুন', 'View details'),
                            kind: RationButtonKind.outline,
                            onPressed: () =>
                                setState(() => selected = option.tier),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  tr(
                    'গুরুতর অসুস্থ প্রাণীর জন্য রেশনের আগে ডাক্তারকে দেখান। দানাদার বদলানোর সময় লকের নিয়ম প্রযোজ্য।',
                    'Consult a veterinarian for seriously ill animals. Concentrate changes may be locked.',
                  ),
                  style: t.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ],
        ),
        Divider(height: 8, color: Theme.of(context).colorScheme.outlineVariant),
      ],
    ),
  );
}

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
