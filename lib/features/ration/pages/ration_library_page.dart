import 'package:material_ui/material_ui.dart';

import '../models/ration_models.dart';
import '../state/ration_controller.dart';
import '../widgets/ration_widgets.dart';
import 'ration_support_pages.dart' show rationInputNumber;

class RationLibraryPage extends StatefulWidget {
  const RationLibraryPage({
    required this.controller,
    required this.tr,
    super.key,
  });
  final RationController controller;
  final RationCopy tr;
  @override
  State<RationLibraryPage> createState() => _RationLibraryPageState();
}

class _RationLibraryPageState extends State<RationLibraryPage> {
  late final selected = {...widget.controller.selected};
  late final own = {...widget.controller.own};
  late final prices = {...widget.controller.prices};
  late final custom = [...widget.controller.customFeeds];
  String search = '';
  bool saving = false;
  bool showOwn = true;
  String get ownerName => widget.controller.userId() ?? '';
  late final owner = ownerName;
  String tr(String bn, String en) => widget.tr(bn, en);
  Future<void> editPrice(String code, String name, double? market) async {
    final price = TextEditingController(text: prices[code]?.toString() ?? '');
    var isOwn = own.contains(code);
    String? error;
    final answer = await showDialog<(bool, double?)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(name),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: Text(tr('নিজের আছে', 'Own stock')),
                  value: isOwn,
                  onChanged: (v) => set(() => isOwn = v),
                ),
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: tr(
                      'নিজের দাম (টাকা/কেজি, ঐচ্ছিক)',
                      'Your price (BDT/kg, optional)',
                    ),
                    helperText: market == null
                        ? null
                        : '${tr('তালিকার দাম', 'Catalogue price')}: ৳ $market',
                    errorText: error,
                  ),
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
              onPressed: () {
                final n = price.text.trim().isEmpty
                    ? null
                    : rationInputNumber(price.text);
                if (price.text.trim().isNotEmpty &&
                    (n == null || n <= 0 || n > 2000)) {
                  set(
                    () => error = tr('সঠিক দাম লিখুন।', 'Enter a valid price.'),
                  );
                  return;
                }
                Navigator.pop(context, (isOwn, n));
              },
              child: Text(tr('ঠিক আছে', 'Apply')),
            ),
          ],
        ),
      ),
    );
    price.dispose();
    if (!mounted || answer == null) return;
    setState(() {
      if (answer.$1) {
        own.add(code);
      } else {
        own.remove(code);
      }
      if (answer.$2 == null) {
        prices.remove(code);
      } else {
        prices[code] = answer.$2!;
      }
    });
  }

  Future<void> addCustom() async {
    final name = TextEditingController();
    final dm = TextEditingController(),
        cp = TextEditingController(),
        tdn = TextEditingController(),
        price = TextEditingController();
    String? error;
    final value = await showDialog<Json>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(tr('নিজের খাবার যোগ করুন', 'Add a custom feed')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: tr('খাবারের নাম', 'Feed name'),
                  ),
                ),
                for (final entry in [
                  (dm, tr('শুষ্ক পদার্থ %', 'Dry matter %')),
                  (cp, tr('প্রোটিন %', 'Protein %')),
                  (tdn, tr('TDN %', 'TDN %')),
                  (price, tr('দাম (টাকা/কেজি)', 'Price (BDT/kg)')),
                ])
                  TextField(
                    controller: entry.$1,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: entry.$2),
                  ),
                if (error != null) Text(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final d = rationInputNumber(dm.text),
                    p = rationInputNumber(cp.text),
                    t = rationInputNumber(tdn.text),
                    cost = rationInputNumber(price.text);
                if (name.text.trim().isEmpty ||
                    d == null ||
                    d < 10 ||
                    d > 100 ||
                    p == null ||
                    p < 0 ||
                    p > 70 ||
                    t == null ||
                    t < 20 ||
                    t > 95 ||
                    cost == null ||
                    cost < 0.01 ||
                    cost > 2000) {
                  set(
                    () => error = tr(
                      'নাম, পুষ্টির মান ও দাম যাচাই করুন।',
                      'Check the name, composition and price.',
                    ),
                  );
                  return;
                }
                Navigator.pop(context, {
                  'code': 'CUSTOM_${DateTime.now().microsecondsSinceEpoch}',
                  'nameBn': name.text.trim(),
                  'kind': 'OTHER',
                  'dmPercent': d,
                  'cpPercent': p,
                  'tdnPercent': t,
                  'priceTkPerKg': cost,
                });
              },
              child: Text(tr('যোগ করুন', 'Add')),
            ),
          ],
        ),
      ),
    );
    for (final field in [name, dm, cp, tdn, price]) {
      field.dispose();
    }
    if (!mounted || value == null) return;
    setState(() {
      custom.add(value);
      selected.add(value['code'] as String);
    });
  }

  Future<void> save() async {
    final c = widget.controller;
    if (ownerName != owner || owner.isEmpty) return;
    if (c.library?.allCodes.any((code) => !selected.contains(code)) == true) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            tr('খাবার বাদ দেওয়ার সতর্কতা', 'Remove feeds from library?'),
          ),
          content: Text(
            tr(
              'এই খাবার ব্যবহার করা চালু রেশন স্থগিত হতে পারে। সংরক্ষণ করবেন?',
              'Active rations using these feeds may be suspended. Save changes?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('সংরক্ষণ', 'Save')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || ownerName != owner) return;
    }
    setState(() => saving = true);
    final oldSelected = {...c.selected},
        oldOwn = {...c.own},
        oldPrices = {...c.prices},
        oldCustom = [...c.customFeeds];
    c.selected
      ..clear()
      ..addAll(selected);
    c.own
      ..clear()
      ..addAll(own);
    c.prices
      ..clear()
      ..addAll(prices);
    c.customFeeds
      ..clear()
      ..addAll(custom);
    final ok = await c.persistLibrary();
    if (!mounted) return;
    if (ok && ownerName == owner) {
      Navigator.pop(context, true);
      return;
    }
    if (ownerName == owner) {
      c.selected
        ..clear()
        ..addAll(oldSelected);
      c.own
        ..clear()
        ..addAll(oldOwn);
      c.prices
        ..clear()
        ..addAll(oldPrices);
      c.customFeeds
        ..clear()
        ..addAll(oldCustom);
    }
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            c.failure?.bn ?? 'সংরক্ষণ হয়নি।',
            c.failure?.en ?? 'Could not save.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ownerName != owner) {
      return Scaffold(
        appBar: AppBar(),
        body: Text(tr('সেশন শেষ হয়েছে।', 'Session ended.')),
      );
    }
    final feeds = widget.controller.catalogue
        .where(
          (f) => '${f.code} ${f.nameBn} ${f.nameEn}'.toLowerCase().contains(
            search.toLowerCase(),
          ),
        )
        .where((f) => showOwn ? own.contains(f.code) : !own.contains(f.code))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('খাদ্য-ভাণ্ডার', 'Feed library'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: InputDecoration(
                  labelText: tr('খাবার খুঁজুন', 'Search feeds'),
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => search = v),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  RationNoticeBar(
                    tr(
                      'ভাণ্ডার সংরক্ষণ না করলে রেশন হিসাব হবে না। এখানের খাবার থেকেই রেশন বানানো হবে।',
                      'Save your library before calculating. Rations use feeds from this library.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: RationButton(
                          '${tr('নিজের আছে', 'Own stock')} (${own.length})',
                          onPressed: () => setState(() => showOwn = true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RationButton(
                          '${tr('কিনব', 'Buy')} (${selected.length - own.length})',
                          kind: showOwn
                              ? RationButtonKind.outline
                              : RationButtonKind.primary,
                          onPressed: () => setState(() => showOwn = false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (feeds.isEmpty)
                    RationStateCard(
                      title: search.isNotEmpty
                          ? tr('খাবার পাওয়া যায়নি', 'No feeds found')
                          : tr(
                              'এই তালিকায় খাবার নেই',
                              'No feeds in this list',
                            ),
                      message: tr(
                        'অন্য তালিকা দেখুন অথবা খোঁজ বদলান।',
                        'View the other list or change your search.',
                      ),
                      icon: Icons.info_outline,
                      action: () => setState(() => showOwn = !showOwn),
                      actionLabel: tr('অন্য তালিকা দেখুন', 'View other list'),
                    ),
                  for (final f in feeds) ...[
                    RationCard(
                      selected: selected.contains(f.code),
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          CheckboxListTile(
                            value: selected.contains(f.code),
                            title: Text(
                              f.label(tr('বাংলা', 'English') == 'বাংলা'),
                            ),
                            subtitle: Text(feedGroupLabel(f.group)),
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                selected.add(f.code);
                              } else {
                                selected.remove(f.code);
                                own.remove(f.code);
                              }
                            }),
                          ),
                          if (selected.contains(f.code))
                            TextButton.icon(
                              onPressed: () => editPrice(
                                f.code,
                                f.label(tr('বাংলা', 'English') == 'বাংলা'),
                                f.price,
                              ),
                              icon: const Icon(Icons.edit_outlined),
                              label: Text(
                                own.contains(f.code)
                                    ? tr(
                                        'নিজের আছে · বদলান',
                                        'Own stock · Edit',
                                      )
                                    : tr(
                                        'কিনব · দাম বদলান',
                                        'Purchase · Edit price',
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  for (final f in custom.where(
                    (f) => selected.contains(f['code']),
                  ))
                    ListTile(
                      title: Text(textOf(f['nameBn']) ?? ''),
                      trailing: IconButton(
                        tooltip: tr('বাদ দিন', 'Remove'),
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => selected.remove(f['code'])),
                      ),
                    ),
                  RationButton(
                    tr('তালিকায় নেই এমন খাবার যোগ করুন', 'Add a custom feed'),
                    kind: RationButtonKind.text,
                    onPressed: addCustom,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: RationButton(
                tr('ভাণ্ডার সংরক্ষণ করুন', 'Save library'),
                onPressed: saving ? null : save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String feedGroupLabel(String? group) => switch (group) {
    'GREEN_FODDER' => tr('কাঁচা ঘাস', 'Green fodder'),
    'SILAGE' => tr('সাইলেজ', 'Silage'),
    'DRY_ROUGHAGE' => tr('শুকনো আঁশ', 'Dry roughage'),
    'ENERGY_CONCENTRATE' => tr('শক্তির দানাদার', 'Energy concentrate'),
    'PROTEIN_CONCENTRATE' => tr('প্রোটিনের দানাদার', 'Protein concentrate'),
    'BYPRODUCT' => tr('উপজাত খাবার', 'Byproduct'),
    'COMPOUND_FEED' => tr('কোম্পানির খাবার', 'Commercial feed'),
    'MINERAL' => tr('খনিজ', 'Mineral'),
    'ADDITIVE' => tr('সংযোজন', 'Additive'),
    _ => tr('অন্যান্য খাবার', 'Other feed'),
  };
}
