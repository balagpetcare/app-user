part of '../../main.dart';

String _planStateLabel(FarmCopy copy, String state) => switch (state) {
  'DONE' => copy('হয়েছে', 'Done'),
  'DUE' || 'NOW' => copy('আসছে', 'Due'),
  'LATE' || 'OVERDUE' => copy('দেরি', 'Late'),
  'UPCOMING' => copy('আসছে', 'Upcoming'),
  'HELD' => copy('আটকে আছে', 'Held'),
  'WAIT' => copy('অপেক্ষা', 'Waiting'),
  'BLOCKED' => copy('পরে', 'Later'),
  _ => state.isEmpty ? copy('অবস্থা নেই', 'No state') : state,
};

FarmTone _planStateTone(String state) => switch (state) {
  'DONE' => FarmTone.primary,
  'DUE' || 'NOW' || 'UPCOMING' => FarmTone.warn,
  'WAIT' => FarmTone.info,
  'LATE' || 'OVERDUE' => FarmTone.error,
  _ => FarmTone.neutral,
};

IconData _planStateIcon(String state) => switch (state) {
  'DONE' => Icons.check_circle_outline,
  'DUE' || 'NOW' => Icons.notifications_active_outlined,
  'UPCOMING' || 'WAIT' => Icons.schedule,
  'LATE' || 'OVERDUE' => Icons.error_outline,
  _ => Icons.lock_outline,
};

/// `from – to`, collapsing to one date when the server sends only one.
String _planWindow(String from, String to) =>
    from.isEmpty ? to : (to.isEmpty || to == from ? from : '$from – $to');

List<String> _planTextList(Object? value) => switch (value) {
  final List<dynamic> list =>
    list.map(FarmJson.text).where((v) => v.isNotEmpty).toList(),
  _ => const [],
};

/// The products route answers for one planned dose, so it needs the plan item
/// it is for: `/deworming/animals/:id/products?itemId=…`. The plan supplies it;
/// the server's first item is the earliest due one. No plan, no brands.
Future<Map<String, dynamic>> _dewormBrandsFor(
  FarmDataSource api,
  String animalId,
) async {
  final plan = await api.route('GET', '/deworming/animals/$animalId/plan');
  final items = _farmOpenDoses(plan);
  final itemId = items.isEmpty ? '' : FarmJson.text(items.first['id']);
  if (itemId.isEmpty) return const {'brands': <dynamic>[]};
  final data = await api.route(
    'GET',
    '/deworming/animals/$animalId/products?itemId=$itemId',
  );
  return {...data, 'itemId': itemId};
}

/// The brand list as the server sends it.
List<Map<String, dynamic>> _dewormProducts(Object? data) =>
    FarmJson.rows(data, 'brands');

/// Deworming plan for one animal (design: DewormPlan). Doses, withdrawal and
/// the "which medicine to buy" list are all server figures.
/// Asks whether this animal had any deworming medicine before today, then
/// saves it with `PUT /deworming/animals/:id/setup` and reloads the plan.
Future<void> _farmAskDewormHistory(
  BuildContext context,
  FarmScope scope,
  String animalId,
  VoidCallback reload,
) async {
  final copy = scope.copy;
  final choice = await showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: Text(
        copy(
          'আগে কি কৃমিনাশক ওষুধ দেওয়া হয়েছে?',
          'Had this animal had any deworming medicine before?',
        ),
      ),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'NONE_GIVEN'),
          child: Text(copy('না, আগে দেওয়া হয়নি', 'No, never dewormed')),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'SOME_GIVEN'),
          child: Text(
            copy('হ্যাঁ, কিছু দেওয়া হয়েছে', 'Yes, some were given'),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'UNKNOWN'),
          child: Text(copy('জানা নেই', 'Not sure')),
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  try {
    await scope.api.route('PUT', '/deworming/animals/$animalId/setup', {
      'historyDeclaration': choice,
    });
    reload();
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copy(
            'সংরক্ষণ করা যায়নি — আবার চেষ্টা করুন।',
            'Could not save — try again.',
          ),
        ),
      ),
    );
  }
}

class FarmDewormPlanPage extends StatelessWidget {
  const FarmDewormPlanPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('কৃমিনাশক সূচি', 'Deworming plan'),
      onBack: () => Navigator.of(context).pop(),
      footer: Row(
        children: [
          Expanded(
            child: FarmButton(
              label: copy('কোন ওষুধ কিনবেন', 'Which medicine'),
              kind: FarmButtonKind.outline,
              onPressed: () => FarmNav.open(
                context,
                scope,
                FarmPage.dewormBuy,
                animalId: animalId,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FarmButton(
              label: copy('দিয়েছি লিখুন', 'Record dose'),
              onPressed: () => FarmNav.open(
                context,
                scope,
                FarmPage.recordDeworm,
                animalId: animalId,
              ),
            ),
          ),
        ],
      ),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () =>
              scope.api.route('GET', '/deworming/animals/$animalId/plan'),
          builder: (data, reload) {
            final plan = FarmJson.map(data['plan'] ?? data);
            final items = FarmJson.rows(plan, 'items');
            final next = items.isEmpty
                ? const <String, dynamic>{}
                : items.firstWhere(
                    (r) => FarmJson.flag(r['isNext']),
                    orElse: () => items.first,
                  );
            final weight = FarmJson.map(plan['weight']);
            final kg = FarmJson.number(weight['kg']);
            final kgText = kg == null
                ? ''
                : (kg == kg.roundToDouble()
                      ? kg.toStringAsFixed(0)
                      : kg.toStringAsFixed(1));
            final measuredOn = FarmJson.text(weight['measuredOnKey']);
            final approved = FarmJson.flag(plan['vetApproved']);
            final reviewPending = FarmJson.flag(plan['reviewPending']);
            final vetNote = FarmJson.optional(plan['vetNoteBn']);
            final needsHistoryAnswer = FarmJson.flag(
              plan['needsHistoryAnswer'],
            );
            final needsGroupSelection = FarmJson.flag(
              plan['needsGroupSelection'],
            );
            final nextWindow = _planWindow(
              FarmJson.text(next['plannedOnKey']),
              FarmJson.text(next['windowEndKey']),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kgText.isEmpty
                            ? copy('ওজন লেখা নেই', 'The server sent no weight')
                            : copy(
                                'ওজন ${copy.digits(kgText)} কেজি',
                                'Weight $kgText kg',
                              ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      if (measuredOn.isNotEmpty)
                        Text(
                          copy(
                            'মাপা হয়েছে ${copy.digits(measuredOn)}',
                            'Measured $measuredOn',
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      Text(
                        copy('পরবর্তী ডোজ', 'Next dose'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      Text(
                        nextWindow.isEmpty
                            ? copy('নির্ধারিত নেই', 'Not scheduled')
                            : copy.digits(nextWindow),
                        style: const TextStyle(
                          fontSize: 24,
                          height: 32 / 24,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      if (FarmJson.optional(next['targetNameBn']) != null)
                        Text(
                          FarmJson.text(next['targetNameBn']),
                          style: const TextStyle(
                            fontSize: 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      if (FarmJson.optional(next['instructionsBn']) != null)
                        Text(
                          FarmJson.text(next['instructionsBn']),
                          style: const TextStyle(
                            fontSize: 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      const SizedBox(height: 8),
                      FarmChip(
                        icon: approved
                            ? Icons.verified_outlined
                            : reviewPending
                            ? Icons.hourglass_empty
                            : Icons.auto_awesome_outlined,
                        label: approved
                            ? copy('ডাক্তার-অনুমোদিত', 'Vet approved')
                            : reviewPending
                            ? copy(
                                'ডাক্তারের যাচাই চলছে',
                                'Awaiting vet review',
                              )
                            : copy(
                                'সিস্টেম স্বয়ংক্রিয় সাজেশন',
                                'Auto-suggested by the system',
                              ),
                        tone: approved
                            ? FarmTone.primary
                            : reviewPending
                            ? FarmTone.info
                            : FarmTone.accent,
                      ),
                    ],
                  ),
                ),
                if (!approved && !reviewPending) ...[
                  const SizedBox(height: 8),
                  FarmNotice(
                    copy(
                      'এই সূচিটি আমাদের সিস্টেম নিজে থেকেই হিসাব করে সাজিয়ে দিয়েছে — আলাদা করে ডাক্তারের অনুমোদনের জন্য অপেক্ষা করতে হবে না, আপনি এখনই অনুসরণ করতে পারেন। কোনো ডাক্তার পরে পর্যালোচনা করলে প্রয়োজনে এটি হালনাগাদ হবে।',
                      'This schedule was worked out automatically by our system — you don’t need to wait for a vet’s approval before following it. If a vet reviews it later, it will be updated if needed.',
                    ),
                    icon: Icons.auto_awesome_outlined,
                    tone: FarmTone.accent,
                  ),
                ],
                if (vetNote != null) ...[
                  const SizedBox(height: 8),
                  FarmNotice(
                    vetNote,
                    icon: Icons.medical_information_outlined,
                    tone: FarmTone.info,
                  ),
                ],
                if (needsHistoryAnswer || needsGroupSelection) ...[
                  const SizedBox(height: 8),
                  FarmNotice(
                    needsGroupSelection
                        ? copy(
                            'এই প্রাণীর প্রজাতি/ধরন (গ্রুপ) এখনো বাছাই করা হয়নি — তাই সূচি গণনা করা যায়নি।',
                            'This animal’s group isn’t chosen yet, so no schedule can be worked out.',
                          )
                        : copy(
                            'আগে কোনো কৃমিনাশক ওষুধ দেওয়া হয়েছে কিনা তার উত্তর দিলেই সূচি নিজে থেকে তৈরি হয়ে যাবে।',
                            'Answer whether this animal had any deworming medicine before, and the schedule builds itself.',
                          ),
                    tone: FarmTone.warn,
                    icon: Icons.help_outline,
                  ),
                  if (needsHistoryAnswer) ...[
                    const SizedBox(height: 8),
                    FarmButton(
                      label: copy('উত্তর দিন', 'Answer now'),
                      icon: Icons.edit_note_outlined,
                      onPressed: () => _farmAskDewormHistory(
                        context,
                        scope,
                        animalId,
                        reload,
                      ),
                    ),
                  ],
                ] else if (items.isEmpty)
                  FarmEmpty(
                    title: copy('সূচি তৈরি হয়নি', 'No plan yet'),
                    body: copy(
                      'প্রাণীর ওজন ও বয়স দিলে সূচি তৈরি হবে।',
                      'The plan needs the animal’s weight and age.',
                    ),
                    icon: Icons.medication_outlined,
                  )
                else ...[
                  const SizedBox(height: 4),
                  FarmSectionHead(
                    title: copy(
                      'ডোজের ক্রম — কাছেরটা আগে',
                      'Dose order — soonest first',
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final (i, raw) in _farmSortedDoses(items).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _FarmDoseCard(scope: scope, raw: raw, seq: i + 1),
                    ),
                ],
                const SizedBox(height: 8),
                FarmSectionHead(
                  title: copy(
                    'পরবর্তী ডোজের ওষুধ',
                    'Medicine for the next dose',
                  ),
                ),
                FarmNotice(
                  copy(
                    'এই সূচিতে ওষুধের নাম দেওয়া নেই। “কোন ওষুধ কিনবেন” তালিকা থেকে দেখুন।',
                    'The server sent no medicine name with this plan. Use the “which medicine” list.',
                  ),
                  icon: Icons.medication_outlined,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 8),
                FarmNotice(
                  copy(
                    'গর্ভবতী হলে কোন মাসে কোন ওষুধ চলবে তা ডাক্তারের যাচাই করা নিয়মে নিয়ন্ত্রিত।',
                    'Which medicine is safe during pregnancy is controlled by vet-verified rules.',
                  ),
                  icon: Icons.shield_outlined,
                  tone: FarmTone.neutral,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Doses soonest-first; items with no date fall to the end rather than
/// being dropped, since the server's own order is not guaranteed by date.
List<Map<String, dynamic>> _farmSortedDoses(List<Map<String, dynamic>> items) {
  final list = List<Map<String, dynamic>>.from(items);
  list.sort((a, b) {
    final ak = FarmJson.text(a['plannedOnKey']);
    final bk = FarmJson.text(b['plannedOnKey']);
    if (ak.isEmpty && bk.isEmpty) return 0;
    if (ak.isEmpty) return 1;
    if (bk.isEmpty) return -1;
    return ak.compareTo(bk);
  });
  return list;
}

/// One dose, as a card with a status-coloured left edge and a sequence
/// badge, so a long list reads top-to-bottom without re-reading every date.
class _FarmDoseCard extends StatelessWidget {
  const _FarmDoseCard({
    required this.scope,
    required this.raw,
    required this.seq,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final int seq;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final state = FarmJson.text(raw['state']).toUpperCase();
    final tone = _planStateTone(state);
    final (fg, bg) = FarmChip.colors(tone);
    final when = _planWindow(
      FarmJson.text(raw['plannedOnKey']),
      FarmJson.text(raw['windowEndKey']),
    );
    final title = FarmJson.text(
      raw['targetNameBn'] ??
          raw['diseaseNameBn'] ??
          raw['targetCode'] ??
          raw['diseaseCode'],
      copy('লক্ষ্য নেই', 'No target'),
    );
    final lines = [
      if (FarmJson.flag(raw['needsWeight']))
        copy('ওজন মেপে দিন', 'Weigh the animal first'),
      if (FarmJson.text(raw['instructionsBn']).isNotEmpty)
        FarmJson.text(raw['instructionsBn']),
      ..._planTextList(raw['labelChecksBn']),
      if (FarmJson.text(raw['vetNoteBn']).isNotEmpty)
        FarmJson.text(raw['vetNoteBn']),
    ];
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: FarmPalette.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F0B1324),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                decoration: BoxDecoration(
                  color: fg,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(14),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: bg,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              copy.digits('$seq'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              when.isEmpty
                                  ? copy('তারিখ নির্ধারিত নয়', 'No date set')
                                  : copy.digits(when),
                              style: const TextStyle(
                                fontSize: 17,
                                height: 24 / 17,
                                fontWeight: FontWeight.w700,
                                color: FarmPalette.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FarmChip(
                            label: _planStateLabel(copy, state),
                            tone: tone,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FarmIconTile(
                            icon: _planStateIcon(state),
                            tone: tone,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 21 / 15,
                                fontWeight: FontWeight.w600,
                                color: FarmPalette.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (lines.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          lines.join('\n'),
                          style: const TextStyle(
                            fontSize: 13,
                            height: 19 / 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which medicine to buy (design: DewormBuy). No sponsored marker anywhere;
/// the order is the server's preference order.
class FarmDewormBuyPage extends StatefulWidget {
  const FarmDewormBuyPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmDewormBuyPage> createState() => _FarmDewormBuyPageState();
}

class _FarmDewormBuyPageState extends State<FarmDewormBuyPage> {
  final hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('কোন ওষুধ কিনবেন', 'Which medicine to buy'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => _dewormBrandsFor(scope.api, widget.animalId),
          isEmpty: (d) => _dewormProducts(d).isEmpty,
          empty: FarmEmpty(
            title: copy('এই প্রাণীর জন্য ওষুধ নেই', 'No medicine listed'),
            body: copy(
              'ডাক্তারের যাচাই করা তালিকা না থাকলে কিছু দেখানো হয় না।',
              'Nothing is shown without a vet-verified list.',
            ),
            icon: Icons.medication_outlined,
          ),
          builder: (data, reload) {
            final rows = _dewormProducts(data);
            final visible = rows
                .where((r) => !hidden.contains(FarmProductRow(r).id))
                .toList();
            final remaining = visible.length - 1;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmSectionHead(
                  title: copy('কোন ওষুধ কিনবেন', 'Which medicine to buy'),
                  action: hidden.isEmpty
                      ? null
                      : copy('সব ফিরিয়ে আনুন', 'Bring all back'),
                  onAction: () => setState(hidden.clear),
                ),
                if (visible.isEmpty)
                  FarmEmpty(
                    title: copy(
                      'সব ওষুধ “দোকানে নেই” চিহ্নিত',
                      'Every medicine is marked unavailable',
                    ),
                    body: copy(
                      'ডাক্তারকে জিজ্ঞাসা করুন বা অন্য দোকানে খুঁজুন।',
                      'Ask a vet or try another shop.',
                    ),
                    icon: Icons.store_mall_directory_outlined,
                    action: copy('সব ফিরিয়ে আনুন', 'Bring all back'),
                    onAction: () => setState(hidden.clear),
                  )
                else ...[
                  // Only the first-choice brand is shown at once: its photo, the
                  // total amount to buy for this animal, then a single confirm
                  // action. Marking it unavailable brings the next rank forward.
                  _FarmProductCard(
                    scope: scope,
                    animalId: widget.animalId,
                    raw: visible.first,
                    onMissing: () => setState(
                      () => hidden.add(FarmProductRow(visible.first).id),
                    ),
                  ),
                  if (remaining > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        copy(
                          'আরও ${copy.digits('$remaining')} টি বিকল্প আছে — এটা দোকানে না পেলে «দোকানে নেই» চাপুন।',
                          remaining == 1
                              ? 'One more option exists — tap “Not in the shop” if this one is unavailable.'
                              : '$remaining more options exist — tap “Not in the shop” if this one is unavailable.',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: FarmPalette.muted,
                        ),
                      ),
                    ),
                ],
                FarmNotice(
                  copy(
                    'যাচাই করা তালিকা থেকে। মাত্রা ও সতর্কতা ওষুধের লেবেল ও ডাক্তারের পরামর্শ অনুযায়ী মানুন।',
                    'From the verified list. Follow the label and your vet for the dose and warnings.',
                  ),
                  icon: Icons.verified_outlined,
                  tone: FarmTone.neutral,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmProductCard extends StatelessWidget {
  /// Just the total amount to buy for this animal — shown big, on its own,
  /// above the rest of the label notes. null when the server has no label
  /// dose spec yet (shows the plain label text in the notes below instead).
  String? _totalNeeded(FarmCopy copy) {
    final dose = FarmJson.map(raw['dose']);
    if (dose['ok'] != true) return null;
    final amount = FarmJson.text(dose['amountBn']);
    if (amount.isEmpty) return null;
    return copy(
      'এই প্রাণীর জন্য মোট লাগবে: $amount',
      'Total needed for this animal: $amount',
    );
  }

  /// Safety / withdrawal notes — the label dose text only shown here when
  /// there is no structured amount above (so it is never duplicated).
  List<String> _noteLines(FarmCopy copy) {
    final dose = FarmJson.map(raw['dose']);
    final milk = raw['milkHours'];
    return [
      if (dose['ok'] != true)
        if (FarmJson.text(raw['labelDoseText']).isNotEmpty)
          copy(
            'লেবেলে: ${FarmJson.text(raw['labelDoseText'])}',
            'Label: ${FarmJson.text(raw['labelDoseText'])}',
          )
        else
          FarmJson.text(dose['messageBn']),
      FarmJson.text(raw['reproNoteBn']),
      if (milk == 'PROHIBITED')
        copy('দুধ দেওয়া প্রাণীতে নিষেধ', 'Not for milking animals')
      else if ((FarmJson.number(milk) ?? 0) > 0)
        copy(
          'দুধ ফেলতে হবে ${copy.digits(_farmFigure(FarmJson.number(milk)!))} ঘণ্টা',
          'Discard milk for ${_farmFigure(FarmJson.number(milk)!)} hours',
        ),
    ].where((v) => v.isNotEmpty).toList();
  }

  const _FarmProductCard({
    required this.scope,
    required this.animalId,
    required this.raw,
    required this.onMissing,
  });
  final FarmScope scope;
  final String animalId;
  final Map<String, dynamic> raw;
  final VoidCallback onMissing;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final product = FarmProductRow(raw);
    final totalNeeded = _totalNeeded(copy);
    return FarmCard(
      padding: const EdgeInsets.all(0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FarmProductHeroImage(
            photoUrl: product.imageUrl,
            loader: scope.controller.authApi.animalPhoto,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                Text(
                  [
                    if (product.company != null) product.company!,
                    if (product.pack != null) product.pack!,
                  ].where((v) => v.isNotEmpty).join(' · '),
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: FarmPalette.muted,
                  ),
                ),
                if (totalNeeded != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      totalNeeded,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: FarmPalette.primary,
                      ),
                    ),
                  ),
                for (final line in _noteLines(copy))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      line,
                      style: const TextStyle(
                        fontSize: 14,
                        color: FarmPalette.ink,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                FarmButton(
                  label: copy('এটা দিয়েছি — লিখুন', 'I gave this — record it'),
                  onPressed: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.recordDeworm,
                    animalId: animalId,
                  ),
                ),
                const SizedBox(height: 8),
                FarmButton(
                  label: copy('দোকানে নেই', 'Not in the shop'),
                  kind: FarmButtonKind.outline,
                  onPressed: onMissing,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A large, letterboxed product photo at the top of the card — the
/// pharmacy-label thumbnail used elsewhere is too small to read the box.
class _FarmProductHeroImage extends StatelessWidget {
  const _FarmProductHeroImage({required this.photoUrl, required this.loader});
  final String? photoUrl;
  final PdPhotoLoader loader;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    Widget fallback() => const Icon(
      Icons.medication_outlined,
      size: 48,
      color: FarmPalette.muted,
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: Container(
        width: double.infinity,
        height: 160,
        color: FarmPalette.bg,
        alignment: Alignment.center,
        child: url.isEmpty
            ? fallback()
            : FutureBuilder<Uint8List?>(
                key: ValueKey(url),
                future: loader(url),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null || data.isEmpty) return fallback();
                  return Image.memory(
                    data,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: 160,
                    errorBuilder: (_, _, _) => fallback(),
                  );
                },
              ),
      ),
    );
  }
}

/// Record a deworming dose (design: RecordDeworm).
class FarmRecordDewormPage extends StatefulWidget {
  const FarmRecordDewormPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmRecordDewormPage> createState() => _FarmRecordDewormPageState();
}

class _FarmRecordDewormPageState extends State<FarmRecordDewormPage> {
  final typed = TextEditingController();
  String? productId;
  String? itemId;
  String? proofId;
  bool loaded = false;
  bool confirmed = false;
  bool uploading = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    typed.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() async {
    final data = await _dewormBrandsFor(widget.scope.api, widget.animalId);
    if (mounted) {
      setState(() {
        itemId = FarmJson.optional(data['itemId']);
        loaded = true;
      });
    }
    return data;
  }

  Future<void> _pick() async {
    setState(() {
      uploading = true;
      error = null;
    });
    try {
      final id = await _farmPickProof(widget.scope);
      if (mounted && id != null) setState(() => proofId = id);
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, widget.scope.copy));
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('কৃমিনাশক দিয়েছি', 'Deworming given'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('সংরক্ষণ হচ্ছে…', 'Saving…')
            : copy('সংরক্ষণ', 'Save'),
        icon: Icons.save_outlined,
        onPressed: saving || uploading || !loaded ? null : _save,
      ),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: _load,
          builder: (data, reload) {
            final products = _dewormProducts(data);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmReadField(
                  label: copy('তারিখ', 'Date'),
                  value: copy.date(_planToday()),
                ),
                if (itemId == null)
                  FarmNotice(
                    copy(
                      'এই প্রাণীর এখন কোনো নির্ধারিত ডোজ নেই। এটি পুরোনো ইতিহাস হিসেবে জমা হবে।',
                      'No dose is scheduled now. This will be kept as history.',
                    ),
                    tone: FarmTone.info,
                  ),
                if (products.isNotEmpty)
                  FarmSectionHead(
                    title: copy('কোন ওষুধ দিয়েছেন?', 'Which medicine?'),
                  ),
                for (final raw in products)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmChoiceTile(
                      title: FarmProductRow(raw).name,
                      subtitle: [
                        FarmProductRow(raw).company ?? '',
                        FarmProductRow(raw).pack ?? '',
                      ].where((v) => v.isNotEmpty).join(' · '),
                      icon: Icons.medication_outlined,
                      selected: productId == FarmProductRow(raw).id,
                      onTap: () => setState(() {
                        productId = FarmProductRow(raw).id;
                        typed.clear();
                      }),
                    ),
                  ),
                FarmField(
                  label: products.isEmpty
                      ? copy('ওষুধের নাম *', 'Medicine name *')
                      : copy(
                          'তালিকায় না থাকলে নাম লিখুন',
                          'Not in the list? Type the name',
                        ),
                  controller: typed,
                ),
                if (itemId != null)
                  _FarmDoseProof(
                    scope: scope,
                    hasPhoto: proofId != null,
                    busy: uploading,
                    confirmed: confirmed,
                    onPick: _pick,
                    onConfirm: (v) => setState(() => confirmed = v),
                  ),
                FarmNotice(
                  copy(
                    'দুধ দেওয়া প্রাণীতে ওষুধের পর কত দিন দুধ ফেলতে হবে, লেবেলে দেখুন।',
                    'For a milking animal, check the label for the milk withdrawal time.',
                  ),
                  tone: FarmTone.warn,
                  icon: Icons.info_outline,
                ),
                if (error != null)
                  FarmNotice(
                    error!,
                    tone: FarmTone.error,
                    icon: Icons.error_outline,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _save() async {
    final copy = widget.scope.copy;
    final name = typed.text.trim();
    final missing = name.length < 2 && productId == null
        ? copy(
            'কোন ওষুধ দিয়েছেন তা বাছুন বা নাম লিখুন।',
            'Choose the medicine or type its name.',
          )
        : itemId != null && proofId == null
        ? copy('ওষুধের ছবি দিন।', 'Add a photo of the medicine.')
        : itemId != null && !confirmed
        ? copy('খাওয়ানোর ঘরে টিক দিন।', 'Tick the confirmation box.')
        : null;
    if (missing != null) {
      setState(() => error = missing);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await _farmSaveDeworm(
        widget.scope,
        widget.animalId,
        itemId: itemId,
        proofId: proofId,
        productId: name.length >= 2 ? null : productId,
        typedName: name.length >= 2 ? name : null,
      );
      if (!mounted) return;
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, copy));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

/// Vaccine plan with course and booster steps (design: VaccinePlan).
/// Asks whether this animal had any vaccine before today, then saves it with
/// `PUT /vaccination/animals/:id/setup` and reloads the plan — the schedule
/// is drafted by the system from that point on, same as deworming already
/// is; nothing here needs a vet to act first.
Future<void> _farmAskVaccineHistory(
  BuildContext context,
  FarmScope scope,
  String animalId,
  VoidCallback reload,
) async {
  final copy = scope.copy;
  final choice = await showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: Text(
        copy(
          'আগে কি টিকা দেওয়া হয়েছে?',
          'Had this animal had any vaccine before?',
        ),
      ),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'NONE_GIVEN'),
          child: Text(copy('না, আগে দেওয়া হয়নি', 'No, never vaccinated')),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'SOME_GIVEN'),
          child: Text(
            copy('হ্যাঁ, কিছু দেওয়া হয়েছে', 'Yes, some were given'),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, 'UNKNOWN'),
          child: Text(copy('জানা নেই', 'Not sure')),
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  try {
    await scope.api.route('PUT', '/vaccination/animals/$animalId/setup', {
      'historyDeclaration': choice,
    });
    reload();
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copy(
            'সংরক্ষণ করা যায়নি — আবার চেষ্টা করুন।',
            'Could not save — try again.',
          ),
        ),
      ),
    );
  }
}

class FarmVaccinePlanPage extends StatelessWidget {
  const FarmVaccinePlanPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('টিকা সূচি', 'Vaccine plan'),
      subtitle: copy('কোর্স ও বুস্টার', 'Course and booster'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: copy('টিকা দিয়েছি', 'Record vaccine'),
        icon: Icons.vaccines_outlined,
        onPressed: () => FarmNav.open(
          context,
          scope,
          FarmPage.recordVaccine,
          animalId: animalId,
        ),
      ),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () =>
              scope.api.route('GET', '/vaccination/animals/$animalId/plan'),
          builder: (data, reload) {
            final plan = FarmJson.map(data['plan'] ?? data);
            final rows = FarmJson.rows(plan, 'items');
            final approved = FarmJson.flag(plan['vetApproved']);
            final reviewPending = FarmJson.flag(plan['reviewPending']);
            final held = FarmJson.flag(plan['releaseHeld']);
            final vetNote = FarmJson.optional(plan['vetNoteBn']);
            final needsHistoryAnswer = FarmJson.flag(
              plan['needsHistoryAnswer'],
            );
            final needsGroupSelection = FarmJson.flag(
              plan['needsGroupSelection'],
            );
            int count(List<String> states) => rows
                .where(
                  (r) =>
                      states.contains(FarmJson.text(r['state']).toUpperCase()),
                )
                .length;
            final next = rows.isEmpty
                ? const <String, dynamic>{}
                : rows.firstWhere(
                    (r) => FarmJson.flag(r['isNext']),
                    orElse: () => rows.first,
                  );
            final course = FarmJson.map(next['course']);
            final courseSteps = FarmJson.rows(course, 'steps');
            final repeatEvery = FarmJson.integer(course['repeatEveryDays']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmStatGrid(
                  children: [
                    FarmStat(
                      label: copy('দেরি', 'Late'),
                      value: copy.text(count(['LATE', 'OVERDUE'])),
                      icon: Icons.error_outline,
                      tone: FarmTone.error,
                    ),
                    FarmStat(
                      label: copy('আসছে', 'Upcoming'),
                      value: copy.text(count(['DUE', 'UPCOMING'])),
                      icon: Icons.schedule,
                      tone: FarmTone.warn,
                    ),
                    FarmStat(
                      label: copy('হয়েছে', 'Done'),
                      value: copy.text(count(['DONE'])),
                      icon: Icons.check_circle_outline,
                      tone: FarmTone.primary,
                    ),
                    FarmStat(
                      label: copy('অনুমোদন', 'Approval'),
                      value: approved
                          ? copy('ডাক্তার', 'Vet')
                          : reviewPending
                          ? copy('যাচাই চলছে', 'In review')
                          : (needsHistoryAnswer || needsGroupSelection)
                          ? copy('উত্তর দরকার', 'Answer needed')
                          : copy('সিস্টেম', 'Auto'),
                      icon: Icons.verified_outlined,
                      tone: approved
                          ? FarmTone.primary
                          : reviewPending
                          ? FarmTone.info
                          : (needsHistoryAnswer || needsGroupSelection)
                          ? FarmTone.warn
                          : FarmTone.neutral,
                    ),
                  ],
                ),
                if (needsHistoryAnswer || needsGroupSelection) ...[
                  const SizedBox(height: 4),
                  FarmNotice(
                    needsGroupSelection
                        ? copy(
                            'এই প্রাণীর প্রজাতি/ধরন (গ্রুপ) এখনো বাছাই করা হয়নি — তাই টিকার সূচি গণনা করা যায়নি।',
                            'This animal’s group isn’t chosen yet, so no vaccine schedule can be worked out.',
                          )
                        : copy(
                            'আগে কোনো টিকা দেওয়া হয়েছে কিনা তার উত্তর দিলেই সূচি নিজে থেকে তৈরি হয়ে যাবে।',
                            'Answer whether this animal had any vaccine before, and the schedule builds itself.',
                          ),
                    tone: FarmTone.warn,
                    icon: Icons.help_outline,
                  ),
                  if (needsHistoryAnswer) ...[
                    const SizedBox(height: 8),
                    FarmButton(
                      label: copy('উত্তর দিন', 'Answer now'),
                      icon: Icons.edit_note_outlined,
                      onPressed: () => _farmAskVaccineHistory(
                        context,
                        scope,
                        animalId,
                        reload,
                      ),
                    ),
                  ],
                ] else if (!approved)
                  FarmNotice(
                    copy(
                      'এই সূচিটি আমাদের সিস্টেম নিজে থেকেই হিসাব করে সাজিয়ে দিয়েছে — আলাদা করে ডাক্তারের অনুমোদনের জন্য অপেক্ষা করতে হবে না, আপনি এখনই অনুসরণ করতে পারেন। কোনো ডাক্তার পরে পর্যালোচনা করলে প্রয়োজনে এটি হালনাগাদ হবে।',
                      'This schedule was worked out automatically by our system — you don’t need to wait for a vet’s approval before following it. If a vet reviews it later, it will be updated if needed.',
                    ),
                    tone: FarmTone.accent,
                    icon: Icons.auto_awesome_outlined,
                  ),
                if (reviewPending)
                  FarmNotice(
                    copy(
                      'ডাক্তারের যাচাই চলছে। অনুমোদনের আগে সূচি পরিবর্তন হতে পারে।',
                      'A vet is reviewing this schedule. It can change before approval.',
                    ),
                    tone: FarmTone.info,
                    icon: Icons.fact_check_outlined,
                  ),
                if (held)
                  FarmNotice(
                    copy(
                      'স্বাস্থ্য যাচাই শেষ না হওয়া পর্যন্ত টিকা আটকে রাখা হয়েছে।',
                      'Vaccination is held until the health check clears.',
                    ),
                    tone: FarmTone.error,
                    icon: Icons.pause_circle_outline,
                  ),
                if (vetNote != null)
                  FarmNotice(
                    vetNote,
                    tone: FarmTone.info,
                    icon: Icons.medical_information_outlined,
                  ),
                if (rows.isEmpty)
                  FarmEmpty(
                    title: copy('সূচি তৈরি হয়নি', 'No schedule yet'),
                    body: copy(
                      'প্রাণীর বয়স ও গ্রুপ নিশ্চিত হলে টিকার সূচি এখানে নিজে থেকে দেখাবে।',
                      'Once the animal’s age and group are confirmed, its vaccine schedule will appear here on its own.',
                    ),
                    icon: Icons.vaccines_outlined,
                  )
                else ...[
                  const SizedBox(height: 4),
                  FarmSectionHead(
                    title: copy(
                      'টিকার ক্রম — কাছেরটা আগে',
                      'Vaccine order — soonest first',
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final (i, raw) in _farmSortedDoses(rows).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _FarmVaccineCard(
                        scope: scope,
                        raw: raw,
                        seq: i + 1,
                      ),
                    ),
                ],
                if (rows.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  FarmSectionHead(
                    title: copy(
                      'টিকা কোর্স কীভাবে দেখানো হয়',
                      'How a course is shown',
                    ),
                  ),
                  if (courseSteps.isEmpty && repeatEvery == null)
                    FarmEmpty(
                      title: copy('কোর্স পাঠানো হয়নি', 'No course sent'),
                      body: copy(
                        'এই টিকার কোর্সের ধাপ এখনো নেই।',
                        'The server sent no course steps for this vaccine.',
                      ),
                      icon: Icons.repeat_outlined,
                    )
                  else
                    FarmCard(
                      child: Column(
                        children: [
                          FarmKeyValue(
                            label: copy('টিকা', 'Vaccine'),
                            value: FarmJson.text(
                              next['diseaseNameBn'],
                              copy('নাম নেই', 'Unnamed'),
                            ),
                          ),
                          FarmKeyValue(
                            label: copy('বর্তমান ডোজ', 'Current dose'),
                            value: FarmJson.text(next['doseNo'], '—'),
                          ),
                          for (final step in courseSteps)
                            FarmKeyValue(
                              label: copy(
                                'ডোজ ${copy.text(step['doseNo'])}',
                                'Dose ${FarmJson.text(step['doseNo'], '—')}',
                              ),
                              value: _planWindow(
                                FarmJson.text(step['dueOnKey']),
                                FarmJson.text(step['windowEndKey']),
                              ),
                            ),
                          if (repeatEvery != null)
                            FarmKeyValue(
                              label: copy('পুনরাবৃত্তি', 'Repeats'),
                              value: copy(
                                'প্রতি ${copy.text(repeatEvery)} দিন',
                                'every $repeatEvery days',
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One vaccine dose, styled the same enterprise way as the deworming dose
/// card: a status-coloured left edge, a sequence badge, a large due-date
/// headline, and the full instructions written out rather than clipped.
class _FarmVaccineCard extends StatelessWidget {
  const _FarmVaccineCard({
    required this.scope,
    required this.raw,
    required this.seq,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final int seq;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final state = FarmJson.text(raw['state']).toUpperCase();
    final tone = _planStateTone(state);
    final (fg, bg) = FarmChip.colors(tone);
    final title = FarmJson.text(
      raw['diseaseNameBn'] ?? raw['diseaseCode'],
      copy('টিকার নাম নেই', 'Unnamed vaccine'),
    );
    final doseNo = FarmJson.text(raw['doseNo']);
    final when = _planWindow(
      FarmJson.text(raw['plannedOnKey']),
      FarmJson.text(raw['windowEndKey']),
    );
    final steps = FarmJson.rows(FarmJson.map(raw['course']), 'steps');
    final isNext = FarmJson.flag(raw['isNext']);
    final lines = [
      if (FarmJson.flag(raw['needsWeight']))
        copy(
          'ওজন মেপে নিন — ডোজ ওজনের ওপর নির্ভর করে।',
          'Weigh the animal first — the dose depends on it.',
        ),
      if (FarmJson.text(raw['instructionsBn']).isNotEmpty)
        FarmJson.text(raw['instructionsBn']),
      ..._planTextList(raw['labelChecksBn']),
      if (FarmJson.text(raw['vetNoteBn']).isNotEmpty)
        FarmJson.text(raw['vetNoteBn']),
    ];
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: FarmPalette.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F0B1324),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                decoration: BoxDecoration(
                  color: fg,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(14),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: bg,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              copy.digits('$seq'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              when.isEmpty
                                  ? copy('তারিখ নির্ধারিত নয়', 'No date set')
                                  : copy.digits(when),
                              style: const TextStyle(
                                fontSize: 17,
                                height: 24 / 17,
                                fontWeight: FontWeight.w700,
                                color: FarmPalette.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FarmChip(
                            icon: _planStateIcon(state),
                            label: _planStateLabel(copy, state),
                            tone: tone,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FarmIconTile(
                            icon: Icons.vaccines_outlined,
                            tone: tone,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    height: 21 / 15,
                                    fontWeight: FontWeight.w600,
                                    color: FarmPalette.ink,
                                  ),
                                ),
                                if (doseNo.isNotEmpty)
                                  Text(
                                    copy(
                                      'ডোজ ${copy.digits(doseNo)}',
                                      'Dose $doseNo',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: FarmPalette.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (lines.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          lines.join('\n'),
                          style: const TextStyle(
                            fontSize: 13,
                            height: 19 / 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      ],
                      if (steps.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final step in steps)
                              FarmChip(
                                icon: Icons.repeat,
                                label: [
                                  copy(
                                    'ডোজ ${copy.text(step['doseNo'])}',
                                    'Dose ${FarmJson.text(step['doseNo'], '—')}',
                                  ),
                                  if (FarmJson.text(step['dueOnKey'])
                                      .isNotEmpty)
                                    copy.digits(
                                      FarmJson.text(step['dueOnKey']),
                                    ),
                                ].join(' · '),
                                tone: FarmTone.neutral,
                              ),
                          ],
                        ),
                      ],
                      if (isNext) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.priority_high_rounded,
                                size: 15,
                                color: fg,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  copy(
                                    'এটিই পরবর্তী ডোজ',
                                    'This is the next dose',
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Record a vaccine (design: RecordVaccine).
class FarmRecordVaccinePage extends StatefulWidget {
  const FarmRecordVaccinePage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmRecordVaccinePage> createState() => _FarmRecordVaccinePageState();
}

class _FarmRecordVaccinePageState extends State<FarmRecordVaccinePage> {
  final lot = TextEditingController();
  final giver = TextEditingController();
  final typed = TextEditingController();
  List<Map<String, dynamic>> open = const [];
  String? vaccineId;
  String? error;
  bool saving = false;

  @override
  void dispose() {
    lot.dispose();
    typed.dispose();
    giver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('টিকা দিয়েছি', 'Vaccine given'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('সংরক্ষণ হচ্ছে…', 'Saving…')
            : copy('সংরক্ষণ', 'Save'),
        icon: Icons.save_outlined,
        onPressed: saving ? null : _save,
      ),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.route(
            'GET',
            '/vaccination/animals/${widget.animalId}/plan',
          ),
          builder: (data, reload) {
            final plan = FarmJson.map(data['plan'] ?? data);
            final rows = open = _farmOpenDoses(data);
            vaccineId ??= rows.length == 1
                ? FarmJson.text(rows.first['id'])
                : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (rows.isEmpty)
                  FarmEmpty(
                    title: copy('এখন কোনো টিকা বাকি নেই', 'No vaccine is due'),
                    body: copy(
                      'এই প্রাণীর সূচিতে দেওয়ার মতো টিকা পাওয়া যায়নি।',
                      'There is no vaccine to give in this animal’s schedule.',
                    ),
                    icon: Icons.vaccines_outlined,
                  )
                else
                  for (final raw in rows)
                    FarmChoiceTile(
                      title: FarmJson.text(
                        raw['diseaseNameBn'] ?? raw['diseaseCode'],
                        copy('টিকা', 'Vaccine'),
                      ),
                      subtitle: [
                        if (FarmJson.text(raw['plannedOnKey']).isNotEmpty)
                          copy.date(FarmJson.text(raw['plannedOnKey'])),
                        if (FarmJson.integer(raw['doseNo']) != null)
                          copy(
                            'ডোজ ${copy.digits('${FarmJson.integer(raw['doseNo'])}')}',
                            'Dose ${FarmJson.integer(raw['doseNo'])}',
                          ),
                      ].join(' · '),
                      icon: Icons.vaccines_outlined,
                      selected: vaccineId == FarmJson.text(raw['id']),
                      onTap: () =>
                          setState(() => vaccineId = FarmJson.text(raw['id'])),
                    ),
                FarmReadField(
                  label: copy('তারিখ', 'Date'),
                  value: copy.date(_planToday()),
                ),
                FarmField(
                  label: copy('টিকার নাম (ঐচ্ছিক)', 'Vaccine name (optional)'),
                  controller: typed,
                ),
                FarmField(
                  label: copy('ব্যাচ / লট (ঐচ্ছিক)', 'Batch / lot (optional)'),
                  controller: lot,
                ),
                if (FarmJson.flag(plan['releaseHeld']))
                  FarmNotice(
                    copy(
                      'আজ প্রাণীটি সুস্থ আছে বলে জানানো হয়নি। অসুস্থ প্রাণীকে টিকা দেওয়ার আগে ডাক্তারের পরামর্শ নিন।',
                      'This animal has not been reported well today. Ask a vet before vaccinating a sick animal.',
                    ),
                    tone: FarmTone.warn,
                    icon: Icons.warning_amber_rounded,
                  ),
                if (error != null)
                  FarmNotice(
                    error!,
                    tone: FarmTone.error,
                    icon: Icons.error_outline,
                  ),
                FarmField(
                  label: copy('কে দিয়েছেন', 'Given by'),
                  controller: giver,
                ),
                FarmNotice(
                  copy(
                    'এটি শেষ হলে পরের বুস্টারের তারিখ নিজে বসবে। তারিখ হাতে বদলাবেন না।',
                    'The next booster date is set automatically. Do not change dates by hand.',
                  ),
                  tone: FarmTone.info,
                  icon: Icons.info_outline,
                ),
                FarmNotice(
                  copy(
                    'নতুন প্রাণী হলে কৃমিনাশক দেওয়ার পর নির্দিষ্ট দিন অপেক্ষা করে তবেই টিকা সূচিতে আসে।',
                    'For a new animal the vaccine schedule unlocks only after the deworming wait.',
                  ),
                  tone: FarmTone.warn,
                  icon: Icons.schedule,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _save() async {
    final copy = widget.scope.copy;
    final item = open
        .where((r) => FarmJson.text(r['id']) == vaccineId)
        .firstOrNull;
    if (item == null) {
      setState(
        () => error = copy('কোন টিকা দিয়েছেন বাছুন।', 'Choose the vaccine.'),
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await _farmSaveVaccine(
        widget.scope,
        widget.animalId,
        item,
        batchNo: lot.text.trim(),
        givenBy: giver.text.trim(),
        typedName: typed.text.trim(),
      );
      if (!mounted) return;
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, copy));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

/// New animal care rule (design: NewAnimalCare) — deworm first, vaccine after.
/// The wait days come from the admin policy, never from the app.
class FarmNewAnimalCarePage extends StatelessWidget {
  const FarmNewAnimalCarePage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('নতুন প্রাণীর যত্ন', 'New animal care'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.route(
            'GET',
            '/care-plan/new-animal?animalId=$animalId',
          ),
          builder: (data, reload) {
            final policy = FarmJson.map(data['policy']);
            final timeline = FarmJson.map(data['timeline']);
            final steps = FarmJson.rows(timeline, 'steps');
            final dewormWait = FarmJson.text(policy['dewormWaitDays'], '—');
            final vaccineGap = FarmJson.text(policy['vaccineGapDays'], '—');
            final maxHold = FarmJson.text(policy['maxHoldDays'], '—');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        FarmJson.text(data['animalLabel']),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: FarmPalette.ink,
                        ),
                      ),
                      Text(
                        copy(
                          'নতুন প্রাণীকে প্রথমে কৃমিনাশক, তারপর টিকা। এই নিয়ম অ্যাডমিন বদলাতে পারেন।',
                          'A new animal gets dewormed first, then vaccinated. Admins can change this rule.',
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          color: FarmPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (!FarmJson.flag(policy['enabled']))
                  FarmNotice(
                    copy(
                      'এই নিয়ম এখন অ্যাডমিন বন্ধ রেখেছেন।',
                      'The admin has this rule switched off.',
                    ),
                    tone: FarmTone.warn,
                    icon: Icons.pause_circle_outline,
                  ),
                if (steps.isEmpty)
                  FarmEmpty(
                    title: copy('নিয়ম এখনো আসেনি', 'No rule received'),
                    body: copy(
                      'নিয়ম এলে ধাপগুলো এখানে দেখা যাবে।',
                      'The steps appear once the server sends the rule.',
                    ),
                    icon: Icons.rule_outlined,
                  )
                else
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _FarmCareStepRow(
                        copy: copy,
                        index: i + 1,
                        raw: steps[i],
                        dewormWait: copy.digits(dewormWait),
                        vaccineGap: copy.digits(vaccineGap),
                        maxHold: copy.digits(maxHold),
                      ),
                    ),
                FarmNotice(
                  copy(
                    'এই সময়ে টিকার কার্ড লুকানো থাকে, মোছা হয় না। সময় এলে নিজে ফিরে আসে।',
                    'During this window the vaccine card is hidden, not deleted. It returns on its own.',
                  ),
                  icon: Icons.visibility_off_outlined,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('কৃমিনাশক সূচি দেখুন', 'Open the deworming plan'),
                  icon: Icons.medication_outlined,
                  kind: FarmButtonKind.outline,
                  onPressed: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.dewormPlan,
                    animalId: animalId,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One row of the new-animal timeline. The copy is local so both languages
/// work; the codes, dates and states come from the server.
class _FarmCareStepRow extends StatelessWidget {
  const _FarmCareStepRow({
    required this.copy,
    required this.index,
    required this.raw,
    required this.dewormWait,
    required this.vaccineGap,
    required this.maxHold,
  });
  final FarmCopy copy;
  final int index;
  final Map<String, dynamic> raw;
  final String dewormWait;
  final String vaccineGap;
  final String maxHold;

  @override
  Widget build(BuildContext context) {
    final code = FarmJson.text(raw['code']);
    final state = FarmJson.text(raw['state'], 'BLOCKED');
    final when = FarmJson.text(
      raw['doneKey'] ?? raw['fromKey'],
      copy('নির্ধারিত নেই', 'Not scheduled'),
    );
    final (title, detail) = switch (code) {
      'REGISTER' => (
        copy('নিবন্ধন ও ওজন', 'Registration and weight'),
        copy('প্রাণী যোগ ও ওজন মাপা', 'Add the animal and weigh it'),
      ),
      'WAIT_DEWORM' => (
        copy('অপেক্ষা $dewormWait দিন', 'Wait $dewormWait days'),
        copy(
          'প্রাণীকে নতুন জায়গায় মানিয়ে নিতে দিন',
          'Let the animal settle in first',
        ),
      ),
      'DEWORM' => (
        copy('কৃমিনাশক', 'Dewormer'),
        copy('ওষুধ বেছে দিন', 'Choose the medicine'),
      ),
      'WAIT_VACCINE' => (
        copy('অপেক্ষা $vaccineGap দিন', 'Wait $vaccineGap days'),
        copy('কৃমিনাশকের পর', 'After the dewormer'),
      ),
      'VACCINE' => (
        copy('টিকা শুরু', 'Vaccination starts'),
        copy(
          'কৃমিনাশক না দিলে সর্বোচ্চ $maxHold দিন আটকে থাকবে',
          'Held at most $maxHold days without a dewormer',
        ),
      ),
      _ => (code, ''),
    };
    final tone = switch (state) {
      'DONE' => FarmTone.primary,
      'DUE' => FarmTone.warn,
      'WAIT' => FarmTone.info,
      _ => FarmTone.neutral,
    };
    final label = switch (state) {
      'DONE' => copy('হয়েছে', 'Done'),
      'DUE' => copy('আসছে', 'Due'),
      'WAIT' => copy('অপেক্ষা', 'Waiting'),
      _ => copy('পরে', 'Later'),
    };
    return FarmRow(
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: FarmChip.colors(tone).$2,
        child: Text(
          copy.digits('$index'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: FarmChip.colors(tone).$1,
          ),
        ),
      ),
      title: title,
      subtitle: '$detail · $when',
      trailing: FarmChip(
        icon: switch (state) {
          'DONE' => Icons.check_circle_outline,
          'DUE' => Icons.notifications_active_outlined,
          'WAIT' => Icons.schedule,
          _ => Icons.lock_outline,
        },
        label: label,
        tone: tone,
      ),
    );
  }
}

/// Dose a whole group (design: GroupDose). Pregnant animals and calves are
/// excluded by the server; the app shows the reason.
class FarmGroupDosePage extends StatefulWidget {
  const FarmGroupDosePage({
    required this.scope,
    this.preselect = const {},
    super.key,
  });
  final FarmScope scope;

  /// Animals ticked in the animal list; only those that have this work due
  /// are kept when a work is chosen.
  final Set<String> preselect;

  @override
  State<FarmGroupDosePage> createState() => _FarmGroupDosePageState();
}

class _FarmGroupDosePageState extends State<FarmGroupDosePage> {
  final typed = TextEditingController();
  final selected = <String>{};
  final failed = <String, String>{};
  late Future<List<Map<String, dynamic>>> future = _load();
  List<Map<String, dynamic>> tasks = const [];
  String? work;
  String? proofId;
  bool confirmed = false;
  bool uploading = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    typed.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = <Map<String, dynamic>>[];
    var cursor = '';
    for (var page = 0; page < 20; page++) {
      final data = await widget.scope.api.farm(
        widget.scope.farmId,
        'care-schedule${cursor.isEmpty ? '' : '?cursor=$cursor'}',
      );
      rows.addAll(
        FarmJson.rows(data, 'tasks').where(
          (r) => const {
            'DUE',
            'TODAY',
            'LATE',
            'OVERDUE',
            'MISSED',
          }.contains(FarmJson.text(r['state']).toUpperCase()),
        ),
      );
      cursor = FarmJson.text(data['nextCursor']);
      if (cursor.isEmpty) break;
    }
    return tasks = rows;
  }

  static String _workOf(Map<String, dynamic> raw) =>
      '${FarmJson.text(raw['kind'])}|${FarmJson.text(raw['titleBn'])}';

  bool get _deworm => work?.startsWith('DEWORM|') ?? false;

  Future<void> _pick() async {
    setState(() {
      uploading = true;
      error = null;
    });
    try {
      final id = await _farmPickProof(widget.scope);
      if (mounted && id != null) setState(() => proofId = id);
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, widget.scope.copy));
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('দলকে ডোজ', 'Dose a group'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('জমা হচ্ছে…', 'Submitting…')
            : copy(
                '${copy.digits('${selected.length}')}টিকে দেওয়া হয়েছে লিখুন',
                'Record for ${selected.length}',
              ),
        icon: Icons.check_circle_outline,
        onPressed: selected.isEmpty || saving || uploading ? null : _submit,
      ),
      children: [
        FarmAsync<List<Map<String, dynamic>>>(
          key: ObjectKey(future),
          copy: copy,
          load: () => future,
          builder: (rows, reload) {
            final works = <String, List<Map<String, dynamic>>>{};
            for (final raw in rows) {
              (works[_workOf(raw)] ??= []).add(raw);
            }
            if (works.isEmpty) {
              return FarmEmpty(
                title: copy('আজ কোনো ডোজ বাকি নেই', 'No dose is due today'),
                body: copy(
                  'টিকা বা কৃমিনাশকের সময় হলে প্রাণীগুলো এখানে আসবে।',
                  'Animals appear here when a vaccine or deworming is due.',
                ),
                icon: Icons.vaccines_outlined,
              );
            }
            final shown = works[work] ?? const <Map<String, dynamic>>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmSectionHead(title: copy('কোন ডোজ?', 'Which dose?')),
                for (final entry in works.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmChoiceTile(
                      title: entry.key.split('|').last,
                      subtitle: copy(
                        '${copy.digits('${entry.value.length}')}টি প্রাণী',
                        '${entry.value.length} animals',
                      ),
                      icon: entry.key.startsWith('VACCINE|')
                          ? Icons.vaccines_outlined
                          : Icons.medication_outlined,
                      selected: work == entry.key,
                      onTap: saving
                          ? null
                          : () => setState(() {
                              work = entry.key;
                              selected
                                ..clear()
                                ..addAll(
                                  entry.value
                                      .map((r) => FarmJson.text(r['animalId']))
                                      .where(widget.preselect.contains),
                                );
                              failed.clear();
                            }),
                    ),
                  ),
                if (shown.isNotEmpty) ...[
                  FarmSectionHead(
                    title: copy('কোন প্রাণী?', 'Which animals?'),
                    action: copy('সব বাছুন', 'Select all'),
                    onAction: () => setState(
                      () => selected.addAll(
                        shown.map((r) => FarmJson.text(r['animalId'])),
                      ),
                    ),
                  ),
                  for (final raw in shown) _animal(raw, copy),
                  FarmField(
                    label: _deworm
                        ? copy('ওষুধের নাম *', 'Medicine name *')
                        : copy('টিকার নাম (ঐচ্ছিক)', 'Vaccine name (optional)'),
                    controller: typed,
                  ),
                  if (_deworm)
                    _FarmDoseProof(
                      scope: scope,
                      hasPhoto: proofId != null,
                      busy: uploading,
                      confirmed: confirmed,
                      onPick: _pick,
                      onConfirm: (v) => setState(() => confirmed = v),
                    ),
                ],
                if (error != null)
                  FarmNotice(
                    error!,
                    tone: FarmTone.error,
                    icon: Icons.error_outline,
                  ),
                FarmNotice(
                  copy(
                    'প্রতিটি প্রাণীর আলাদা রেকর্ড হয়। ওজন পুরোনো বা প্রাণী অসুস্থ হলে সেটি বাদ পড়বে এবং কারণ দেখাবে। গর্ভবতী ও দুধ দেওয়া প্রাণীতে আগে লেবেল দেখুন।',
                    'Each animal gets its own record. An animal with an old weight or reported unwell is skipped with the reason. Check the label for pregnant and milking animals.',
                  ),
                  icon: Icons.shield_outlined,
                  tone: FarmTone.neutral,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _animal(Map<String, dynamic> raw, FarmCopy copy) {
    final id = FarmJson.text(raw['animalId']);
    final tag = FarmJson.text(raw['tagNumber']);
    void toggle() => setState(() {
      if (!selected.remove(id)) selected.add(id);
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FarmRow(
        leading: Checkbox(
          value: selected.contains(id),
          onChanged: saving ? null : (_) => toggle(),
          activeColor: FarmPalette.primary,
        ),
        title: FarmJson.text(raw['name'], copy('প্রাণী', 'Animal')),
        subtitle: [
          if (tag.isNotEmpty) copy('ট্যাগ ${copy.digits(tag)}', 'Tag $tag'),
          failed[id] ?? copy.date(FarmJson.text(raw['dueKey'])),
        ].join(' · '),
        trailing: failed.containsKey(id)
            ? const Icon(Icons.error_outline, color: FarmPalette.errorInk)
            : null,
        onTap: saving ? null : toggle,
      ),
    );
  }

  Future<void> _submit() async {
    final scope = widget.scope;
    final copy = scope.copy;
    final name = typed.text.trim();
    final missing = !_deworm
        ? null
        : name.length < 2
        ? copy('ওষুধের নাম লিখুন।', 'Type the medicine name.')
        : proofId == null
        ? copy('ওষুধের ছবি দিন।', 'Add a photo of the medicine.')
        : !confirmed
        ? copy('খাওয়ানোর ঘরে টিক দিন।', 'Tick the confirmation box.')
        : null;
    if (missing != null) {
      setState(() => error = missing);
      return;
    }
    setState(() {
      saving = true;
      error = null;
      failed.clear();
    });
    final rows = tasks
        .where(
          (r) =>
              _workOf(r) == work &&
              selected.contains(FarmJson.text(r['animalId'])),
        )
        .toList();
    var done = 0;
    for (final raw in rows) {
      final id = FarmJson.text(raw['animalId']);
      try {
        final taskId = FarmJson.text(raw['id']);
        final plan = await scope.api.route(
          'GET',
          '/${_deworm ? 'deworming' : 'vaccination'}/animals/$id/plan',
        );
        final item = _farmOpenDoses(plan)
            .where((r) => taskId.endsWith(':${FarmJson.text(r['id'])}'))
            .firstOrNull;
        if (item == null) {
          failed[id] = copy('সূচি বদলে গেছে', 'The schedule changed');
          continue;
        }
        if (_deworm) {
          await _farmSaveDeworm(
            scope,
            id,
            itemId: FarmJson.text(item['id']),
            proofId: proofId,
            typedName: name,
          );
        } else {
          await _farmSaveVaccine(scope, id, item, typedName: name);
        }
        done++;
        selected.remove(id);
      } catch (e) {
        failed[id] = _farmFail(e, copy);
      }
    }
    if (!mounted) return;
    setState(() {
      saving = false;
      confirmed = false;
      if (done > 0) future = _load();
      error = failed.isEmpty
          ? null
          : copy(
              '${copy.digits('${failed.length}')}টি প্রাণীর রেকর্ড হয়নি। কারণ তালিকায় দেখুন।',
              '${failed.length} animals were not recorded. See the reason in the list.',
            );
    });
    if (done > 0) {
      _farmToast(
        context,
        copy(
          '${copy.digits('$done')}টি প্রাণীর রেকর্ড হয়েছে',
          'Recorded for $done animals',
        ),
      );
    }
  }
}
