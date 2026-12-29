part of '../../main.dart';

/// One load of `/farm-ops/farms/:farmId/animals/:animalId/profile` feeds every
/// profile tab, so switching tabs never refetches.
class FarmAnimalProfilePage extends StatefulWidget {
  const FarmAnimalProfilePage({
    required this.scope,
    required this.animalId,
    this.initialTab = 'summary',
    super.key,
  });
  final FarmScope scope;
  final String animalId;
  final String initialTab;

  @override
  State<FarmAnimalProfilePage> createState() => _FarmAnimalProfilePageState();
}

class _FarmAnimalProfilePageState extends State<FarmAnimalProfilePage> {
  late String tab = widget.initialTab;

  static const _tabs = <(String, String, String, IconData)>[
    ('summary', 'সারাংশ', 'Summary', Icons.article_outlined),
    ('ration', 'রেশন', 'Ration', Icons.grass_outlined),
    ('health', 'স্বাস্থ্য', 'Health', Icons.vaccines_outlined),
    ('weight', 'ওজন', 'Weight', Icons.scale_outlined),
    ('breeding', 'প্রজনন', 'Breeding', Icons.favorite_border),
    ('milk', 'দুধ', 'Milk', Icons.water_drop_outlined),
    ('money', 'আর্থিক', 'Money', Icons.payments_outlined),
    ('records', 'নথি', 'Records', Icons.folder_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return PdPage(
      title: copy('প্রাণীর প্রোফাইল', 'Animal profile'),
      onBack: () => Navigator.of(context).pop(),
      footer: PdStickyFooter(
        child: Row(
          children: [
            Expanded(
              child: PdButton(
                label: copy('ওজন লিখুন', 'Write the weight'),
                icon: Icons.scale_rounded,
                kind: PdButtonKind.outline,
                onPressed: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.weightEntry,
                  animalId: widget.animalId,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PdButton(
                label: copy('রেশন দেখুন', 'See the ration'),
                icon: Icons.grass_rounded,
                onPressed: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.animalRation,
                  animalId: widget.animalId,
                ),
              ),
            ),
          ],
        ),
      ),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(
            scope.farmId,
            'animals/${widget.animalId}/profile',
          ),
          builder: (data, reload) {
            final animal = FarmJson.map(data['animal']);
            final tabs = [
              for (final t in _tabs)
                if (!_farmIsMale(animal) ||
                    (t.$1 != 'breeding' && t.$1 != 'milk'))
                  t,
            ];
            final index = tabs.indexWhere((t) => t.$1 == tab);
            final current = index < 0 ? 0 : index;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FarmAnimalHeader(
                  scope: scope,
                  animal: animal,
                  data: data,
                  ageMonths: FarmJson.integer(data['ageMonths']),
                ),
                // Only the owner may move an animal; the server enforces it.
                if (scope.isOwner) ...[
                  const SizedBox(height: 10),
                  PdButton(
                    label: FarmJson.text(animal['stage']).isEmpty
                        ? copy('দল ঠিক করুন', 'Set the group')
                        : copy('দল বদলান', 'Change the group'),
                    icon: Icons.swap_horiz_rounded,
                    kind: FarmJson.text(animal['stage']).isEmpty
                        ? PdButtonKind.filled
                        : PdButtonKind.outline,
                    small: true,
                    onPressed: () async {
                      final saved = await _farmEditStage(
                        context,
                        scope,
                        widget.animalId,
                      );
                      if (saved && mounted) reload();
                    },
                  ),
                ],
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < tabs.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        PdChoiceChip(
                          label: copy(tabs[i].$2, tabs[i].$3),
                          selected: current == i,
                          onTap: () => setState(() => tab = tabs[i].$1),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                switch (tabs[current].$1) {
                  'summary' => _FarmProfileSummary(
                    scope: scope,
                    data: data,
                    animal: animal,
                    reload: reload,
                    onTab: (value) => setState(() => tab = value),
                  ),
                  'ration' => _FarmProfileRation(
                    scope: scope,
                    data: data,
                    reload: reload,
                  ),
                  'health' => _FarmProfileHealth(scope: scope, data: data),
                  'weight' => _FarmProfileWeight(
                    scope: scope,
                    data: data,
                    reload: reload,
                  ),
                  'breeding' => _FarmProfileRepro(
                    scope: scope,
                    data: data,
                    reload: reload,
                  ),
                  'milk' => _FarmProfileMilk(
                    scope: scope,
                    data: data,
                    reload: reload,
                  ),
                  'money' => _FarmProfileMoney(scope: scope, data: data),
                  _ => _FarmProfileDocs(
                    scope: scope,
                    data: data,
                    animal: animal,
                    reload: reload,
                    onTab: (value) => setState(() => tab = value),
                  ),
                },
              ],
            );
          },
        ),
      ],
    );
  }
}

bool _farmIsMale(Map<String, dynamic> animal) =>
    FarmJson.text(animal['sex']).toUpperCase() == 'MALE';

class _FarmAnimalHeader extends StatelessWidget {
  const _FarmAnimalHeader({
    required this.scope,
    required this.animal,
    required this.data,
    this.ageMonths,
  });
  final FarmScope scope;
  final Map<String, dynamic> animal;
  final Map<String, dynamic> data;
  final int? ageMonths;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final tag = FarmJson.optional(animal['tagNumber']);
    final weight = FarmJson.number(FarmJson.map(data['weight'])['current']);
    final cost = FarmJson.number(FarmJson.map(data['ration'])['costPerDayTk']);
    final group = _farmAnimalGroup(FarmJson.text(animal['stage']));
    final stats = <(String, String)>[
      if (ageMonths != null)
        (
          copy('বয়স', 'Age'),
          copy('${copy.digits('$ageMonths')} মাস', '$ageMonths months'),
        ),
      (copy('ওজন', 'Weight'), pdAmount(weight, bengali: copy.bengali)),
      if (cost != null)
        (
          copy('দিনের খাবার', 'Feed a day'),
          copy.digits('৳ ${_farmFigure(cost)}'),
        ),
    ];
    return PdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PdAvatar(
                photoUrl: FarmJson.optional(animal['photoUrl']),
                loader: scope.controller.authApi.animalPhoto,
                size: 96,
                radius: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      FarmJson.text(animal['name'], copy('প্রাণী', 'Animal')),
                      style: const TextStyle(
                        fontSize: 22,
                        height: 30 / 22,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (tag != null) PdTagChip(copy.digits(tag)),
                        PdStatusChip(
                          _farmStageName(
                                FarmJson.text(animal['stage']),
                                copy,
                              ) ??
                              _farmAnimalGroupLabel(group ?? '', copy),
                          tone: group == null ? PdTone.warn : PdTone.ok,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: PdColors.line),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0)
                    Container(width: 1, height: 34, color: PdColors.line),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          stats[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            height: 25 / 18,
                            fontWeight: FontWeight.w700,
                            color: PdColors.ink,
                          ),
                        ),
                        Text(
                          stats[i].$1,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 18 / 12.5,
                            color: PdColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FarmProfileSummary extends StatelessWidget {
  const _FarmProfileSummary({
    required this.scope,
    required this.data,
    required this.animal,
    required this.reload,
    required this.onTab,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final Map<String, dynamic> animal;
  final VoidCallback reload;
  final ValueChanged<String> onTab;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final care = FarmJson.map(data['care']);
    final todayKey = FarmJson.text(care['todayKey']);
    final tasks =
        [
          for (final bucket in FarmJson.rows(care, 'buckets'))
            for (final task in FarmJson.rows(bucket, 'tasks'))
              if (_farmDueNow(task, todayKey) ||
                  (FarmJson.text(task['kind']).toUpperCase() == 'FEED' &&
                      FarmJson.text(task['dueKey']) == todayKey))
                task,
        ]..sort(
          (a, b) =>
              FarmJson.text(a['dueKey']).compareTo(FarmJson.text(b['dueKey'])),
        );
    final heldUnwell = FarmJson.integer(care['heldForUnwell']) ?? 0;
    final heldNoReport = FarmJson.integer(care['heldForNoReport']) ?? 0;
    final tag = FarmJson.optional(animal['tagNumber']);
    final breed =
        _farmNamed(animal['breed'], copy) ??
        FarmJson.optional(animal['breedNote']) ??
        _farmNamed(animal['species'], copy);
    final dob = FarmJson.text(animal['dateOfBirth']);
    final born = dob.isEmpty ? null : _farmMonthYear(dob, copy);
    final shed =
        _farmNamed(animal['shed'], copy) ?? FarmJson.optional(animal['shedId']);
    final identity = <(String, String?)>[
      (copy('কানের ট্যাগ', 'Ear tag'), tag == null ? null : copy.digits(tag)),
      (copy('জাত', 'Breed'), breed),
      (
        copy('জন্ম', 'Born'),
        born == null
            ? null
            : FarmJson.flag(animal['dobIsApproximate'])
            ? copy('প্রায় $born', 'about $born')
            : born,
      ),
      (copy('কোথায় থাকে', 'Stays in'), shed),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdSectionTitle(copy('আজ যা করবেন', 'What to do today')),
        if (tasks.isEmpty)
          PdCard(
            child: Text(
              copy(
                'আজ এই প্রাণীর কোনো কাজ বাকি নেই।',
                'No task is due for this animal today.',
              ),
              style: const TextStyle(
                fontSize: 14.5,
                height: 21 / 14.5,
                color: PdColors.muted,
              ),
            ),
          )
        else
          PdCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
            child: Column(
              children: [
                for (var i = 0; i < tasks.length; i++)
                  _FarmCareTimelineRow(
                    scope: scope,
                    task: tasks[i],
                    todayKey: todayKey,
                    last: i == tasks.length - 1,
                    onTap: () {
                      final kind = FarmJson.text(tasks[i]['kind'])
                          .toUpperCase();
                      if (kind == 'FEED') {
                        FarmNav.open(
                          context,
                          scope,
                          FarmPage.animalRation,
                          animalId: FarmJson.text(animal['id']),
                        );
                      } else {
                        onTab('health');
                      }
                    },
                  ),
              ],
            ),
          ),
        if (heldUnwell > 0 || heldNoReport > 0) ...[
          const SizedBox(height: 10),
          PdNotice(
            title: copy('কিছু কাজ থামানো', 'Some tasks are held'),
            body: [
              if (heldUnwell > 0)
                copy(
                  '${copy.digits('$heldUnwell')}টি কাজ প্রাণী অসুস্থ বলে থামানো হয়েছে।',
                  '$heldUnwell tasks are held while the animal is unwell.',
                ),
              if (heldNoReport > 0)
                copy(
                  'আজকের অবস্থা লেখা হয়নি, তাই ${copy.digits('$heldNoReport')}টি কাজ দেখানো হচ্ছে না।',
                  'No check-in today, so $heldNoReport tasks are held back.',
                ),
            ].join(' '),
            tone: PdTone.warn,
            icon: Icons.pause_circle_outline_rounded,
          ),
        ],
        const SizedBox(height: 16),
        PdSectionTitle(
          copy('পরিচয়', 'Identity'),
          action: copy('বদলান', 'Change'),
          onAction: () => onTab('records'),
        ),
        PdCard(
          flush: true,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < identity.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: PdColors.rowLine),
                PdLineRow(
                  label: identity[i].$1,
                  value: identity[i].$2 ?? copy('তথ্য নেই', 'Not recorded'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PdButton(
              label: copy('সব ইতিহাস', 'Full history'),
              icon: Icons.history_rounded,
              kind: PdButtonKind.outline,
              small: true,
              onPressed: () => FarmNav.open(
                context,
                scope,
                FarmPage.animalTimeline,
                animalId: FarmJson.text(animal['id']),
              ),
            ),
            PdButton(
              label: copy('অবস্থা শেষ', 'End status'),
              icon: Icons.assignment_turned_in_outlined,
              kind: PdButtonKind.outline,
              small: true,
              onPressed: () async {
                await FarmNav.open(
                  context,
                  scope,
                  FarmPage.animalLifeEnd,
                  animalId: FarmJson.text(animal['id']),
                );
                reload();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// "এপ্রিল ২০২৪" from a `YYYY-MM-DD` birth date.
String _farmMonthYear(String key, FarmCopy copy) {
  final day = key.length >= 10 ? DateTime.tryParse(key.substring(0, 10)) : null;
  if (day == null) return key;
  const bn = [
    'জানুয়ারি',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর',
  ];
  const en = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${copy(bn[day.month - 1], en[day.month - 1])} '
      '${copy.digits('${day.year}')}';
}

/// One row on the "আজ যা করবেন" timeline (design page 4).
class _FarmCareTimelineRow extends StatelessWidget {
  const _FarmCareTimelineRow({
    required this.scope,
    required this.task,
    required this.todayKey,
    required this.last,
    required this.onTap,
  });
  final FarmScope scope;
  final Map<String, dynamic> task;
  final String todayKey;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final kind = FarmJson.text(task['kind']).toUpperCase();
    final state = FarmJson.text(task['state']).toUpperCase();
    final done = state == 'DONE';
    final due = FarmJson.text(task['dueKey']);
    final meals = FarmJson.rows(task, 'feedMeals');
    final one = meals.length == 1 ? meals.first : null;
    final totalKg = meals.isEmpty
        ? null
        : meals
              .expand((m) => FarmJson.rows(m, 'items'))
              .map((i) => FarmJson.number(i['kg']) ?? 0)
              .fold<double>(0, (a, b) => a + b);
    final when = one == null
        ? (due == todayKey || due.isEmpty
              ? copy('আজ', 'Today')
              : pdDate(due, bengali: copy.bengali))
        : '${copy.digits(FarmJson.text(one['fromBn']))}–'
              '${copy.digits(FarmJson.text(one['toBn']))}';
    final parts = <String>[
      if (totalKg != null && totalKg > 0)
        pdAmount(totalKg, bengali: copy.bengali),
      if (kind == 'FEED')
        done ? copy('খাওয়ানো হয়েছে', 'Fed') : copy('এখন দিন', 'Give now')
      else if (done)
        copy('হয়ে গেছে', 'Done')
      else if (state == 'OVERDUE')
        copy('সময় পার হয়েছে', 'Overdue')
      else
        copy('আজ দেওয়ার দিন', 'Due today'),
    ];
    return IntrinsicHeight(
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                PdIconTile(
                  icon: _farmKindIcon(kind),
                  tone: done
                      ? PdTone.ok
                      : due == todayKey || due.isEmpty
                      ? PdTone.neutral
                      : PdTone.warn,
                  size: 36,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      constraints: const BoxConstraints(minHeight: 14),
                      color: PdColors.line,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 12 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            FarmJson.text(task['titleBn'], copy('কাজ', 'Task')),
                            style: const TextStyle(
                              fontSize: 15.5,
                              height: 22 / 15.5,
                              fontWeight: FontWeight.w600,
                              color: PdColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          when,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 20 / 13,
                            color: PdColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      parts.join(' · '),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: done ? PdColors.muted : PdColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FarmProfileRation extends StatelessWidget {
  const _FarmProfileRation({
    required this.scope,
    required this.data,
    required this.reload,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final VoidCallback reload;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final ration = FarmJson.map(data['ration']);
    final animalId = FarmJson.text(FarmJson.map(data['animal'])['id']);
    Future<void> build() async {
      await _farmOpenRation(context, scope, animalId);
      reload();
    }

    if (ration.isEmpty) {
      return FarmEmpty(
        title: copy('এই প্রাণীর রেশন নেই', 'This animal has no ration'),
        body: copy(
          'ওজন ও দুধের তথ্য দিয়ে রেশন বানান। তারপর সকাল, দুপুর ও সন্ধ্যার খাবার এখানে দেখাবে।',
          'Build a ration from the weight and milk. Each sitting then appears here.',
        ),
        icon: Icons.grass_outlined,
        action: scope.isOwner ? copy('রেশন বানান', 'Build a ration') : null,
        onAction: scope.isOwner ? build : null,
      );
    }
    final cost = FarmJson.number(ration['costPerDayTk']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FarmChip(
                    icon: Icons.grass_outlined,
                    label: _farmRationKindLabel(
                      FarmJson.text(ration['kind']),
                      copy,
                    ),
                    tone: FarmTone.primary,
                  ),
                  FarmChip(
                    icon: Icons.tune,
                    label: _farmTierLabel(FarmJson.text(ration['tier']), copy),
                    tone: FarmTone.info,
                  ),
                ],
              ),
              if (cost != null) ...[
                const SizedBox(height: 8),
                FarmKeyValue(
                  label: copy('প্রতিদিন খরচ', 'Daily cost'),
                  value: _farmMoney(copy, cost),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FarmSectionHead(title: copy('আজকের খাবার', 'Today’s feed')),
        _FarmMealCards(scope: scope, care: FarmJson.map(data['care'])),
        const SizedBox(height: 8),
        if (scope.isOwner)
          FarmButton(
            label: copy('রেশন বদলান', 'Change the ration'),
            icon: Icons.tune,
            kind: FarmButtonKind.outline,
            onPressed: build,
          ),
        const SizedBox(height: 8),
        FarmButton(
          label: copy('কী কিনতে হবে', 'What to buy'),
          icon: Icons.shopping_bag_outlined,
          kind: FarmButtonKind.outline,
          onPressed: () => FarmNav.open(context, scope, FarmPage.shoppingList),
        ),
      ],
    );
  }
}

class _FarmProfileHealth extends StatelessWidget {
  const _FarmProfileHealth({required this.scope, required this.data});
  final FarmScope scope;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final care = FarmJson.map(data['care']);
    final todayKey = FarmJson.text(care['todayKey']);
    final setup = FarmJson.rows(care, 'setup');
    final tasks = [
      for (final bucket in FarmJson.rows(care, 'buckets'))
        for (final task in FarmJson.rows(bucket, 'tasks')) task,
    ];
    final health = FarmJson.rows(data, 'health');
    final treatments = FarmJson.rows(data, 'treatments');
    final heldUnwell = FarmJson.integer(care['heldForUnwell']) ?? 0;
    final animalId = FarmJson.text(FarmJson.map(data['animal'])['id']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (setup.isNotEmpty) ...[
          FarmSectionHead(title: copy('সূচির অবস্থা', 'Plan engines')),
          FarmCard(
            child: Column(
              children: [
                for (final s in setup)
                  FarmKeyValue(
                    label: FarmJson.text(s['titleBn'], copy('সূচি', 'Plan')),
                    value: _farmSetupLabel(FarmJson.text(s['status']), copy),
                    tone: switch (FarmJson.text(s['status']).toUpperCase()) {
                      'ACTIVE' => FarmPalette.primary,
                      'UNAVAILABLE' => FarmPalette.errorInk,
                      _ => FarmPalette.warnInk,
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (tasks.isEmpty)
          FarmEmpty(
            title: copy('স্বাস্থ্য সূচি নেই', 'No health schedule'),
            body: copy(
              'এই প্রাণীর জন্য এখন কোনো টিকা বা কৃমিনাশকের কাজ নেই।',
              'The server returned no vaccination or deworming task for this animal yet.',
            ),
            icon: Icons.vaccines_outlined,
          )
        else
          for (final raw in tasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FarmCareTaskRow(
                scope: scope,
                task: raw,
                todayKey: todayKey,
                onTap: () => FarmNav.open(context, scope, switch (FarmJson.text(
                  raw['kind'],
                ).toUpperCase()) {
                  'VACCINE' => FarmPage.vaccinePlan,
                  'DEWORM' => FarmPage.dewormPlan,
                  'WEIGH' || 'WEIGHT' => FarmPage.weightEntry,
                  'FEED' || 'RATION' => FarmPage.animalRation,
                  _ => FarmPage.animalProfile,
                }, animalId: animalId),
              ),
            ),
        if (heldUnwell > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FarmNotice(
              copy(
                'প্রাণী অসুস্থ বলে ${copy.digits('$heldUnwell')}টি কাজ থামানো হয়েছে। সুস্থ হলে সূচি আবার চলবে।',
                '$heldUnwell tasks are held while the animal is unwell; the schedule resumes once it is well.',
              ),
              icon: Icons.pause_circle_outline,
              tone: FarmTone.warn,
            ),
          ),
        if (health.isNotEmpty || treatments.isNotEmpty) ...[
          const SizedBox(height: 8),
          FarmSectionHead(title: copy('স্বাস্থ্য রেকর্ড', 'Health records')),
          for (final raw in treatments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FarmRow(
                leading: const FarmIconTile(
                  icon: Icons.medication_outlined,
                  tone: FarmTone.info,
                ),
                title: FarmJson.text(
                  raw['title'],
                  copy('চিকিৎসা', 'Treatment'),
                ),
                subtitle: copy.digits(
                  _farmDay(FarmJson.text(raw['startDate'])),
                ),
                trailing: FarmChip(
                  label: _farmTreatmentLabel(
                    FarmJson.text(raw['status']),
                    copy,
                  ),
                  tone: FarmJson.text(raw['status']).toUpperCase() == 'ACTIVE'
                      ? FarmTone.warn
                      : FarmTone.primary,
                ),
              ),
            ),
          for (final raw in health)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FarmRow(
                leading: const FarmIconTile(
                  icon: Icons.health_and_safety_outlined,
                  tone: FarmTone.warn,
                ),
                title: FarmJson.text(
                  raw['title'],
                  copy('স্বাস্থ্য ঘটনা', 'Health event'),
                ),
                subtitle: [
                  _farmHealthType(FarmJson.text(raw['eventType']), copy),
                  copy.date(FarmJson.text(raw['recordedDate'])),
                ].where((v) => v.isNotEmpty).join(' · '),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FarmButton(
                label: copy('টিকা সূচি', 'Vaccine plan'),
                kind: FarmButtonKind.outline,
                onPressed: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.vaccinePlan,
                  animalId: animalId,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FarmButton(
                label: copy('কৃমিনাশক সূচি', 'Deworming plan'),
                kind: FarmButtonKind.outline,
                onPressed: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.dewormPlan,
                  animalId: animalId,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FarmProfileWeight extends StatelessWidget {
  const _FarmProfileWeight({
    required this.scope,
    required this.data,
    required this.reload,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final VoidCallback reload;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final weight = FarmJson.map(data['weight']);
    final current = FarmJson.map(weight['current']);
    final gain = FarmJson.map(weight['gain']);
    final history = FarmJson.rows(weight, 'history');
    final kg = FarmJson.number(current['kg']);
    final gPerDay = FarmJson.number(gain['gPerDay']);
    final measuredAt = FarmJson.text(current['measuredAt']);
    final daysLeft = FarmJson.integer(current['daysLeft']);
    final validDays = FarmJson.integer(current['validDays']);
    final animalId = FarmJson.text(FarmJson.map(data['animal'])['id']);
    final stale = FarmJson.text(current['status']).toUpperCase() == 'STALE';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('সর্বশেষ ওজন', 'Latest weight'),
                style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
              ),
              Text(
                kg == null
                    ? copy('ওজন নেই', 'No weight')
                    : copy(
                        '${copy.digits(_farmNumber(kg))} কেজি',
                        '${_farmNumber(kg)} kg',
                      ),
                style: const TextStyle(
                  fontSize: 28,
                  height: 36 / 28,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              if (measuredAt.isNotEmpty)
                Text(
                  '${copy.date(measuredAt)} · '
                  '${_farmWeightSource(FarmJson.text(current['source']), copy)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: FarmPalette.muted,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _FarmWeightMetric(
                      icon: Icons.trending_up,
                      label: copy('বৃদ্ধি/দিন', 'Gain/day'),
                      value: gPerDay == null
                          ? '—'
                          : copy(
                              '${copy.digits(_farmNumber(gPerDay))} গ্রাম',
                              '${_farmNumber(gPerDay)} g',
                            ),
                      note: gain.isEmpty
                          ? copy('দুইটি মাপ দরকার', 'needs two weighings')
                          : copy(
                              '${copy.digits('${FarmJson.integer(gain['points']) ?? 0}')}টি মাপ, '
                                  '${copy.digits('${FarmJson.integer(gain['basisDays']) ?? 0}')} দিনে',
                              '${FarmJson.integer(gain['points']) ?? 0} points over '
                                  '${FarmJson.integer(gain['basisDays']) ?? 0} days',
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FarmWeightMetric(
                      icon: Icons.calendar_today_outlined,
                      label: copy('পরবর্তী ওজন', 'Next weighing'),
                      value: daysLeft == null
                          ? '—'
                          : copy(
                              '${copy.digits('$daysLeft')} দিন পর',
                              'in $daysLeft days',
                            ),
                      note: stale
                          ? copy('ওজন পুরোনো', 'weight is stale')
                          : validDays == null
                          ? null
                          : copy(
                              '${copy.digits('$validDays')} দিন বৈধ',
                              'valid $validDays days',
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FarmSectionHead(
          title: copy('ইতিহাস', 'History'),
          action: copy('নতুন ওজন', 'Add weight'),
          onAction: () async {
            await FarmNav.open(
              context,
              scope,
              FarmPage.weightEntry,
              animalId: animalId,
            );
            reload();
          },
        ),
        if (history.isEmpty)
          FarmEmpty(
            title: copy('এখনো ওজন লেখা হয়নি', 'No weight recorded'),
            body: copy(
              'এই প্রাণীর কোনো ওজন এখনো লেখা হয়নি। ওজন ছাড়া রেশন বানানো যায় না।',
              'The server returned no weight for this animal. A ration cannot be built without one.',
            ),
            icon: Icons.scale_outlined,
          )
        else
          FarmCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < history.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            copy(
                              '${copy.digits(_farmNumber(FarmJson.number(history[i]['kg']) ?? 0))} কেজি',
                              '${_farmNumber(FarmJson.number(history[i]['kg']) ?? 0)} kg',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: FarmPalette.ink,
                            ),
                          ),
                        ),
                        Text(
                          [
                            copy.date(FarmJson.text(history[i]['measuredAt'])),
                            _farmWeightSource(
                              FarmJson.text(history[i]['source']),
                              copy,
                            ),
                          ].where((v) => v.isNotEmpty).join(' · '),
                          style: const TextStyle(
                            fontSize: 13,
                            color: FarmPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i != history.length - 1)
                    const Divider(height: 1, color: FarmPalette.border),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
        FarmNotice(
          copy(
            'ওজন ৩০ দিনের বেশি পুরোনো হলে রেশন নতুন করে নিশ্চিত করতে হয়।',
            'A weight older than 30 days needs the ration confirmed again.',
          ),
          icon: Icons.info_outline,
          tone: FarmTone.neutral,
        ),
      ],
    );
  }
}

class _FarmProfileRepro extends StatelessWidget {
  const _FarmProfileRepro({
    required this.scope,
    required this.data,
    required this.reload,
    this.datesShownElsewhere = false,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final VoidCallback reload;

  /// The breeding record page already lists the server's dates above, so the
  /// "dates are missing" notice would contradict it.
  final bool datesShownElsewhere;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final repro = FarmJson.map(data['reproduction']);
    final events = FarmJson.rows(data, 'reproductionEvents');
    final family = FarmJson.map(data['family']);
    final calves = FarmJson.rows(family, 'calves');
    final dams = FarmJson.rows(family, 'dams');
    final followUps = FarmJson.rows(data, 'aiServiceFollowUps');
    final animalId = FarmJson.text(FarmJson.map(data['animal'])['id']);
    final known = repro.isNotEmpty;
    final conception = FarmJson.optional(repro['conceptionDate']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('বর্তমান অবস্থা', 'Current state'),
                style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
              ),
              Text(
                _farmPregnancyLabel(repro['pregnant'], copy),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              if (repro['lactating'] != null)
                Text(
                  repro['lactating'] == true
                      ? copy('দুধ দিচ্ছে', 'Lactating')
                      : copy('দুধ দিচ্ছে না', 'Not lactating'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: FarmPalette.muted,
                  ),
                ),
              const SizedBox(height: 8),
              FarmKeyValue(
                label: copy('গর্ভধারণের তারিখ', 'Conception date'),
                value: conception == null ? '—' : copy.date(conception),
              ),
              if (calves.isNotEmpty)
                FarmKeyValue(
                  label: copy('বাছুর', 'Calves'),
                  value: calves
                      .map((r) => FarmJson.text(r['name'], '—'))
                      .join(', '),
                ),
              if (dams.isNotEmpty)
                FarmKeyValue(
                  label: copy('মা', 'Dam'),
                  value: dams
                      .map((r) => FarmJson.text(r['name'], '—'))
                      .join(', '),
                ),
              if (!datesShownElsewhere && (!known || repro['pregnant'] == null))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FarmNotice(
                    copy(
                      'সম্ভাব্য প্রসব ও শুকনো করার তারিখ ডাক্তারের যাচাই করা নিয়ম থেকে আসে। এই মুহূর্তে সেটি নেই, তাই দেখানো হচ্ছে না।',
                      'Expected calving and dry-off dates come from server-side vet-verified rules. This response does not include them, so none is shown.',
                    ),
                    icon: Icons.verified_outlined,
                    tone: FarmTone.warn,
                  ),
                ),
            ],
          ),
        ),
        if (followUps.isNotEmpty) ...[
          const SizedBox(height: 16),
          FarmSectionHead(
            title: copy(
              'এআই ফলো-আপ · ${copy.digits('${followUps.length}')}',
              'AI follow-ups · ${followUps.length}',
            ),
          ),
          for (final raw in followUps)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _FarmAiFollowUpCard(raw: raw, copy: copy),
            ),
        ],
        const SizedBox(height: 16),
        FarmSectionHead(
          title: events.isEmpty
              ? copy('ঘটনার তালিকা', 'Event history')
              : copy(
                  'ঘটনার তালিকা · ${copy.digits('${events.length}')}',
                  'Event history · ${events.length}',
                ),
        ),
        if (events.isEmpty)
          FarmEmpty(
            title: copy('কোনো ঘটনা নেই', 'No events'),
            body: copy(
              'এই প্রাণীর কোনো প্রজনন ঘটনা এখনো নেই। হিট, এআই বা প্রসব লিখলে এখানে আসবে।',
              'The server returned no breeding event for this animal. Heat, insemination and calving appear here.',
            ),
            icon: Icons.favorite_border,
          )
        else
          FarmCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < events.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FarmIconTile(
                          icon: _farmReproEventIcon(
                            FarmJson.text(events[i]['event']),
                          ),
                          tone: FarmTone.primary,
                          size: 36,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _farmReproEventLabel(
                                  FarmJson.text(events[i]['event']),
                                  copy,
                                ),
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 22 / 15,
                                  fontWeight: FontWeight.w600,
                                  color: FarmPalette.ink,
                                ),
                              ),
                              if (FarmJson.optional(events[i]['date']) != null)
                                Text(
                                  copy.date(FarmJson.text(events[i]['date'])),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 18 / 13,
                                    color: FarmPalette.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i != events.length - 1)
                    const Divider(height: 1, color: FarmPalette.border),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        FarmSectionHead(title: copy('প্রজনন লিখুন', 'Record breeding')),
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FarmButton(
                label: copy(
                  'কৃত্রিম প্রজনন কর্মী ডাকুন',
                  'Call a breeding worker',
                ),
                icon: Icons.support_agent,
                onPressed: () => _farmOpenTechnicians(context, scope, animalId),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FarmButton(
                      label: copy('হিট লিখুন', 'Record heat'),
                      kind: FarmButtonKind.outline,
                      onPressed: () => _farmReproEvent(
                        context,
                        scope,
                        animalId,
                        'HEAT',
                        reload,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FarmButton(
                      label: copy('এআই দেওয়া হয়েছে', 'Record AI'),
                      kind: FarmButtonKind.outline,
                      onPressed: () => _farmReproEvent(
                        context,
                        scope,
                        animalId,
                        'INSEMINATED',
                        reload,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FarmButton(
                label: copy(
                  'গর্ভ, প্রসব বা অন্য ঘটনা',
                  'Pregnancy, calving, other',
                ),
                kind: FarmButtonKind.outline,
                onPressed: () =>
                    _farmReproEvent(context, scope, animalId, '', reload),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

IconData _farmReproEventIcon(String event) => switch (event) {
  'HEAT' => Icons.bolt_outlined,
  'INSEMINATED' => Icons.science_outlined,
  'PREGNANCY_CONFIRMED' => Icons.check_circle_outline,
  'PREGNANCY_LOST' => Icons.error_outline,
  'CALVED' => Icons.child_friendly_outlined,
  'MILKING_STARTED' => Icons.water_drop_outlined,
  'DRY_OFF' => Icons.pause_circle_outline,
  _ => Icons.event_available_outlined,
};

/// One completed (or planned) insemination with the genetics the certificate carries.
class _FarmAiFollowUpCard extends StatelessWidget {
  const _FarmAiFollowUpCard({required this.raw, required this.copy});
  final Map<String, dynamic> raw;
  final FarmCopy copy;

  @override
  Widget build(BuildContext context) {
    final bull = FarmJson.map(raw['bull']);
    final serviceDate = FarmJson.optional(raw['serviceDate']);
    final checkDate = FarmJson.optional(raw['pregnancyCheckDate']);
    final breed = FarmJson.text(
      raw['breed'],
      FarmJson.text(bull['breed'], '—'),
    );
    final code = FarmJson.text(bull['code']);
    final name = FarmJson.text(bull['name']);
    final straws = FarmJson.optional(raw['straws']);
    final pedigree = [
      if (FarmJson.optional(bull['sire']) != null)
        '${copy('পিতা', 'Sire')} ${FarmJson.text(bull['sire'])}',
      if (FarmJson.optional(bull['dam']) != null)
        '${copy('মা', 'Dam')} ${FarmJson.text(bull['dam'])}',
      if (FarmJson.optional(bull['grandsire']) != null)
        '${copy('দাদা', 'Grandsire')} ${FarmJson.text(bull['grandsire'])}',
    ].join(' · ');
    return FarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FarmIconTile(
                icon: Icons.science_outlined,
                tone: FarmTone.info,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty
                          ? copy('কৃত্রিম প্রজনন', 'Artificial insemination')
                          : name,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 24 / 16,
                        fontWeight: FontWeight.w600,
                        color: FarmPalette.ink,
                      ),
                    ),
                    Text(
                      [
                        breed,
                        if (code.isNotEmpty) '${copy('ষাঁড়', 'Bull')} $code',
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 18 / 13,
                        color: FarmPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FarmChip(
                label: checkDate == null
                    ? copy('যাচাই বাকি', 'Check pending')
                    : copy('যাচাই হয়েছে', 'Checked'),
                tone: checkDate == null ? FarmTone.warn : FarmTone.primary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (serviceDate != null)
            FarmKeyValue(
              label: copy('প্রজননের তারিখ', 'Service date'),
              value: copy.date(serviceDate),
            ),
          if (checkDate != null)
            FarmKeyValue(
              label: copy('গর্ভ যাচাই', 'Pregnancy check'),
              value: copy.date(checkDate),
            ),
          if (FarmJson.number(straws) != null)
            FarmKeyValue(
              label: copy('স্ট্র', 'Straws'),
              value: copy.digits(_farmNumber(FarmJson.number(straws) ?? 0)),
            ),
          if (pedigree.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                pedigree,
                style: const TextStyle(
                  fontSize: 13,
                  height: 20 / 13,
                  color: FarmPalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _farmReproEvent(
  BuildContext context,
  FarmScope scope,
  String animalId,
  String type,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final form = await _planForm(
    context,
    scope.controller,
    copy('প্রজনন ঘটনা', 'Breeding event'),
    [
      _PlanField(
        'event',
        copy('কী হয়েছে', 'What happened'),
        initial: type,
        required: true,
        options: {
          for (final event in const [
            'HEAT',
            'INSEMINATED',
            'PREGNANCY_CONFIRMED',
            'PREGNANCY_LOST',
            'CALVED',
            'MILKING_STARTED',
            'DRY_OFF',
          ])
            event: _farmReproEventLabel(event, copy),
        },
      ),
      _PlanField(
        'date',
        copy('তারিখ (বছর-মাস-দিন)', 'Date (YYYY-MM-DD)'),
        initial: _planToday(),
        required: true,
      ),
      _PlanField(
        'note',
        copy(
          'নোট / টেকনিশিয়ানের নাম (ঐচ্ছিক)',
          'Note / technician (optional)',
        ),
      ),
    ],
  );
  if (form == null || !context.mounted) return;
  final note = form['note'] ?? '';
  try {
    await scope.api.post(scope.farmId, 'animals/$animalId/reproduction', {
      'event': form['event'],
      'date': form['date'],
      'requestId': _planUuid(),
      if (note.isNotEmpty)
        'note': note.length > 200 ? note.substring(0, 200) : note,
    });
    if (context.mounted) {
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
    }
    onSaved();
  } catch (e) {
    if (context.mounted) _farmToast(context, _farmFail(e, copy));
  }
}

class _FarmProfileMilk extends StatelessWidget {
  const _FarmProfileMilk({
    required this.scope,
    required this.data,
    required this.reload,
  });
  final VoidCallback reload;
  final FarmScope scope;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final milk = FarmJson.rows(data, 'milk');
    final daily = FarmJson.rows(data, 'daily');
    final todayKey = FarmJson.text(FarmJson.map(data['care'])['todayKey']);
    final reproduction = FarmJson.map(data['reproduction']);
    final today = milk
        .where((m) => _farmDay(FarmJson.text(m['recordedDate'])) == todayKey)
        .toList();
    final todayLiters = today
        .map((m) => FarmJson.number(m['quantityLiters']))
        .whereType<double>()
        .fold<double>(0, (a, b) => a + b);
    final morning = today
        .where((m) => FarmJson.text(m['session']).toUpperCase() == 'MORNING')
        .map((m) => FarmJson.number(m['quantityLiters']))
        .whereType<double>()
        .fold<double>(0, (a, b) => a + b);
    final evening = today
        .where((m) => FarmJson.text(m['session']).toUpperCase() == 'EVENING')
        .map((m) => FarmJson.number(m['quantityLiters']))
        .whereType<double>()
        .fold<double>(0, (a, b) => a + b);
    final highest = milk
        .map((m) => FarmJson.number(m['quantityLiters']))
        .whereType<double>()
        .fold<double?>(null, (a, b) => a == null || b > a ? b : a);
    final last = milk.isEmpty ? null : milk.first;
    final points = _farmMilkPoints(copy, daily, days: 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('আজ', 'Today'),
                style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
              ),
              Text(
                today.isEmpty
                    ? copy('আজ লেখা হয়নি', 'Not recorded today')
                    : copy(
                        '${copy.digits(_farmNumber(todayLiters))} লিটার',
                        '${_farmNumber(todayLiters)} L',
                      ),
                style: const TextStyle(
                  fontSize: 28,
                  height: 36 / 28,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              if (today.isNotEmpty)
                Text(
                  copy(
                    'সকাল ${copy.digits(_farmNumber(morning))} · বিকাল ${copy.digits(_farmNumber(evening))}',
                    'Morning ${_farmNumber(morning)} · Evening ${_farmNumber(evening)}',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    color: FarmPalette.muted,
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FarmKeyValue(
                      label: copy('সর্বোচ্চ (রেকর্ডে)', 'Highest recorded'),
                      value: highest == null
                          ? '—'
                          : copy(
                              '${copy.digits(_farmNumber(highest))} লিটার',
                              '${_farmNumber(highest)} L',
                            ),
                    ),
                  ),
                  Expanded(
                    child: FarmKeyValue(
                      label: copy('রেকর্ড', 'Records'),
                      value: copy.digits('${milk.length}'),
                    ),
                  ),
                ],
              ),
              FarmKeyValue(
                label: copy('শেষ দুধ', 'Last milk'),
                value: last == null
                    ? '—'
                    : [
                        copy.date(FarmJson.text(last['recordedDate'])),
                        _farmSession(FarmJson.text(last['session']), copy),
                      ].where((v) => v.isNotEmpty).join(' · '),
              ),
              FarmKeyValue(
                label: copy('দুধ দিচ্ছে', 'Lactating'),
                value: reproduction['lactating'] == true
                    ? copy('হ্যাঁ', 'Yes')
                    : reproduction['lactating'] == false
                    ? copy('না', 'No')
                    : '—',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FarmSectionHead(title: copy('লিটার প্রতিদিন', 'Litres per day')),
        if (points.isEmpty)
          FarmEmpty(
            title: copy('দুধের হিসাব আসেনি', 'No milk records returned'),
            body: copy(
              'এই প্রাণীর দুধের কোনো দিনের হিসাব এখনো নেই।',
              'The server returned no day-wise milk figures for this animal.',
            ),
            icon: Icons.show_chart,
          )
        else
          FarmCard(child: FarmBarChart(points: points)),
        const SizedBox(height: 12),
        FarmButton(
          label: copy('দুধ লিখুন', 'Record milk'),
          icon: Icons.water_drop_outlined,
          onPressed: () => _farmRecordMilk(
            context,
            scope,
            FarmJson.text(FarmJson.map(data['animal'])['id']),
            reload,
          ),
        ),
        const SizedBox(height: 8),
        FarmNotice(
          copy(
            'কম দুধ বা হঠাৎ পরিবর্তন দেখলে খামার হোমে “মনোযোগ দরকার” এ দেখানো হবে।',
            'A drop or sudden change shows under needs attention on the farm home.',
          ),
          icon: Icons.info_outline,
          tone: FarmTone.neutral,
        ),
      ],
    );
  }
}

class _FarmProfileMoney extends StatelessWidget {
  const _FarmProfileMoney({required this.scope, required this.data});
  final FarmScope scope;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final ledger = FarmJson.map(data['ledger']);
    if (!scope.financeVisible) {
      return FarmEmpty(
        title: copy('শুধু মালিক দেখতে পারেন', 'Owner only'),
        body: copy(
          'প্রাণীর আর্থিক হিসাব মালিকের অনুমতি ছাড়া দেখা যায় না।',
          'Per-animal finance needs the owner’s permission.',
        ),
        icon: Icons.lock_outline,
      );
    }
    if (ledger.isEmpty) {
      return FarmEmpty(
        title: copy('আর্থিক তথ্য নেই', 'No financial data'),
        body: copy(
          'এই প্রাণীর কোনো আয়-ব্যয়ের হিসাব এখনো নেই। খরচ ও আয় লিখলে এখানে দেখা যাবে।',
          'The server returned no income or expense for this animal. Costs and income appear here once recorded.',
        ),
        icon: Icons.payments_outlined,
      );
    }
    final income = FarmJson.number(ledger['incomeTk']);
    final expense = FarmJson.number(ledger['expenseTk']);
    return Column(
      children: [
        FarmCard(
          child: Column(
            children: [
              FarmKeyValue(
                label: copy('মোট আয়', 'Total income'),
                value: _farmMoney(copy, income),
                tone: FarmPalette.primary,
              ),
              FarmKeyValue(
                label: copy('মোট খরচ', 'Total expense'),
                value: _farmMoney(copy, expense),
                tone: FarmPalette.errorInk,
              ),
              if (income != null && expense != null)
                FarmKeyValue(
                  label: copy('নিট', 'Net'),
                  value: _farmMoney(copy, income - expense),
                  tone: income - expense >= 0
                      ? FarmPalette.primary
                      : FarmPalette.errorInk,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FarmProfileDocs extends StatefulWidget {
  const _FarmProfileDocs({
    required this.scope,
    required this.data,
    required this.animal,
    required this.reload,
    required this.onTab,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final Map<String, dynamic> animal;
  final VoidCallback reload;
  final ValueChanged<String> onTab;

  @override
  State<_FarmProfileDocs> createState() => _FarmProfileDocsState();
}

class _FarmProfileDocsState extends State<_FarmProfileDocs> {
  var busy = false;

  /// Uploads one photo, then records it on the animal; both steps are the
  /// server's own upload and registry routes.
  Future<void> _add() async {
    final scope = widget.scope;
    final copy = scope.copy;
    setState(() => busy = true);
    try {
      final result = await const MethodChannel('pranidoctor/photo')
          .invokeMapMethod<String, dynamic>('pick');
      if (result == null ||
          result['bytes'] is! Uint8List ||
          result['mime'] is! String) {
        if (mounted) setState(() => busy = false);
        return;
      }
      final mediaAssetId = await scope.controller.authApi.uploadAnimalPhoto(
        result['bytes'] as Uint8List,
        result['mime'] as String,
      );
      await scope.api.route(
        'POST',
        '/animals/${FarmJson.text(widget.animal['id'])}/photos',
        {
          'photo': {'angle': 'LEFT', 'mediaAssetId': mediaAssetId},
        },
      );
      if (!mounted) return;
      setState(() => busy = false);
      widget.reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      _farmToast(context, _farmFail(e, copy));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    final data = widget.data;
    final photo = FarmJson.optional(widget.animal['photoUrl']);
    final care = FarmJson.map(data['care']);
    final tasks = [
      for (final bucket in FarmJson.rows(care, 'buckets'))
        for (final task in FarmJson.rows(bucket, 'tasks')) task,
    ];
    String? lastOf(String kind) => tasks
        .where(
          (t) =>
              FarmJson.text(t['kind']).toUpperCase() == kind &&
              FarmJson.text(t['state']).toUpperCase() == 'DONE',
        )
        .map((t) => FarmJson.text(t['dueKey']))
        .fold<String?>(null, (a, b) => a == null || b.compareTo(a) > 0 ? b : a);
    final weights = FarmJson.rows(FarmJson.map(data['weight']), 'history');
    final health = FarmJson.rows(data, 'health');
    final treatments = FarmJson.rows(data, 'treatments');
    final lastHealth = [...health, ...treatments]
        .map(
          (r) => FarmJson.text(
            r['dateKey'] ?? r['recordedDate'] ?? r['date'] ?? r['createdAt'],
          ),
        )
        .where((v) => v.isNotEmpty)
        .fold<String?>(null, (a, b) => a == null || b.compareTo(a) > 0 ? b : a);
    final ration = FarmJson.map(data['ration']);
    final vaccine = lastOf('VACCINE');
    final deworm = lastOf('DEWORM');
    final identifiers = FarmJson.rows(data, 'identifiers');
    String? date(String? key) =>
        key == null || key.isEmpty ? null : pdDate(key, bengali: copy.bengali);
    final records = <(String, String?, IconData, PdTone, VoidCallback)>[
      (
        copy('প্রেসক্রিপশন', 'Prescription'),
        date(lastHealth) ??
            (health.isEmpty && treatments.isEmpty
                ? copy('এখনো নেই', 'None yet')
                : null),
        Icons.medical_information_outlined,
        PdTone.info,
        () => widget.onTab('health'),
      ),
      (
        copy('টিকার রেকর্ড', 'Vaccination record'),
        vaccine == null
            ? copy('এখনো নেই', 'None yet')
            : copy(
                'শেষ টিকা ${copy.digits(date(vaccine)!)}',
                'last ${date(vaccine)}',
              ),
        Icons.vaccines_outlined,
        PdTone.ok,
        () => FarmNav.open(
          context,
          scope,
          FarmPage.vaccinePlan,
          animalId: FarmJson.text(widget.animal['id']),
        ),
      ),
      (
        copy('কৃমির ওষুধের রেকর্ড', 'Deworming record'),
        deworm == null
            ? copy('এখনো নেই', 'None yet')
            : copy('শেষ ${copy.digits(date(deworm)!)}', 'last ${date(deworm)}'),
        Icons.medication_outlined,
        PdTone.ok,
        () => FarmNav.open(
          context,
          scope,
          FarmPage.dewormPlan,
          animalId: FarmJson.text(widget.animal['id']),
        ),
      ),
      (
        copy('ওজনের ইতিহাস', 'Weight history'),
        weights.isEmpty
            ? copy('এখনো মাপা হয়নি', 'Never weighed')
            : copy(
                '${copy.digits('${weights.length}')} বার মাপা হয়েছে',
                'weighed ${weights.length} times',
              ),
        Icons.scale_outlined,
        PdTone.ok,
        () => widget.onTab('weight'),
      ),
      (
        copy('রেশনের ইতিহাস', 'Ration history'),
        ration.isEmpty
            ? copy('রেশন নেই', 'No ration')
            : '${_farmTierLabel(FarmJson.text(ration['tier']), copy)} · '
                  '${_farmRationKindLabel(FarmJson.text(ration['kind']), copy)}',
        Icons.grass_outlined,
        PdTone.ok,
        () => widget.onTab('ration'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdSectionTitle(
          copy('ছবি', 'Photos'),
          action: busy ? null : copy('যোগ করুন', 'Add'),
          onAction: busy ? null : _add,
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            if (photo != null)
              PdAvatar(
                photoUrl: photo,
                loader: scope.controller.authApi.animalPhoto,
                size: 108,
                radius: 14,
              ),
            InkWell(
              onTap: busy ? null : _add,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PdColors.fieldBorder, width: 1.5),
                ),
                child: const Icon(
                  Icons.add_a_photo_outlined,
                  color: PdColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        PdSectionTitle(copy('কাগজপত্র ও রেকর্ড', 'Papers and records')),
        PdCard(
          flush: true,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < records.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: PdColors.rowLine),
                PdLineRow(
                  label: records[i].$1,
                  note: records[i].$2,
                  leading: PdIconTile(
                    icon: records[i].$3,
                    tone: records[i].$4,
                    size: 36,
                  ),
                  onTap: records[i].$5,
                ),
              ],
            ],
          ),
        ),
        if (identifiers.isNotEmpty) ...[
          const SizedBox(height: 16),
          PdSectionTitle(copy('নম্বর', 'Numbers')),
          PdCard(
            flush: true,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < identifiers.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: PdColors.rowLine),
                  PdLineRow(
                    label: _farmIdentifierKind(
                      FarmJson.text(identifiers[i]['kind']),
                      copy,
                    ),
                    value: copy.digits(
                      FarmJson.text(identifiers[i]['value'], '—'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class FarmAnimalTimelinePage extends StatefulWidget {
  const FarmAnimalTimelinePage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmAnimalTimelinePage> createState() => _FarmAnimalTimelinePageState();
}

class _FarmAnimalTimelinePageState extends State<FarmAnimalTimelinePage> {
  int filter = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    const kinds = [
      ('সব', 'All', 'ALL'),
      ('ওজন', 'Weight', 'WEIGHT'),
      ('টিকা', 'Vaccine', 'VACCINE'),
      ('কৃমি', 'Deworm', 'DEWORM'),
      ('রেশন', 'Ration', 'RATION'),
      ('চেক-ইন', 'Check-in', 'CHECKIN'),
      ('নিবন্ধন', 'Registered', 'REGISTERED'),
    ];
    return FarmScaffold(
      copy: copy,
      title: copy('প্রাণীর পূর্ণ ইতিহাস', 'Full history'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmFilters(
          values: [for (final k in kinds) copy(k.$1, k.$2)],
          index: filter,
          icons: const [
            Icons.list_alt,
            Icons.scale_outlined,
            Icons.vaccines_outlined,
            Icons.medication_outlined,
            Icons.grass_outlined,
            Icons.check_circle_outline,
            Icons.badge_outlined,
          ],
          onChanged: (v) => setState(() => filter = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.animal(widget.animalId, 'profile'),
          builder: (data, reload) {
            final kind = kinds[filter].$3;
            final rows = FarmJson.rows(data, 'history').where((r) {
              if (kind == 'ALL') return true;
              return FarmJson.text(r['kind']).toUpperCase() == kind;
            }).toList();
            if (rows.isEmpty) {
              return FarmEmpty(
                title: copy('এই খাতে কিছু নেই', 'Nothing in this group'),
                icon: Icons.history,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmRow(
                      leading: FarmIconTile(
                        icon: _farmKindIcon(FarmJson.text(raw['kind'])),
                        tone: _farmToneOf(FarmJson.text(raw['tone'])),
                      ),
                      title: FarmJson.text(raw['title']),
                      subtitle: [
                        _farmWhen(copy, raw),
                        FarmJson.text(raw['summary']),
                      ].where((v) => v.isNotEmpty).join(' · '),
                      trailing: raw['verified'] == false
                          ? FarmChip(
                              icon: Icons.flag_outlined,
                              label: copy('যাচাই হয়নি', 'Not verified'),
                              tone: FarmTone.warn,
                            )
                          : null,
                    ),
                  ),
                FarmNotice(
                  copy(
                    'ইতিহাস মোছা যায় না। ভুল হলে “ভুল ছিল” চিহ্ন দিন।',
                    'History is never deleted. Mark a mistake instead.',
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
  }
}

/// `2026-12-16T07:12:08.067Z` → `2026-12-16`. The server sends ISO instants and
/// day keys; the client shows the day it carries rather than recomputing one.
String _farmDay(String value) =>
    value.length >= 10 ? value.substring(0, 10) : value;

/// 167.55 → "167.55", 302.0 → "302".
String _farmNumber(double value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
}

/// Money arrives as a bare number; null means this role may not see it.
String _farmMoney(FarmCopy copy, double? value) => value == null
    ? copy('লুকানো', 'Hidden')
    : '৳${copy.digits(_farmNumber(value))}';

String? _farmNamed(Object? raw, FarmCopy copy) {
  final node = FarmJson.map(raw);
  final bn = FarmJson.optional(node['labelBn']);
  final en = FarmJson.optional(node['labelEn']);
  if (bn == null && en == null) return FarmJson.optional(node['name']);
  return copy(bn ?? en!, en ?? bn!);
}

String _farmPregnancyLabel(Object? value, FarmCopy copy) => switch (value) {
  true => copy('গর্ভবতী', 'Pregnant'),
  false => copy('গর্ভবতী নয়', 'Not pregnant'),
  _ => copy('জানা নেই', 'Unknown'),
};

String _farmTierLabel(String code, FarmCopy copy) =>
    switch (code.toUpperCase()) {
      'ECONOMY' => copy('কম খরচের', 'Low cost'),
      'BALANCED' => copy('মাঝারি', 'Balanced'),
      'HIGH' => copy('বেশি পুষ্টির', 'High nutrition'),
      _ => copy('টিয়ার নেই', 'No tier'),
    };

String _farmRationKindLabel(String code, FarmCopy copy) =>
    switch (code.toUpperCase()) {
      'QURBANI' => copy('কোরবানি প্যাকেজ', 'Qurbani package'),
      _ => copy('সাধারণ রেশন', 'Standard ration'),
    };

String _farmSetupLabel(String status, FarmCopy copy) =>
    switch (status.toUpperCase()) {
      'ACTIVE' => copy('চালু', 'Running'),
      'NEEDS_ANSWERS' => copy('উত্তর দরকার', 'Needs answers'),
      'WAITING_VET' => copy('ডাক্তারের অপেক্ষা', 'Waiting for a vet'),
      'NOT_STARTED' => copy('শুরু হয়নি', 'Not started'),
      'UNAVAILABLE' => copy('চালু করা যায়নি', 'Unavailable'),
      _ => copy('অজানা', 'Unknown'),
    };

String _farmStateLabel(String state, FarmCopy copy) =>
    switch (state.toUpperCase()) {
      'OVERDUE' => copy('দেরি', 'Overdue'),
      'DUE' => copy('আজ দিতে হবে', 'Due today'),
      'UPCOMING' => copy('আসছে', 'Upcoming'),
      'DONE' => copy('হয়েছে', 'Done'),
      _ => copy('বাকি', 'Pending'),
    };

FarmTone _farmStateTone(String state) => switch (state.toUpperCase()) {
  'OVERDUE' => FarmTone.error,
  'DUE' => FarmTone.warn,
  'DONE' => FarmTone.primary,
  _ => FarmTone.info,
};

bool _farmDueNow(Map<String, dynamic> task, String todayKey) {
  final state = FarmJson.text(task['state']).toUpperCase();
  if (state == 'DONE') return false;
  if (state == 'OVERDUE' || state == 'DUE') return true;
  final due = FarmJson.text(task['dueKey']);
  return due.isNotEmpty && due.compareTo(todayKey) <= 0;
}

String _farmKindLabel(String kind, FarmCopy copy) =>
    switch (kind.toUpperCase()) {
      'VACCINE' => copy('টিকা', 'Vaccine'),
      'DEWORM' => copy('কৃমিনাশক', 'Deworming'),
      'WEIGH' => copy('ওজন', 'Weighing'),
      'FEED' => copy('খাবার', 'Feed'),
      _ => '',
    };

IconData _farmKindIcon(String kind) => switch (kind.toUpperCase()) {
  'VACCINE' => Icons.vaccines_outlined,
  'DEWORM' => Icons.medication_outlined,
  'WEIGH' || 'WEIGHT' => Icons.scale_outlined,
  'FEED' || 'RATION' => Icons.grass_outlined,
  'CHECKIN' => Icons.check_circle_outline,
  'REGISTERED' => Icons.badge_outlined,
  _ => Icons.task_alt,
};

FarmTone _farmToneOf(String tone) => switch (tone.toUpperCase()) {
  'GOOD' => FarmTone.primary,
  'WARN' => FarmTone.warn,
  'ERROR' => FarmTone.error,
  'INFO' => FarmTone.info,
  _ => FarmTone.neutral,
};

String _farmTaskTitle(Map<String, dynamic> task, FarmCopy copy) =>
    FarmJson.text(
      task['titleBn'],
      FarmJson.text(
        task['title'],
        FarmJson.text(task['name'], copy('কাজ', 'Task')),
      ),
    );

String? _farmTaskNote(
  Map<String, dynamic> task,
  FarmCopy copy,
  String todayKey,
) {
  final due = _farmDay(FarmJson.text(task['dueKey']));
  final parts = [
    _farmKindLabel(FarmJson.text(task['kind']), copy),
    if (due.isNotEmpty && due != todayKey) copy.date(due),
  ].where((v) => v.isNotEmpty).join(' · ');
  return parts.isEmpty ? null : parts;
}

String _farmWhen(FarmCopy copy, Map<String, dynamic> row) => [
  copy.date(FarmJson.text(row['at'])),
  FarmJson.text(row['by']),
].where((v) => v.isNotEmpty).join(' · ');

String _farmWeightSource(String code, FarmCopy copy) =>
    switch (code.toUpperCase()) {
      'TAPE' => copy('ফিতা দিয়ে মাপা', 'Tape measure'),
      'KNOWN' => copy('জানা ওজন', 'Known weight'),
      'AI' => copy('ছবি থেকে', 'From a photo'),
      _ => '',
    };

String _farmSession(String code, FarmCopy copy) => switch (code.toUpperCase()) {
  'MORNING' => copy('সকাল', 'Morning'),
  'EVENING' => copy('বিকাল', 'Evening'),
  _ => '',
};

String _farmTreatmentLabel(String status, FarmCopy copy) =>
    switch (status.toUpperCase()) {
      'ACTIVE' => copy('চলছে', 'Ongoing'),
      'COMPLETED' => copy('শেষ', 'Finished'),
      'STOPPED' => copy('বন্ধ', 'Stopped'),
      _ => copy('অজানা', 'Unknown'),
    };

String _farmHealthType(String type, FarmCopy copy) =>
    switch (type.toUpperCase()) {
      'SYMPTOM' => copy('উপসর্গ', 'Symptom'),
      'DIAGNOSIS' => copy('রোগ নির্ণয়', 'Diagnosis'),
      'DISEASE' => copy('রোগ', 'Disease'),
      'CHECKUP' => copy('পরীক্ষা', 'Check-up'),
      'TREATMENT_REF' => copy('চিকিৎসা', 'Treatment'),
      _ => '',
    };

String _farmReproEventLabel(String event, FarmCopy copy) => switch (event
    .toUpperCase()) {
  'HEAT' => copy('হিট দেখা গেছে', 'Heat recorded'),
  'INSEMINATED' => copy('কৃত্রিম প্রজনন হয়েছে', 'Insemination done'),
  'PREGNANCY_CONFIRMED' => copy('গর্ভ নিশ্চিত হয়েছে', 'Pregnancy confirmed'),
  'PREGNANCY_LOST' => copy('গর্ভ নষ্ট হয়েছে', 'Pregnancy lost'),
  'CALVED' => copy('প্রসব হয়েছে', 'Calved'),
  'MILKING_STARTED' => copy('দুধ দেওয়া শুরু', 'Milking started'),
  'DRY_OFF' => copy('শুকনো করা হয়েছে', 'Dried off'),
  _ => copy('প্রজনন ঘটনা', 'Breeding event'),
};

String _farmIdentifierKind(String kind, FarmCopy copy) =>
    switch (kind.toUpperCase()) {
      'EAR_TAG' => copy('কানট্যাগ', 'Ear tag'),
      'RFID' => copy('আরএফআইডি', 'RFID'),
      'FARM_CODE' => copy('খামার কোড', 'Farm code'),
      _ => copy('অন্য নম্বর', 'Other number'),
    };

/// Day-wise litres from the profile's `daily` logs — only MILK rows carry a
/// quantity, and the newest [days] days are charted oldest first.
List<({String label, double value})> _farmMilkPoints(
  FarmCopy copy,
  List<Map<String, dynamic>> daily, {
  required int days,
}) {
  final totals = <String, double>{};
  for (final row in daily) {
    if (FarmJson.text(row['kind']).toUpperCase() != 'MILK') continue;
    final litres = FarmJson.number(row['quantity']);
    final day = _farmDay(FarmJson.text(row['loggedOn']));
    if (litres == null || day.isEmpty) continue;
    totals[day] = (totals[day] ?? 0) + litres;
  }
  final keys = totals.keys.toList()..sort();
  final recent = keys.length > days ? keys.sublist(keys.length - days) : keys;
  return [
    for (final day in recent)
      (
        label: copy.digits(day.length > 5 ? day.substring(5) : day),
        value: totals[day]!,
      ),
  ];
}

/// One due-or-overdue care task, shared by the summary and health tabs.
class _FarmCareTaskRow extends StatelessWidget {
  const _FarmCareTaskRow({
    required this.scope,
    required this.task,
    required this.todayKey,
    this.onTap,
  });
  final FarmScope scope;
  final Map<String, dynamic> task;
  final String todayKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final state = FarmJson.text(task['state']);
    final tone = _farmStateTone(state);
    return FarmRow(
      leading: FarmIconTile(
        icon: _farmKindIcon(FarmJson.text(task['kind'])),
        tone: tone,
      ),
      title: _farmTaskTitle(task, copy),
      subtitle: _farmTaskNote(task, copy, todayKey),
      trailing: Text(
        _farmStateLabel(state, copy),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: switch (tone) {
            FarmTone.error => FarmPalette.errorInk,
            FarmTone.warn => FarmPalette.warnInk,
            _ => FarmPalette.muted,
          },
        ),
      ),
      onTap: onTap,
    );
  }
}

/// Small two-up metric card (design: AnimalWeight "বৃদ্ধি/দিন" pair).
class _FarmWeightMetric extends StatelessWidget {
  const _FarmWeightMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.note,
  });
  final IconData icon;
  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => FarmCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: FarmPalette.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  color: FarmPalette.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            height: 26 / 18,
            fontWeight: FontWeight.w700,
            color: FarmPalette.ink,
          ),
        ),
        if (note != null)
          Text(
            note!,
            style: const TextStyle(
              fontSize: 12,
              height: 16 / 12,
              color: FarmPalette.muted,
            ),
          ),
      ],
    ),
  );
}
