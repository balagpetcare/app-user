part of '../../main.dart';

// -------------------------------------------------------- sections comparison

class FarmSectionsPage extends StatelessWidget {
  const FarmSectionsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('সব বিভাগের তুলনা', 'Compare sections'),
      subtitle: scope.site.name.isEmpty
          ? copy('আজকের অবস্থা', 'Today at a glance')
          : copy(
              '${scope.site.name} · সব বিভাগের আজকের অবস্থা',
              '${scope.site.name} · every section today',
            ),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.route('GET', '/site/overview'),
          isEmpty: (data) => FarmJson.rows(data, 'sections').isEmpty,
          empty: FarmEmpty(
            title: copy('কোনো বিভাগ নেই', 'No sections yet'),
            body: copy(
              'খামার সেটিংস থেকে বিভাগ যোগ করুন।',
              'Add a section from farm settings.',
            ),
            icon: Icons.grid_view_outlined,
            action: copy('সেটিংস', 'Settings'),
            onAction: () => FarmNav.open(context, scope, FarmPage.farmSettings),
          ),
          builder: (data, reload) {
            final sections = FarmJson.rows(data, 'sections');
            return Column(
              children: [
                for (final raw in sections) ...[
                  _FarmSectionCompareCard(scope: scope, raw: raw),
                  const SizedBox(height: 12),
                ],
                FarmCard(
                  onTap: () =>
                      FarmNav.open(context, scope, FarmPage.farmSettings),
                  child: Row(
                    children: [
                      const FarmIconTile(
                        icon: Icons.add_circle_outline,
                        tone: FarmTone.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              copy('নতুন বিভাগ যোগ করুন', 'Add a section'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: FarmPalette.ink,
                              ),
                            ),
                            Text(
                              copy('ছাগল, মুরগি, হাঁস', 'Goat, poultry, duck'),
                              style: const TextStyle(
                                fontSize: 14,
                                color: FarmPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (sections.any(
                  (s) => (FarmJson.number(s['monthNetTk']) ?? 0) != 0,
                )) ...[
                  const SizedBox(height: 16),
                  FarmSectionHead(
                    title: copy(
                      'বিভাগের আয়-ব্যয় (এ মাস)',
                      'Section income and cost (this month)',
                    ),
                  ),
                  FarmCard(
                    child: Column(
                      children: [
                        for (final row in sections)
                          FarmKeyValue(
                            label: FarmJson.text(
                              row['name'],
                              copy('বিভাগ', 'Section'),
                            ),
                            value: _farmTk(copy, row['monthNetTk']),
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

class _FarmSectionCompareCard extends StatelessWidget {
  const _FarmSectionCompareCard({required this.scope, required this.raw});
  final FarmScope scope;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final overdue = FarmJson.integer(raw['overdueTasks']) ?? 0;
    final pending = FarmJson.integer(raw['pendingRequests']) ?? 0;
    final attention = overdue > 0 || pending > 0;
    final metrics = [
      (
        copy.digits('${FarmJson.integer(raw['animals']) ?? 0}'),
        copy('প্রাণী', 'Animals'),
      ),
      (
        copy.digits(_farmFigure(FarmJson.number(raw['milkTodayL']) ?? 0)),
        copy('দুধ (লি)', 'Milk (L)'),
      ),
      (
        copy.digits('${FarmJson.integer(raw['openTasks']) ?? 0}'),
        copy('খোলা কাজ', 'Open tasks'),
      ),
      (copy.digits('$overdue'), copy('দেরি', 'Overdue')),
    ];
    return FarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  FarmJson.text(raw['name'], copy('বিভাগ', 'Section')),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
              ),
              FarmChip(
                icon: attention
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline,
                label: overdue > 0
                    ? copy(
                        '${copy.digits('$overdue')} কাজ দেরি',
                        '$overdue tasks late',
                      )
                    : pending > 0
                    ? copy(
                        '${copy.digits('$pending')} অনুরোধ অপেক্ষায়',
                        '$pending requests waiting',
                      )
                    : copy('ঠিক আছে', 'On track'),
                tone: attention ? FarmTone.warn : FarmTone.primary,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            copy(FarmJson.text(raw['labelBn']), FarmJson.text(raw['labelEn'])),
            style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final m in metrics)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        m.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      Text(
                        m.$2,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 12,
                          color: FarmPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FarmButton(
                  label: copy('খুলুন', 'Open'),
                  kind: FarmButtonKind.outline,
                  onPressed: () => FarmNav.open(
                    context,
                    FarmScope(
                      controller: scope.controller,
                      api: scope.api,
                      site: scope.site,
                      section: FarmSectionInfo(raw),
                    ),
                    FarmPage.home,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FarmButton(
                  label: copy('আজকের আপডেট', 'Today’s update'),
                  onPressed: () => FarmNav.open(
                    context,
                    FarmScope(
                      controller: scope.controller,
                      api: scope.api,
                      site: scope.site,
                      section: FarmSectionInfo(raw),
                    ),
                    FarmPage.dailyUpdate,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The five ration groups an animal's stage belongs to; null when the farm has
/// not set the stage yet.
String? _farmAnimalGroup(String stage) => switch (stage) {
  'FATTENING' => 'FATTENING',
  'DAIRY_MILKING' || 'DRY' || 'CLOSE_UP' => 'DAIRY',
  'HEIFER' => 'HEIFER',
  'CALF' => 'CALF',
  'GROWING' => 'GROWING',
  // Neither eats from a group mix, so they are not counted in one.
  'BREEDING_BULL' => 'BULL',
  'SICK_ISOLATED' => 'SICK',
  _ => null,
};

/// The short group name the list's filter chips use (design page 3).
String _farmAnimalGroupLabel(String group, FarmCopy copy) => switch (group) {
  'FATTENING' => copy('মোটাতাজা', 'Fattening'),
  'DAIRY' => copy('গাই', 'Cow'),
  'HEIFER' => copy('বকনা', 'Heifer'),
  'CALF' => copy('বাছুর', 'Calf'),
  'GROWING' => copy('বাড়ন্ত এঁড়ে', 'Growing'),
  'BULL' => copy('ষাঁড়', 'Breeding bull'),
  'SICK' => copy('অসুস্থ', 'Sick'),
  _ => copy('দল নেই', 'No group'),
};

String _stageLabel(String stage, FarmCopy copy) => switch (stage) {
  'DAIRY_MILKING' => copy('দুগ্ধবতী', 'Milking'),
  'DRY' => copy('শুকনো', 'Dry'),
  'CLOSE_UP' => copy('প্রসবের কাছাকাছি', 'Close-up'),
  'HEIFER' => copy('বকনা', 'Heifer'),
  'CALF' => copy('বাছুর', 'Calf'),
  'GROWING' => copy('বাড়ন্ত', 'Growing'),
  'FATTENING' => copy('মোটাতাজা', 'Fattening'),
  'BREEDING_BULL' => copy('প্রজনন ষাঁড়', 'Breeding bull'),
  'SICK_ISOLATED' => copy('অসুস্থ', 'Sick'),
  _ => copy('জানি না', 'Unknown'),
};

String _farmLogKind(String kind, FarmCopy copy) => switch (kind.toUpperCase()) {
  'MILK' => copy('দুধ', 'Milk'),
  'FEED' => copy('খাবার', 'Feed'),
  'MEDICINE' => copy('ওষুধ', 'Medicine'),
  'HEALTH' => copy('অসুস্থতা', 'Health'),
  'NOTE' => copy('নোট', 'Note'),
  'EGG' => copy('ডিম', 'Eggs'),
  'DEATH' => copy('মৃত্যু', 'Deaths'),
  _ => copy('এন্ট্রি', 'Entry'),
};

String _farmSessionLabel(String session, FarmCopy copy) =>
    switch (session.toUpperCase()) {
      'MORNING' => copy('সকাল', 'Morning'),
      'EVENING' => copy('বিকাল', 'Evening'),
      'NOON' => copy('দুপুর', 'Noon'),
      _ => session,
    };

String _farmCareState(String state, FarmCopy copy) =>
    switch (state.toUpperCase()) {
      'LATE' || 'OVERDUE' || 'MISSED' => copy('দেরি হয়ে গেছে', 'Overdue'),
      'DUE' || 'TODAY' => copy('আজ করণীয়', 'Due today'),
      'SOON' => copy('কাছে এসেছে', 'Due soon'),
      _ => copy('আসছে', 'Upcoming'),
    };

String _farmInitial(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
}

String _farmMemberStatus(String status, FarmCopy copy) =>
    switch (status.toUpperCase()) {
      'ACTIVE' => copy('সক্রিয়', 'Active'),
      'INVITED' => copy('ডাকা হয়েছে', 'Invited'),
      'REMOVED' => copy('সরানো হয়েছে', 'Removed'),
      _ => status,
    };

/// True when the herd status says this animal has no usable weight today.
bool _farmNeedsWeight(Map<String, dynamic> raw) {
  final status = FarmJson.text(raw['weightStatus']).toUpperCase();
  if (status == 'MISSING' || status == 'STALE') return true;
  return FarmJson.number(raw['weightKg']) == null;
}

// -------------------------------------------------------------- daily update

class FarmDailyUpdatePage extends StatefulWidget {
  const FarmDailyUpdatePage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmDailyUpdatePage> createState() => _FarmDailyUpdatePageState();
}

class _FarmDailyUpdatePageState extends State<FarmDailyUpdatePage> {
  final milk = TextEditingController();
  final problem = TextEditingController();
  bool milkUse = true;
  bool feedUse = true;
  String? message;
  bool saving = false;

  @override
  void dispose() {
    milk.dispose();
    problem.dispose();
    super.dispose();
  }

  Future<void> submit(void Function() reload) async {
    final scope = widget.scope;
    final copy = scope.copy;
    final day = _planToday();
    final liters = _feedNumber(milk.text);
    final bodies = <Map<String, dynamic>>[
      if (milkUse && liters != null && liters > 0)
        {
          'kind': 'MILK',
          'quantity': liters,
          'session': DateTime.now().hour < 12 ? 'MORNING' : 'EVENING',
          'date': day,
        },
      if (feedUse) {'kind': 'FEED', 'asPerRation': true, 'date': day},
      if (problem.text.trim().isNotEmpty)
        {'kind': 'HEALTH', 'note': problem.text.trim(), 'date': day},
    ];
    if (bodies.isEmpty) return;
    setState(() {
      saving = true;
      message = null;
    });
    try {
      for (final body in bodies) {
        await scope.api.post(scope.farmId, 'daily', body);
      }
      milk.clear();
      problem.clear();
      reload();
      if (mounted) {
        setState(
          () => message = copy(
            'আজকের আপডেট জমা হয়েছে।',
            'Today’s update was submitted.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = copy(
            'জমা দেওয়া যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
            'Could not submit. Check the connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('আজকের আপডেট', 'Today’s update'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final results = await Future.wait([
              scope.api.farm(scope.farmId, 'daily'),
              scope.api.farm(scope.farmId, 'tasks'),
            ]);
            return {'daily': results[0], 'tasks': results[1]};
          },
          builder: (data, reload) {
            final daily = FarmJson.map(data['daily']);
            final items = FarmJson.rows(daily, 'items');
            final summary = FarmJson.map(daily['summary']);
            final checklist = FarmJson.rows(data['tasks'], 'tasks');
            final done = checklist
                .where(
                  (c) => FarmJson.text(c['status']).toUpperCase() == 'DONE',
                )
                .length;
            final milkTotal = FarmJson.number(summary['milkTotalL']) ?? 0;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        FarmJson.text(daily['date'], copy('আজ', 'Today')),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: FarmPalette.ink,
                        ),
                      ),
                    ),
                    FarmChip(
                      icon: Icons.checklist_rtl,
                      label: copy(
                        [
                          if (summary['milkTotalL'] != null)
                            'দুধ ${copy.digits(_farmFigure(milkTotal))} লি',
                          '${copy.digits('$done')} / ${copy.digits('${checklist.length}')} কাজ',
                        ].join(' · '),
                        [
                          if (summary['milkTotalL'] != null)
                            '${_farmFigure(milkTotal)} L milk',
                          '$done / ${checklist.length} tasks',
                        ].join(' · '),
                      ),
                      tone: checklist.isNotEmpty && done == checklist.length
                          ? FarmTone.primary
                          : FarmTone.warn,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (checklist.isEmpty)
                  FarmEmpty(
                    title: copy(
                      'আজকের চেকলিস্ট তৈরি হয়নি',
                      'No checklist for today',
                    ),
                    body: copy(
                      'কাজের তালিকা থেকে কাজ দিন, এখানে দেখা যাবে।',
                      'Assign tasks and they will show up here.',
                    ),
                    icon: Icons.checklist_rtl,
                  )
                else
                  FarmCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < checklist.length; i++) ...[
                          _FarmChecklistRow(
                            scope: scope,
                            raw: checklist[i],
                            onDone: reload,
                          ),
                          if (i != checklist.length - 1)
                            const Divider(height: 1, color: FarmPalette.border),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                FarmSectionHead(
                  title: copy('আজকের আপডেট লিখুন', 'Write today’s update'),
                ),
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FarmToggleRow(
                        label: copy('দুধ দোয়ানো হয়েছে', 'Milk recorded'),
                        value: milkUse,
                        onChanged: (v) => setState(() => milkUse = v),
                      ),
                      if (milkUse)
                        FarmField(
                          label: copy('দুধ (লিটার)', 'Milk (litres)'),
                          controller: milk,
                          keyboard: TextInputType.number,
                          hint: copy('যেমন: ৯২', 'e.g. 92'),
                        ),
                      _FarmToggleRow(
                        label: copy('খাবার দেওয়া হয়েছে', 'Feed given'),
                        value: feedUse,
                        onChanged: (v) => setState(() => feedUse = v),
                      ),
                      FarmField(
                        label: copy(
                          'কোনো সমস্যা? (ঐচ্ছিক)',
                          'Any problem? (optional)',
                        ),
                        controller: problem,
                        maxLines: 3,
                        hint: copy(
                          'অসুস্থ বা অস্বাভাবিক কিছু',
                          'Anything ill or unusual',
                        ),
                      ),
                      FarmNotice(
                        copy(
                          'ইন্টারনেট না থাকলেও লিখে রাখুন, নেট পেলে নিজে জমা হবে।',
                          'You can write without internet; it submits when the network returns.',
                        ),
                        icon: Icons.cloud_off_outlined,
                        tone: FarmTone.neutral,
                      ),
                      if (message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: FarmNotice(
                            message!,
                            tone:
                                message!.startsWith('জমা') ||
                                    message!.startsWith('Today')
                                ? FarmTone.primary
                                : FarmTone.error,
                            icon: Icons.info_outline,
                          ),
                        ),
                      const SizedBox(height: 12),
                      FarmButton(
                        label: saving
                            ? copy('জমা হচ্ছে…', 'Submitting…')
                            : copy('জমা দিন', 'Submit'),
                        icon: Icons.cloud_upload_outlined,
                        onPressed: saving ? null : () => submit(reload),
                      ),
                    ],
                  ),
                ),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FarmSectionHead(
                    title: copy('আজকের এন্ট্রি', 'Today’s entries'),
                  ),
                  for (final raw in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FarmRow(
                        leading: FarmIconTile(
                          icon: switch (FarmJson.text(raw['kind'])
                              .toUpperCase()) {
                            'MILK' => Icons.water_drop_outlined,
                            'FEED' => Icons.grass_outlined,
                            'MEDICINE' => Icons.medication_outlined,
                            'HEALTH' => Icons.health_and_safety_outlined,
                            'EGG' => Icons.egg_outlined,
                            'DEATH' => Icons.remove_circle_outline,
                            _ => Icons.event_note_outlined,
                          },
                          tone: FarmTone.neutral,
                        ),
                        title: [
                          _farmLogKind(FarmJson.text(raw['kind']), copy),
                          if (FarmJson.optional(raw['animalName']) != null)
                            FarmJson.text(raw['animalName']),
                          if (FarmJson.optional(raw['title']) != null)
                            FarmJson.text(raw['title']),
                        ].join(' · '),
                        subtitle: [
                          if (FarmJson.optional(raw['session']) != null)
                            _farmSessionLabel(
                              FarmJson.text(raw['session']),
                              copy,
                            ),
                          if (FarmJson.number(raw['quantity']) != null)
                            '${copy.digits(_farmFigure(FarmJson.number(raw['quantity'])!))} ${FarmJson.text(raw['unit']) == 'COUNT' ? copy('টি', '') : FarmJson.text(raw['unit'])}'
                                .trim(),
                          if (FarmJson.flag(raw['asPerRation']))
                            copy('রেশন অনুযায়ী', 'as per ration'),
                          if (FarmJson.optional(raw['note']) != null)
                            FarmJson.text(raw['note']),
                        ].where((v) => v.isNotEmpty).join(' · '),
                        trailing: FarmJson.flag(raw['mine'])
                            ? Text(
                                copy('আমার', 'Mine'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: FarmPalette.muted,
                                ),
                              )
                            : null,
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

/// One number for a whole flock: eggs collected or birds lost today. Saved as
/// a daily log entry of the section, so the owner sees who wrote what.
class FarmCountEntryPage extends StatefulWidget {
  const FarmCountEntryPage({
    required this.scope,
    required this.kind,
    super.key,
  });
  final FarmScope scope;

  /// `EGG` or `DEATH`.
  final String kind;

  @override
  State<FarmCountEntryPage> createState() => _FarmCountEntryPageState();
}

class _FarmCountEntryPageState extends State<FarmCountEntryPage> {
  final count = TextEditingController();
  final note = TextEditingController();
  bool saving = false;
  int revision = 0;

  bool get _eggs => widget.kind == 'EGG';

  @override
  void dispose() {
    count.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final scope = widget.scope;
    final copy = scope.copy;
    final value = _feedNumber(count.text);
    if (value == null || value <= 0 || value != value.roundToDouble()) {
      _farmToast(
        context,
        copy('পূর্ণ সংখ্যায় লিখুন।', 'Enter a whole number.'),
      );
      return;
    }
    setState(() => saving = true);
    try {
      await scope.api.post(scope.farmId, 'daily', {
        'kind': widget.kind,
        'quantity': value.round(),
        'unit': 'COUNT',
        if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
        'date': _planToday(),
      });
      if (!mounted) return;
      count.clear();
      note.clear();
      setState(() => revision++);
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
    } catch (error) {
      if (mounted) _farmToast(context, _farmFail(error, copy));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    String pieces(Object? value) {
      final n = _farmFigure(FarmJson.number(value) ?? 0);
      return copy('${copy.digits(n)}টি', n);
    }

    return FarmScaffold(
      copy: copy,
      title: _eggs
          ? copy('ডিম লিখুন', 'Record eggs')
          : copy('মৃত্যু লিখুন', 'Record deaths'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('জমা হচ্ছে…', 'Submitting…')
            : copy('জমা দিন', 'Submit'),
        icon: Icons.save_outlined,
        onPressed: saving ? null : _submit,
      ),
      children: [
        FarmCard(
          child: Column(
            children: [
              FarmField(
                label: _eggs
                    ? copy('কয়টি ডিম পেলেন', 'Eggs collected')
                    : copy('কয়টি মারা গেছে', 'Birds lost'),
                controller: count,
                keyboard: TextInputType.number,
              ),
              FarmField(
                label: copy('নোট (ঐচ্ছিক)', 'Note (optional)'),
                controller: note,
                hint: _eggs
                    ? copy('যেমন: ৫টি ভাঙা', 'e.g. 5 broken')
                    : copy(
                        'কারণ বা লক্ষণ জানা থাকলে',
                        'Cause or signs, if known',
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FarmAsync<Map<String, dynamic>>(
          key: ValueKey(revision),
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'daily'),
          builder: (data, reload) {
            final rows = FarmJson.rows(
              data,
              'items',
            ).where((r) => FarmJson.text(r['kind']) == widget.kind).toList();
            final summary = FarmJson.map(data['summary']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmSectionHead(
                  title: copy(
                    'আজ মোট ${pieces(summary[_eggs ? 'eggCount' : 'deathCount'])}',
                    'Today: ${pieces(summary[_eggs ? 'eggCount' : 'deathCount'])}',
                  ),
                ),
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmRow(
                      leading: FarmIconTile(
                        icon: _eggs
                            ? Icons.egg_outlined
                            : Icons.remove_circle_outline,
                        tone: _eggs ? FarmTone.accent : FarmTone.error,
                      ),
                      title: pieces(raw['quantity']),
                      subtitle: FarmJson.optional(raw['note']),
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

class _FarmToggleRow extends StatelessWidget {
  const _FarmToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              color: FarmPalette.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: FarmPalette.primary,
        ),
      ],
    ),
  );
}

class _FarmChecklistRow extends StatelessWidget {
  const _FarmChecklistRow({
    required this.scope,
    required this.raw,
    required this.onDone,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final done = FarmJson.text(raw['status']).toUpperCase() == 'DONE';
    final id = FarmJson.text(raw['id']);
    final overdue = FarmJson.flag(raw['overdue']);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 22,
            color: done ? FarmPalette.primary : FarmPalette.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FarmJson.text(raw['title']),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (FarmJson.optional(raw['detail']) != null ||
                    FarmJson.optional(raw['dueOn']) != null)
                  Text(
                    [
                      FarmJson.text(raw['detail']),
                      if (FarmJson.optional(raw['dueOn']) != null)
                        overdue
                            ? copy(
                                'দেরি · ${FarmJson.text(raw['dueOn'])}',
                                'late · ${FarmJson.text(raw['dueOn'])}',
                              )
                            : FarmJson.text(raw['dueOn']),
                    ].where((v) => v.isNotEmpty).join(' · '),
                    style: TextStyle(
                      fontSize: 13,
                      color: overdue && !done
                          ? FarmPalette.errorInk
                          : FarmPalette.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (!done && id.isNotEmpty)
            TextButton(
              onPressed: () async {
                try {
                  await scope.api.post(scope.farmId, 'tasks/$id/done', {});
                  onDone();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          copy('সংরক্ষণ করা যায়নি', 'Could not save'),
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(copy('হয়েছে', 'Done')),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- ledger

class FarmLedgerPage extends StatefulWidget {
  const FarmLedgerPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmLedgerPage> createState() => _FarmLedgerPageState();
}

class _FarmLedgerPageState extends State<FarmLedgerPage> {
  int range = 0;
  int kind = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    if (!scope.financeVisible) {
      return FarmScaffold(
        copy: copy,
        title: copy('আয়-ব্যয়', 'Income & expense'),
        onBack: () => Navigator.of(context).pop(),
        children: [
          FarmEmpty(
            title: copy('শুধু মালিক দেখতে পারেন', 'Owner only'),
            body: copy(
              'আর্থিক হিসাব ও রেশন মালিকের অনুমতি ছাড়া দেখা যায় না।',
              'Finance and rations need the owner’s permission.',
            ),
            icon: Icons.lock_outline,
          ),
        ],
      );
    }
    return FarmScaffold(
      copy: copy,
      title: copy('আয়-ব্যয়', 'Income & expense'),
      subtitle: copy(
        'শুধু মালিক ও অনুমোদিত ম্যানেজার',
        'Owner and approved managers only',
      ),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmFilters(
          values: [
            copy('এ মাস', 'This month'),
            copy('গত মাস', 'Last month'),
            copy('৩ মাস', '3 months'),
            copy('বছর', 'Year'),
          ],
          index: range,
          icons: const [
            Icons.calendar_today_outlined,
            Icons.history,
            Icons.date_range_outlined,
            Icons.event_outlined,
          ],
          onChanged: (v) => setState(() => range = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final now = DateTime.now();
            String key(DateTime d) => d.toIso8601String().substring(0, 10);
            final to = range == 1
                ? key(DateTime(now.year, now.month, 0))
                : key(now);
            final from = switch (range) {
              0 => key(DateTime(now.year, now.month, 1)),
              1 => key(DateTime(now.year, now.month - 1, 1)),
              2 => key(DateTime(now.year, now.month - 2, 1)),
              _ => key(DateTime(now.year, 1, 1)),
            };
            final results = await Future.wait([
              scope.api.route('GET', '/finance/profit?from=$from&to=$to'),
              scope.api.route('GET', '/finance/charts?from=$from&to=$to'),
            ]);
            return {'profit': results[0], 'charts': results[1]};
          },
          builder: (data, reload) {
            // Both routes wrap their payload one level deeper than the rest.
            final profit = FarmJson.map(FarmJson.map(data['profit'])['profit']);
            final charts = FarmJson.map(FarmJson.map(data['charts'])['charts']);
            final expenseDays = FarmJson.rows(
              charts,
              'expenseTrend',
            ).where((r) => (FarmJson.number(r['amountBdt']) ?? 0) > 0).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy('এ মাসের লাভ', 'Profit this month'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      Text(
                        _farmTk(copy, profit['profitBdt']),
                        style: const TextStyle(
                          fontSize: 28,
                          height: 36 / 28,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FarmKeyValue(
                              label: copy('আয়', 'Income'),
                              value: _farmTk(copy, profit['totalIncomeBdt']),
                            ),
                          ),
                          Expanded(
                            child: FarmKeyValue(
                              label: copy('ব্যয়', 'Cost'),
                              value: _farmTk(copy, profit['totalExpenseBdt']),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FarmSectionHead(title: copy('দৈনিক খরচ', 'Daily cost')),
                if (expenseDays.isEmpty)
                  FarmEmpty(
                    title: copy('খরচ লেখা হয়নি', 'No costs recorded'),
                    body: copy(
                      'খরচ লিখলে এখানে ভাগ দেখা যাবে।',
                      'Record a cost to see the breakdown.',
                    ),
                    icon: Icons.pie_chart_outline,
                  )
                else
                  FarmCard(
                    child: Column(
                      children: [
                        for (final row in expenseDays)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    FarmJson.text(row['date']),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: FarmPalette.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  _farmTk(copy, row['amountBdt']),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: FarmPalette.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                FarmSectionHead(
                  title: copy('লেনদেন', 'Transactions'),
                  action: copy('লিখুন', 'Add'),
                  onAction: () => _farmLedgerSheet(context, scope, reload),
                ),
                FarmFilters(
                  values: [
                    copy('সব', 'All'),
                    copy('আয়', 'Income'),
                    copy('ব্যয়', 'Expense'),
                  ],
                  index: kind,
                  icons: const [
                    Icons.list_alt,
                    Icons.south_west,
                    Icons.north_east,
                  ],
                  onChanged: (v) => setState(() => kind = v),
                ),
                const SizedBox(height: 8),
                FarmAsync<Map<String, dynamic>>(
                  copy: copy,
                  load: () => scope.api.farm(scope.farmId, 'ledger'),
                  isEmpty: (d) => FarmJson.rows(d, 'entries').isEmpty,
                  empty: FarmEmpty(
                    title: copy('কোনো লেনদেন নেই', 'No transactions'),
                    body: copy(
                      'আয় বা খরচ লিখলে এখানে আসবে।',
                      'Income and costs appear here.',
                    ),
                    icon: Icons.receipt_long_outlined,
                  ),
                  builder: (ledger, reloadLedger) {
                    final summary = FarmJson.map(ledger['summary']);
                    final rows = FarmJson.rows(ledger, 'entries').where((e) {
                      if (kind == 0) return true;
                      final direction = FarmJson.text(e['direction'])
                          .toUpperCase();
                      return kind == 1
                          ? direction == 'INCOME'
                          : direction == 'EXPENSE';
                    }).toList();
                    return Column(
                      children: [
                        if (summary['netTk'] != null) ...[
                          FarmCard(
                            child: Column(
                              children: [
                                FarmKeyValue(
                                  label: copy('আয়', 'Income'),
                                  value: _farmTk(copy, summary['incomeTk']),
                                ),
                                FarmKeyValue(
                                  label: copy('ব্যয়', 'Cost'),
                                  value: _farmTk(copy, summary['expenseTk']),
                                ),
                                FarmKeyValue(
                                  label: copy('নিট', 'Net'),
                                  value: _farmTk(copy, summary['netTk']),
                                ),
                                if (FarmJson.number(
                                      summary['costPerLiterTk'],
                                    ) !=
                                    null)
                                  FarmKeyValue(
                                    label: copy(
                                      'লিটার প্রতি খরচ',
                                      'Cost per litre',
                                    ),
                                    value: _farmTk(
                                      copy,
                                      summary['costPerLiterTk'],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        for (final raw in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _FarmLedgerRow(scope: scope, raw: raw),
                          ),
                        if (rows.isEmpty)
                          FarmEmpty(
                            title: copy('এই খাতে কিছু নেই', 'Nothing here yet'),
                            icon: Icons.filter_alt_off_outlined,
                          ),
                        FarmNotice(
                          copy(
                            'লেনদেন মোছা যায় না। ভুল হলে “ভুল ছিল” চিহ্ন দিন, পুরোনো তথ্য থাকবে।',
                            'Transactions are never deleted. Mark a mistake so the original stays.',
                          ),
                          icon: Icons.lock_outline,
                          tone: FarmTone.neutral,
                        ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmLedgerRow extends StatelessWidget {
  const _FarmLedgerRow({required this.scope, required this.raw});
  final FarmScope scope;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final income = FarmJson.text(raw['direction']).toUpperCase() == 'INCOME';
    return FarmRow(
      leading: FarmIconTile(
        icon: income ? Icons.south_west : Icons.north_east,
        tone: income ? FarmTone.primary : FarmTone.error,
      ),
      title: FarmJson.text(raw['labelBn'] ?? raw['category']),
      subtitle: [
        FarmJson.text(raw['date']),
        FarmJson.text(raw['counterparty']),
        if (FarmJson.number(raw['quantity']) != null)
          '${copy.digits(_farmFigure(FarmJson.number(raw['quantity'])!))} ${FarmJson.text(raw['unit']) == 'COUNT' ? copy('টি', '') : FarmJson.text(raw['unit'])}'
              .trim(),
        FarmJson.text(raw['note']),
      ].where((v) => v.isNotEmpty).join(' · '),
      trailing: Text(
        _farmTk(copy, raw['amountTk']),
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: income ? FarmPalette.primary : FarmPalette.errorInk,
        ),
      ),
    );
  }
}

Future<void> _farmLedgerSheet(
  BuildContext context,
  FarmScope scope,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final amount = TextEditingController();
  final note = TextEditingController();
  var income = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (builderContext, setSheet) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy('লেনদেন লিখুন', 'Record a transaction'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FarmFilters(
                  values: [copy('আয়', 'Income'), copy('ব্যয়', 'Expense')],
                  index: income ? 0 : 1,
                  icons: const [Icons.south_west, Icons.north_east],
                  onChanged: (v) => setSheet(() => income = v == 0),
                ),
                const SizedBox(height: 12),
                FarmField(
                  label: copy('টাকা (৳)', 'Amount (৳)'),
                  controller: amount,
                  keyboard: TextInputType.number,
                ),
                FarmField(label: copy('বিবরণ', 'Note'), controller: note),
                FarmButton(
                  label: copy('সংরক্ষণ', 'Save'),
                  onPressed: () async {
                    final value = _feedNumber(amount.text);
                    if (value == null || value <= 0) return;
                    try {
                      await scope.api.post(scope.farmId, 'ledger', {
                        'category': income ? 'OTHER_INCOME' : 'OTHER_EXPENSE',
                        'amountTk': value,
                        if (note.text.trim().isNotEmpty)
                          'note': note.text.trim(),
                        'date': _planToday(),
                      });
                      if (sheetContext.mounted)
                        Navigator.of(sheetContext).pop();
                      onSaved();
                    } catch (_) {
                      if (sheetContext.mounted) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              copy('সংরক্ষণ ব্যর্থ', 'Could not save'),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  // Not disposed: the sheet route is still animating out when this returns, so
  // disposing here makes the closing TextFields throw. Left to the GC.
}

// -------------------------------------------------------------------- feeding

class FarmFeedingPage extends StatefulWidget {
  const FarmFeedingPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmFeedingPage> createState() => _FarmFeedingPageState();
}

class _FarmFeedingPageState extends State<FarmFeedingPage> {
  int slot = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('আজকের ফিডিং', 'Today’s feeding'),
      subtitle: copy('সকাল · দুপুর · বিকাল', 'Morning · noon · afternoon'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final results = await Future.wait([
              scope.api.route('GET', '/feed/today?farmId=${scope.farmId}'),
              scope.api.route('GET', '/feed/store?horizon=7'),
            ]);
            return {'today': results[0], 'store': results[1]};
          },
          builder: (data, reload) {
            final today = FarmJson.map(data['today']);
            final groups = FarmJson.rows(today, 'groups')
                .where((g) => (FarmJson.integer(g['headCount']) ?? 0) > 0)
                .toList();
            final slots = FarmJson.rows(today, 'slots');
            final active = slots.isEmpty
                ? null
                : slots[slot.clamp(0, slots.length - 1)];
            final uncovered = groups
                .where((g) => FarmJson.rows(g, 'uncovered').isNotEmpty)
                .toList();
            final uncoveredCount = uncovered.fold<int>(
              0,
              (sum, g) => sum + FarmJson.rows(g, 'uncovered').length,
            );
            final uncoveredNote = uncovered.isEmpty
                ? null
                : FarmJson.optional(
                    FarmJson.rows(
                      uncovered.first,
                      'uncovered',
                    ).first['messageBn'],
                  );
            final inStore = FarmJson.rows(data['store'], 'items')
                .where(
                  (item) =>
                      FarmJson.flag(item['inStore']) ||
                      (FarmJson.number(item['onHandKg']) ?? 0) > 0,
                )
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmFilters(
                  values: slots.isEmpty
                      ? [
                          copy('সকাল', 'Morning'),
                          copy('দুপুর', 'Noon'),
                          copy('বিকাল', 'Afternoon'),
                        ]
                      : [
                          for (final s in slots)
                            FarmJson.text(s['name'], copy('বেলা', 'Slot')),
                        ],
                  index: active == null ? 0 : slot.clamp(0, slots.length - 1),
                  icons: const [
                    Icons.wb_twilight,
                    Icons.wb_sunny_outlined,
                    Icons.nights_stay_outlined,
                  ],
                  onChanged: (v) => setState(() => slot = v),
                ),
                const SizedBox(height: 12),
                if (active != null)
                  FarmNotice(
                    copy(
                      '${FarmJson.text(active['name'])} · ${copy.digits('${FarmJson.integer(active['percent']) ?? 0}')}% খাবার · ${FarmJson.text(active['time'])}',
                      '${FarmJson.text(active['name'])} · ${FarmJson.integer(active['percent']) ?? 0}% of the day · ${FarmJson.text(active['time'])}',
                    ),
                    tone: FarmJson.flag(active['fed'])
                        ? FarmTone.primary
                        : FarmTone.warn,
                    icon: FarmJson.flag(active['fed'])
                        ? Icons.check_circle_outline
                        : Icons.schedule,
                  ),
                if (groups.isEmpty)
                  FarmEmpty(
                    title: copy('আজকের রেশন নেই', 'No rations for today'),
                    body: copy(
                      'রেশন তৈরি করলে সকাল, দুপুর ও বিকালের তালিকা আসবে।',
                      'Build a ration to get the morning, noon and afternoon lists.',
                    ),
                    icon: Icons.grass_outlined,
                    action: copy('রেশন বানান', 'Build a ration'),
                    onAction: () =>
                        FarmNav.open(context, scope, FarmPage.rationCoverage),
                  )
                else
                  for (final raw in groups) ...[
                    _FarmFeedGroupCard(scope: scope, raw: raw),
                    const SizedBox(height: 8),
                  ],
                if (uncovered.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  FarmSectionHead(
                    title: copy(
                      'দলের মিশ্রণে নেই (${copy.digits('$uncoveredCount')})',
                      'No ration ($uncoveredCount)',
                    ),
                  ),
                  FarmCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final g in uncovered)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              copy(
                                '${FarmJson.text(g['labelBn'])} · ${copy.digits('${FarmJson.rows(g, 'uncovered').length}')} প্রাণী',
                                '${FarmJson.text(g['labelBn'])} · ${FarmJson.rows(g, 'uncovered').length} animals',
                              ),
                              style: const TextStyle(
                                fontSize: 14,
                                color: FarmPalette.ink,
                              ),
                            ),
                          ),
                        if (uncoveredNote != null)
                          Text(
                            uncoveredNote,
                            style: const TextStyle(
                              fontSize: 12,
                              color: FarmPalette.muted,
                            ),
                          ),
                        const SizedBox(height: 8),
                        FarmButton(
                          label: copy('রেশন বানান', 'Build a ration'),
                          kind: FarmButtonKind.outline,
                          onPressed: () => FarmNav.open(
                            context,
                            scope,
                            FarmPage.rationCoverage,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FarmSectionHead(
                  title: copy('খাদ্য মজুদ', 'Feed stock'),
                  action: copy('ভাণ্ডার', 'Store'),
                  onAction: () =>
                      FarmNav.open(context, scope, FarmPage.feedStock),
                ),
                if (inStore.isEmpty)
                  FarmEmpty(
                    title: copy('মজুদের তথ্য নেই', 'No stock data'),
                    icon: Icons.inventory_2_outlined,
                  )
                else
                  for (final raw in inStore.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _FarmFeedStockRow(copy: copy, raw: raw),
                    ),
                const SizedBox(height: 8),
                FarmButton(
                  label: active == null
                      ? copy('এই বেলার নাম নেই', 'No slot for this time')
                      : FarmJson.flag(active['fed'])
                      ? copy(
                          '${FarmJson.text(active['name'])} দেওয়া হয়েছে',
                          '${FarmJson.text(active['name'])} done',
                        )
                      : copy(
                          '${FarmJson.text(active['name'])}ের খাবার নিশ্চিত করুন',
                          'Confirm ${FarmJson.text(active['name'])} feeding',
                        ),
                  icon: Icons.check_circle_outline,
                  onPressed: active == null || FarmJson.flag(active['fed'])
                      ? null
                      : () async {
                          try {
                            await scope.api.route('POST', '/feed/today', {
                              'farmId': scope.farmId,
                              'slot': FarmJson.integer(active['index']) ?? 0,
                              'fed': true,
                            });
                            reload();
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.statusCode == 409
                                        ? e.message
                                        : copy(
                                            'নিশ্চিত করা যায়নি',
                                            'Could not confirm',
                                          ),
                                  ),
                                ),
                              );
                            }
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    copy(
                                      'নিশ্চিত করা যায়নি',
                                      'Could not confirm',
                                    ),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmFeedGroupCard extends StatelessWidget {
  const _FarmFeedGroupCard({required this.scope, required this.raw});
  final FarmScope scope;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final headCount = FarmJson.integer(raw['headCount']) ?? 0;
    final leftOut = FarmJson.integer(raw['leftOut']) ?? 0;
    final saved = FarmJson.flag(raw['saved']);
    final mix = FarmJson.rows(raw, 'mix');
    final animals = FarmJson.rows(raw, 'animals');
    final uncovered = FarmJson.rows(raw, 'uncovered');
    return FarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  FarmJson.text(raw['labelBn'], copy('দল', 'Group')),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
              ),
              FarmChip(
                icon: saved ? Icons.check_circle_outline : Icons.schedule,
                label: saved
                    ? copy('রেশন তৈরি', 'Ration ready')
                    : copy('রেশন হয়নি', 'No ration'),
                tone: saved ? FarmTone.primary : FarmTone.warn,
              ),
            ],
          ),
          Text(
            copy(
              '${copy.digits('$headCount')} প্রাণী · ${copy.digits('${FarmJson.number(raw['mixKgPerDay']) ?? 0}')} কেজি/দিন',
              '$headCount animals · ${_farmFigure(FarmJson.number(raw['mixKgPerDay']) ?? 0)} kg/day',
            ),
            style: const TextStyle(fontSize: 13, color: FarmPalette.muted),
          ),
          const SizedBox(height: 8),
          if (mix.isEmpty)
            Text(
              copy(
                'এই দলের মিশ্রণ এখনো তৈরি হয়নি',
                'No mix for this group yet',
              ),
              style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
            )
          else
            for (final item in mix)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        FarmJson.text(item['nameBn'], copy('খাদ্য', 'Feed')),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.ink,
                        ),
                      ),
                    ),
                    Text(
                      '${copy.digits(_farmFigure(FarmJson.number(item['kgPerDay']) ?? 0))} ${copy('কেজি', 'kg')} · ${copy.digits('${FarmJson.integer(item['sharePercent']) ?? 0}')}%',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: FarmPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
          if (animals.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              copy(
                'হিসাব হয়েছে (${copy.digits('${animals.length}')})',
                'With a ration (${animals.length})',
              ),
              style: const TextStyle(fontSize: 13, color: FarmPalette.muted),
            ),
            for (final animal in animals.take(6))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  [
                    FarmJson.text(animal['label'], '—'),
                    if (FarmJson.number(animal['mixKgPerDay']) != null)
                      '${copy.digits(_farmFigure(FarmJson.number(animal['mixKgPerDay'])!))} ${copy('কেজি', 'kg')}',
                    FarmJson.text(animal['infoBn']),
                  ].where((v) => v.isNotEmpty).join(' · '),
                  style: const TextStyle(fontSize: 13, color: FarmPalette.ink),
                ),
              ),
            if (animals.length > 6)
              Text(
                copy(
                  'আরও ${copy.digits('${animals.length - 6}')} প্রাণী',
                  '${animals.length - 6} more',
                ),
                style: const TextStyle(fontSize: 12, color: FarmPalette.muted),
              ),
          ],
          if (leftOut > 0) ...[
            const SizedBox(height: 8),
            Text(
              copy(
                'হিসাব হয়নি (${copy.digits('$leftOut')})',
                'Without a ration ($leftOut)',
              ),
              style: const TextStyle(fontSize: 13, color: FarmPalette.errorInk),
            ),
            if (uncovered.isNotEmpty)
              Text(
                [
                  for (final animal in uncovered.take(6))
                    FarmJson.text(animal['label'], '—'),
                ].join(', '),
                style: const TextStyle(fontSize: 13, color: FarmPalette.ink),
              ),
            if (FarmJson.optional(
                  uncovered.isEmpty ? null : uncovered.first['messageBn'],
                ) !=
                null)
              Text(
                FarmJson.text(uncovered.first['messageBn']),
                style: const TextStyle(fontSize: 12, color: FarmPalette.muted),
              ),
          ],
        ],
      ),
    );
  }
}

class _FarmFeedStockRow extends StatelessWidget {
  const _FarmFeedStockRow({required this.copy, required this.raw});
  final FarmCopy copy;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final status = FarmJson.text(raw['status']).toUpperCase();
    final (label, tone, icon) = switch (status) {
      'OK' => (copy('ঠিক', 'OK'), FarmTone.primary, Icons.check_circle_outline),
      'SOON' => (
        copy('শীঘ্রই কমবে', 'Low soon'),
        FarmTone.warn,
        Icons.schedule,
      ),
      'LOW' => (copy('কম', 'Low'), FarmTone.warn, Icons.warning_amber_rounded),
      'OUT' => (copy('শেষ', 'Out'), FarmTone.error, Icons.error_outline),
      _ => (
        copy('ব্যবহার হয়নি', 'Not used'),
        FarmTone.neutral,
        Icons.help_outline,
      ),
    };
    return FarmRow(
      leading: FarmIconTile(icon: Icons.grass_outlined, tone: tone),
      title: FarmJson.text(raw['nameBn'], copy('খাদ্য', 'Feed')),
      subtitle: _farmKgText(copy, raw['onHandKg']),
      trailing: FarmChip(icon: icon, label: label, tone: tone),
    );
  }
}

// --------------------------------------------------------------------- health

class FarmHealthPage extends StatefulWidget {
  const FarmHealthPage({required this.scope, this.only = 0, super.key});
  final FarmScope scope;

  /// 0 = vaccines and deworming together, 1 = vaccines only, 2 = deworming only.
  final int only;

  @override
  State<FarmHealthPage> createState() => _FarmHealthPageState();
}

class _FarmHealthPageState extends State<FarmHealthPage> {
  late int kind = widget.only;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: switch (widget.only) {
        1 => copy('টিকা', 'Vaccines'),
        2 => copy('কৃমিনাশক', 'Deworming'),
        _ => copy('টিকা ও কৃমিনাশক', 'Vaccines & deworming'),
      },
      subtitle: scope.section == null
          ? copy('সব বিভাগ', 'All sections')
          : scope.section!.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        if (widget.only == 0) ...[
          FarmFilters(
            values: [
              copy('সব', 'All'),
              copy('টিকা', 'Vaccines'),
              copy('কৃমিনাশক', 'Deworming'),
            ],
            index: kind,
            icons: const [
              Icons.list_alt,
              Icons.vaccines_outlined,
              Icons.medication_outlined,
            ],
            onChanged: (v) => setState(() => kind = v),
          ),
          const SizedBox(height: 12),
        ],
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final rows = <Map<String, dynamic>>[];
            var cursor = '';
            var inspected = 0;
            var unavailable = 0;
            // The route pages 20 animals per call; a herd needs every page.
            for (var page = 0; page < 20; page++) {
              final data = await scope.api.farm(
                scope.farmId,
                'care-schedule${cursor.isEmpty ? '' : '?cursor=$cursor'}',
              );
              rows.addAll(FarmJson.rows(data, 'tasks'));
              inspected += FarmJson.integer(data['inspected']) ?? 0;
              unavailable += FarmJson.integer(data['unavailable']) ?? 0;
              cursor = FarmJson.text(data['nextCursor']);
              if (cursor.isEmpty) break;
            }
            return {
              'tasks': rows,
              'inspected': inspected,
              'unavailable': unavailable,
            };
          },
          builder: (data, reload) {
            final late = <Map<String, dynamic>>[];
            final next = <Map<String, dynamic>>[];
            final ok = <Map<String, dynamic>>[];
            for (final task in FarmJson.rows(data, 'tasks')) {
              switch (FarmJson.text(task['state']).toUpperCase()) {
                case 'LATE' || 'OVERDUE' || 'MISSED':
                  late.add(task);
                case 'DUE' || 'TODAY':
                  next.add(task);
                default:
                  ok.add(task);
              }
            }
            List<Map<String, dynamic>> pick(
              List<Map<String, dynamic>> rows,
            ) => switch (kind) {
              1 =>
                rows
                    .where(
                      (r) =>
                          FarmJson.text(r['kind']).toUpperCase() == 'VACCINE',
                    )
                    .toList(),
              2 =>
                rows
                    .where(
                      (r) => FarmJson.text(r['kind']).toUpperCase() == 'DEWORM',
                    )
                    .toList(),
              _ => rows,
            };
            final shownLate = pick(late);
            final shownNext = pick(next);
            final shownOk = pick(ok);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmStatGrid(
                  children: [
                    FarmStat(
                      label: copy('দেরি', 'Late'),
                      value: copy.text('${shownLate.length}'),
                      icon: Icons.error_outline,
                      tone: FarmTone.error,
                    ),
                    FarmStat(
                      label: copy('এখন করণীয়', 'Due now'),
                      value: copy.text('${shownNext.length}'),
                      icon: Icons.schedule,
                      tone: FarmTone.warn,
                    ),
                    FarmStat(
                      label: copy('আসছে', 'Upcoming'),
                      value: copy.text('${shownOk.length}'),
                      icon: Icons.check_circle_outline,
                      tone: FarmTone.primary,
                    ),
                    FarmStat(
                      label: copy('দলকে ডোজ', 'Dose a group'),
                      value: copy('খুলুন', 'Open'),
                      icon: Icons.groups_outlined,
                      tone: FarmTone.info,
                      onTap: () =>
                          FarmNav.open(context, scope, FarmPage.groupDose),
                    ),
                  ],
                ),
                if (late.isEmpty && next.isEmpty && ok.isEmpty)
                  FarmEmpty(
                    title: copy('সূচি এখনো তৈরি হয়নি', 'No schedule yet'),
                    body: copy(
                      'প্রাণীর জন্ম তারিখ ও ওজন দিলে সূচি তৈরি হবে।',
                      'Add birth dates and weights to build the schedule.',
                    ),
                    icon: Icons.vaccines_outlined,
                  ),
                for (final block in [
                  (copy('দেরি', 'Late'), shownLate, FarmTone.error),
                  (copy('এখন করণীয়', 'Due now'), shownNext, FarmTone.warn),
                  (copy('আসছে', 'Upcoming'), shownOk, FarmTone.primary),
                ])
                  if (block.$2.isNotEmpty) ...[
                    FarmSectionHead(title: block.$1),
                    for (final raw in block.$2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _FarmCareRowCard(
                          scope: scope,
                          raw: raw,
                          tone: block.$3,
                          onChanged: reload,
                        ),
                      ),
                  ],
                FarmNotice(
                  copy(
                    '${copy.digits('${FarmJson.integer(data['inspected']) ?? 0}')} প্রাণী দেখা হয়েছে · ${copy.digits('${FarmJson.integer(data['unavailable']) ?? 0}')} এর তথ্য নেই',
                    '${FarmJson.integer(data['inspected']) ?? 0} animals inspected · ${FarmJson.integer(data['unavailable']) ?? 0} unavailable',
                  ),
                  icon: Icons.fact_check_outlined,
                  tone: FarmTone.neutral,
                ),
                FarmNotice(
                  copy(
                    'সূচি ডাক্তারের অনুমোদিত নিয়ম অনুযায়ী। নিজে তারিখ বদলাবেন না, দরকারে ডাক্তারকে জিজ্ঞাসা করুন।',
                    'The schedule follows vet-approved rules. Do not change dates yourself; ask a vet if unsure.',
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

class _FarmCareRowCard extends StatelessWidget {
  const _FarmCareRowCard({
    required this.scope,
    required this.raw,
    required this.tone,
    required this.onChanged,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final FarmTone tone;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final animalId = FarmJson.text(raw['animalId']);
    final isVaccine = FarmJson.text(raw['kind']).toUpperCase() == 'VACCINE';
    final name = FarmJson.text(raw['name'], copy('প্রাণী', 'Animal'));
    final tag = FarmJson.optional(raw['tagNumber']);
    final dueKey = FarmJson.optional(raw['dueKey']);
    return FarmCard(
      onTap: animalId.isEmpty
          ? null
          : () => FarmNav.open(
              context,
              scope,
              isVaccine ? FarmPage.vaccinePlan : FarmPage.dewormPlan,
              animalId: animalId,
            ),
      child: Row(
        children: [
          FarmIconTile(
            icon: isVaccine
                ? Icons.vaccines_outlined
                : Icons.medication_outlined,
            tone: tone,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tag == null
                      ? name
                      : copy(
                          '$name · ট্যাগ ${copy.digits(tag)}',
                          '$name · tag $tag',
                        ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
                Text(
                  FarmJson.text(
                    raw['titleBn'],
                    copy('সূচির কাজ', 'Scheduled care'),
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    color: FarmPalette.muted,
                  ),
                ),
                Text(
                  _farmCareState(FarmJson.text(raw['state']), copy),
                  style: const TextStyle(
                    fontSize: 12,
                    color: FarmPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (dueKey != null)
                Text(
                  copy.date(dueKey),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: FarmChip.colors(tone).$1,
                  ),
                ),
              if (animalId.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    await FarmNav.open(
                      context,
                      scope,
                      isVaccine
                          ? FarmPage.recordVaccine
                          : FarmPage.recordDeworm,
                      animalId: animalId,
                    );
                    onChanged();
                  },
                  child: Text(copy('দিয়েছি', 'Given')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- members

class FarmMembersPage extends StatelessWidget {
  const FarmMembersPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('সদস্য ও ভূমিকা', 'Members & roles'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'members'),
          isEmpty: (d) => FarmJson.rows(d, 'members').isEmpty,
          empty: FarmEmpty(
            title: copy('কোনো সদস্য নেই', 'No members'),
            body: copy(
              'ফোন নম্বর দিয়ে কর্মী যোগ করুন।',
              'Add a worker with their phone number.',
            ),
            icon: Icons.groups_outlined,
            action: copy('সদস্য যোগ', 'Add member'),
            onAction: () => _farmAddMember(context, scope),
          ),
          builder: (data, reload) {
            final rows = FarmJson.rows(data, 'members');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmSectionHead(
                  title: copy(
                    '${copy.digits('${rows.length}')} জন',
                    '${rows.length} people',
                  ),
                  action: copy('সদস্য যোগ', 'Add'),
                  onAction: () => _farmAddMember(context, scope),
                ),
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmRow(
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: FarmPalette.light,
                        child: Text(
                          _farmInitial(
                            FarmJson.text(raw['displayName'] ?? raw['phone']),
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: FarmPalette.primary,
                          ),
                        ),
                      ),
                      title: FarmJson.text(
                        raw['displayName'] ?? raw['phone'],
                        copy('নাম নেই', 'No name'),
                      ),
                      subtitle: [
                        FarmJson.text(raw['phone']),
                        _farmMemberStatus(
                          FarmJson.text(raw['status'], 'INVITED'),
                          copy,
                        ),
                      ].where((v) => v.isNotEmpty).join(' · '),
                      trailing: FarmChip(
                        label: _farmRoleLabel(
                          FarmJson.text(raw['role'], 'WORKER'),
                          copy,
                        ),
                        tone: FarmJson.text(raw['role']) == 'OWNER'
                            ? FarmTone.primary
                            : FarmTone.neutral,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                FarmSectionHead(
                  title: copy(
                    'ভূমিকা কী কী করতে পারে',
                    'What each role can do',
                  ),
                ),
                FarmCard(
                  child: Column(
                    children: [
                      for (final row in [
                        (
                          copy('রেশন বানানো/বদলানো', 'Build/change rations'),
                          copy('মালিক', 'Owner'),
                        ),
                        (
                          copy('নতুন প্রাণী যোগ', 'Add an animal'),
                          copy('অনুমোদনসাপেক্ষ', 'Needs approval'),
                        ),
                        (
                          copy('দৈনিক আপডেট', 'Daily update'),
                          copy('সবাই', 'All'),
                        ),
                        (
                          copy('আয়-ব্যয়', 'Finance'),
                          copy('মালিক / অনুমোদিত', 'Owner / approved'),
                        ),
                      ])
                        FarmKeyValue(label: row.$1, value: row.$2),
                    ],
                  ),
                ),
                FarmNotice(
                  copy(
                    'সদস্য সরালে তার আগের আপডেট ও তথ্য থেকে যাবে।',
                    'Removing a member keeps the updates and records they already made.',
                  ),
                  icon: Icons.info_outline,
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

Future<void> _farmAddMember(BuildContext context, FarmScope scope) async {
  final copy = scope.copy;
  final phone = TextEditingController();
  final name = TextEditingController();
  var role = 'WORKER';
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (builderContext, setSheet) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy('সদস্য যোগ করুন', 'Add a member'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FarmField(
                  label: copy('ফোন নম্বর', 'Phone number'),
                  controller: phone,
                  keyboard: TextInputType.phone,
                ),
                FarmField(label: copy('নাম', 'Name'), controller: name),
                FarmFilters(
                  values: [
                    copy('কর্মী', 'Worker'),
                    copy('ম্যানেজার', 'Manager'),
                  ],
                  index: role == 'WORKER' ? 0 : 1,
                  icons: const [Icons.person_outline, Icons.badge_outlined],
                  onChanged: (v) =>
                      setSheet(() => role = v == 0 ? 'WORKER' : 'MANAGER'),
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('ডাকুন', 'Invite'),
                  icon: Icons.person_add_alt,
                  onPressed: () async {
                    if (phone.text.trim().isEmpty) return;
                    try {
                      await scope.api.post(scope.farmId, 'members', {
                        'phone': phone.text.trim(),
                        'displayName': name.text.trim().isEmpty
                            ? phone.text.trim()
                            : name.text.trim(),
                        'role': role,
                      });
                      if (sheetContext.mounted)
                        Navigator.of(sheetContext).pop();
                    } catch (_) {
                      if (sheetContext.mounted) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              copy('যোগ করা যায়নি', 'Could not add'),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  // Not disposed: see _farmLedgerSheet. The closing sheet still rebuilds.
}

// ------------------------------------------------------------------ approvals

class FarmApprovalsPage extends StatefulWidget {
  const FarmApprovalsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmApprovalsPage> createState() => _FarmApprovalsPageState();
}

class _FarmApprovalsPageState extends State<FarmApprovalsPage> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('অনুরোধ ও অনুমোদন', 'Requests & approvals'),
      subtitle: copy('শুধু মালিক অনুমোদন দেন', 'Only the owner approves'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmFilters(
          values: [
            copy('অপেক্ষায়', 'Pending'),
            copy('অনুমোদিত', 'Approved'),
            copy('বাতিল', 'Cancelled'),
          ],
          index: tab,
          icons: const [
            Icons.hourglass_empty,
            Icons.check_circle_outline,
            Icons.cancel_outlined,
          ],
          onChanged: (v) => setState(() => tab = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'requests'),
          builder: (data, reload) {
            final rows = FarmJson.rows(data, 'requests').where((r) {
              final status = FarmJson.text(
                r['status'],
                'PENDING',
              ).toUpperCase();
              return switch (tab) {
                0 => status == 'PENDING',
                1 => status == 'APPROVED',
                _ => status == 'REJECTED' || status == 'CANCELLED',
              };
            }).toList();
            if (rows.isEmpty) {
              return FarmEmpty(
                title: copy('এখানে কিছু নেই', 'Nothing here'),
                body: copy(
                  'কর্মী কিছু পাঠালে এখানে দেখা যাবে।',
                  'Requests from workers appear here.',
                ),
                icon: Icons.fact_check_outlined,
              );
            }
            return Column(
              children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmApprovalCard(
                      scope: scope,
                      item: FarmItem(raw),
                      onDecided: reload,
                    ),
                  ),
                FarmNotice(
                  copy(
                    'অনুমোদিত হলে প্রাণী তালিকায় ঢুকবে। বাতিল করলে কারণ কর্মী দেখবে।',
                    'Approving adds it to the animal list. Workers see the reason when you cancel.',
                  ),
                  icon: Icons.info_outline,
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

class FarmApprovalCard extends StatelessWidget {
  const FarmApprovalCard({
    required this.scope,
    required this.item,
    this.compact = false,
    this.onDecided,
    super.key,
  });
  final FarmScope scope;
  final FarmItem item;
  final bool compact;
  final VoidCallback? onDecided;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final status = FarmJson.text(item.raw['status'], 'PENDING').toUpperCase();
    final pending = status == 'PENDING';
    final approved = status == 'APPROVED';
    return FarmCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  FarmJson.text(
                    item.raw['summary'],
                    item.title.isEmpty ? copy('অনুরোধ', 'Request') : item.title,
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
              ),
              FarmChip(
                icon: pending
                    ? Icons.hourglass_empty
                    : approved
                    ? Icons.check_circle_outline
                    : Icons.cancel_outlined,
                label: pending
                    ? copy('অপেক্ষায়', 'Pending')
                    : approved
                    ? copy('অনুমোদিত', 'Approved')
                    : copy('বাতিল', 'Cancelled'),
                tone: pending
                    ? FarmTone.warn
                    : approved
                    ? FarmTone.primary
                    : FarmTone.error,
              ),
            ],
          ),
          if (FarmJson.optional(item.raw['decisionNote'] ?? item.subtitle) !=
              null)
            Text(
              FarmJson.text(item.raw['decisionNote'] ?? item.subtitle),
              style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
            ),
          if (FarmJson.optional(item.raw['createdOn']) != null ||
              FarmJson.flag(item.raw['mine']))
            Text(
              [
                FarmJson.text(item.raw['createdOn']),
                if (FarmJson.flag(item.raw['mine']))
                  copy('আমার পাঠানো', 'Sent by me'),
              ].where((v) => v.isNotEmpty).join(' · '),
              style: const TextStyle(fontSize: 12, color: FarmPalette.muted),
            ),
          if (pending && scope.site.canApprove) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FarmButton(
                    label: copy('বাতিল', 'Cancel'),
                    kind: FarmButtonKind.outline,
                    onPressed: () => _decide(context, 'REJECT'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FarmButton(
                    label: copy('অনুমোদন', 'Approve'),
                    onPressed: () => _decide(context, 'APPROVE'),
                  ),
                ),
              ],
            ),
          ] else if (pending)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                copy(
                  'মালিক অনুমোদন দিলে কার্যকর হবে।',
                  'Takes effect once the owner approves.',
                ),
                style: const TextStyle(fontSize: 12, color: FarmPalette.muted),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _decide(BuildContext context, String decision) async {
    final copy = scope.copy;
    final reason = TextEditingController();
    if (decision == 'REJECT') {
      final reasonText = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(copy('বাতিলের কারণ', 'Reason for cancelling')),
          content: TextField(
            controller: reason,
            autofocus: true,
            decoration: InputDecoration(
              hintText: copy('কর্মী এই কারণ দেখবে', 'The worker sees this'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(copy('ফিরুন', 'Back')),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(reason.text.trim()),
              child: Text(copy('বাতিল করুন', 'Cancel request')),
            ),
          ],
        ),
      );
      reason.dispose();
      if (reasonText == null || reasonText.isEmpty) return;
      if (!context.mounted) return;
      await _send(context, decision, reasonText, copy);
      return;
    }
    reason.dispose();
    await _send(context, decision, null, copy);
  }

  Future<void> _send(
    BuildContext context,
    String decision,
    String? reason,
    FarmCopy copy,
  ) async {
    try {
      await scope.api.post(scope.farmId, 'requests/${item.id}/decide', {
        'approve': decision == 'APPROVE',
        'note': ?reason,
      });
      onDecided?.call();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(copy('সিদ্ধান্ত সংরক্ষণ ব্যর্থ', 'Could not save')),
          ),
        );
      }
    }
  }
}
