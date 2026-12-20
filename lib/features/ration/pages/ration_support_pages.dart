import 'package:material_ui/material_ui.dart';

import '../models/ration_models.dart';
import '../state/ration_controller.dart';
import '../widgets/ration_widgets.dart';
import 'ration_result_page.dart';

double? rationInputNumber(String value) {
  final normalized = value.trim().replaceAllMapped(
    RegExp('[০-৯]'),
    (m) => (m[0]!.codeUnitAt(0) - 0x09e6).toString(),
  );
  final n = double.tryParse(normalized);
  return n != null && n.isFinite ? n : null;
}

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
  final field = TextEditingController();
  String? error;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final n = rationInputNumber(field.text);
    if (n == null || n <= 0) {
      setState(
        () =>
            error = widget.tr('মাপা ওজন লিখুন।', 'Enter the measured weight.'),
      );
      return;
    }
    var ok = await widget.controller.recordWeight(n);
    if (!mounted) return;
    if (!ok && widget.controller.weightJump) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            widget.tr('ওজনের পরিবর্তন যাচাই করুন', 'Verify weight change'),
          ),
          content: Text(
            widget.tr(
              'শেষ ওজনের তুলনায় পরিবর্তন বেশি। মাপটি আবার যাচাই করে নিশ্চিত করুন।',
              'The change from the last weight is large. Check the measurement before confirming.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(widget.tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(widget.tr('নিশ্চিত করুন', 'Confirm')),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        ok = await widget.controller.recordWeight(n, acknowledge: true);
      }
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(
        () => error =
            widget.controller.failure?.bn ??
            widget.tr('ওজন যাচাই করুন।', 'Check the weight.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ওজন নিশ্চিত করুন', 'Confirm weight'))),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RationAnimalCard(
              name: widget.controller.animalName,
              description: tr(
                'মাপা ওজন সংরক্ষণ করুন',
                'Save a measured weight',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: field,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: tr('ওজন (কেজি)', 'Weight (kg)'),
                errorText: error,
              ),
            ),
            const SizedBox(height: 16),
            RationButton(
              tr('নিশ্চিত করে সংরক্ষণ', 'Confirm and save'),
              onPressed: widget.controller.busy ? null : save,
            ),
          ],
        ),
      ),
    );
  }
}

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
  Json? nutrition;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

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
      if (!mounted || a == null) return;
      final n = a.plan == null
          ? null
          : await widget.controller.run(
              () => widget.controller.api.nutrition(id),
            );
      if (mounted) {
        setState(() {
          active = a;
          nutrition = n;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final a = active;
        return Scaffold(
          appBar: AppBar(title: Text(tr('চালু রেশন', 'Active ration'))),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              RationAnimalCard(
                name: widget.controller.animalName,
                description: tr('প্রাণীর রেশন', 'Animal ration'),
              ),
              const SizedBox(height: 16),
              if (widget.controller.animalId == null)
                Text(tr('সেশন শেষ হয়েছে।', 'Session ended.'))
              else if (failed)
                RationStateCard(
                  title: tr('দেখানো যায়নি', 'Could not load'),
                  message: tr('আবার চেষ্টা করুন।', 'Try again.'),
                  icon: Icons.error_outline,
                  tone: RationTone.error,
                  action: load,
                  actionLabel: tr('আবার চেষ্টা', 'Retry'),
                )
              else if (a == null)
                const RationLoading()
              else if (a.plan == null)
                RationStateCard(
                  title: tr('চালু রেশন নেই', 'No active ration'),
                  message: tr('নতুন রেশন তৈরি করুন।', 'Create a new ration.'),
                  icon: Icons.info_outline,
                )
              else ...[
                if (a.review['suspended'] == true)
                  RationStateCard(
                    title: tr('রেশন স্থগিত', 'Ration suspended'),
                    message: stringsOf(a.review['reasonsBn']).join('\n'),
                    icon: Icons.warning_amber,
                    tone: RationTone.warning,
                    action: widget.onRecalculate,
                    actionLabel: tr('নতুন করে হিসাব', 'Recalculate'),
                  )
                else ...[
                  if (a.review['severity'] == 'SOFT' ||
                      a.review['severity'] == 'HARD')
                    RationStateCard(
                      title: tr('পুনর্মূল্যায়ন দরকার', 'Review required'),
                      message: stringsOf(a.review['reasonsBn']).join('\n'),
                      icon: Icons.warning_amber,
                      tone: RationTone.warning,
                      action: widget.onRecalculate,
                      actionLabel: tr('নতুন করে হিসাব', 'Recalculate'),
                    ),
                  if (a.changeover)
                    RationStatus(
                      tr('ধীরে ধীরে খাবার বদলান', 'Change feed gradually'),
                      Icons.swap_horiz,
                      tone: RationTone.info,
                    ),
                  for (final l in objectsOf(
                    objectOf(a.plan!['ration'])['lines'],
                  ))
                    ListTile(
                      title: Text(
                        textOf(l['nameBn']) ?? textOf(l['code']) ?? '',
                      ),
                      trailing: Text(
                        '${rationNumber(numberOf(l['asFedKg']))} kg',
                      ),
                    ),
                  Text(
                    '${tr('প্রতিদিনের খরচ', 'Daily cost')}: ${rationMoney(numberOf(a.plan!['costBdtPerDay']))}',
                  ),
                  if (a.lock['locked'] == true)
                    RationStatus(
                      '${tr('দানাদার বন্ধ', 'Concentrate locked')} · ${a.lock['daysLeft'] ?? ''}',
                      Icons.lock_outline,
                      tone: RationTone.error,
                    ),
                  if (nutrition != null)
                    for (final row in objectsOf(
                      objectOf(nutrition!['nutrition'])['rows'],
                    ))
                      ListTile(
                        title: Text(textOf(row['labelBn']) ?? ''),
                        trailing: Text(textOf(row['state']) ?? ''),
                      ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class RationProductPage extends StatefulWidget {
  const RationProductPage({
    required this.controller,
    required this.code,
    required this.tr,
    super.key,
  });
  final RationController controller;
  final String code;
  final RationCopy tr;
  @override
  State<RationProductPage> createState() => _RationProductPageState();
}

class _RationProductPageState extends State<RationProductPage> {
  late final String? owner = widget.controller.userId();
  late Future<Json> product = widget.controller.api.product(widget.code);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final tr = widget.tr;
      return Scaffold(
        appBar: AppBar(
          title: Text(tr('প্রোডাক্টের বিস্তারিত', 'Product details')),
        ),
        body: owner != widget.controller.userId()
            ? Text(tr('সেশন শেষ হয়েছে।', 'Session ended.'))
            : FutureBuilder<Json>(
                future: product,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return RationStateCard(
                      title: tr('দেখানো যায়নি', 'Could not load'),
                      message: tr('আবার চেষ্টা করুন।', 'Try again.'),
                      icon: Icons.error_outline,
                      tone: RationTone.error,
                      action: () => setState(
                        () => product = widget.controller.api.product(
                          widget.code,
                        ),
                      ),
                      actionLabel: tr('আবার চেষ্টা', 'Retry'),
                    );
                  }
                  if (!snapshot.hasData) return const RationLoading();
                  final item = objectOf(snapshot.data!['item']);
                  final farmer = objectOf(item['farmer']);
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      RationCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RationStatus(
                              textOf(item['nameBn']) ?? widget.code,
                              Icons.science_outlined,
                              tone: RationTone.warning,
                            ),
                            if (textOf(item['taglineBn']) != null)
                              Text(item['taglineBn'] as String),
                            if (textOf(item['aimBn']) != null)
                              Text(item['aimBn'] as String),
                            for (final line in stringsOf(farmer['howToFeedBn']))
                              Text(line),
                            if (textOf(farmer['storageBn']) != null)
                              Text(farmer['storageBn'] as String),
                            for (final line in stringsOf(farmer['cautionsBn']))
                              Text(line),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
      );
    },
  );
}
