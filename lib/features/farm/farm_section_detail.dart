part of '../../main.dart';

/// Shared by the pages below: the herd of one section and, for the feeding
/// plan, what the server says each group and animal is fed today.
Future<Map<String, dynamic>> _farmHerdAndFeed(FarmScope scope) async {
  final herd = await scope.api.farm(scope.farmId, 'herd-status');
  var feed = const <String, dynamic>{};
  try {
    feed = await scope.api.route(
      'GET',
      '/feed/today?farmId=${Uri.encodeComponent(scope.farmId)}',
    );
  } catch (_) {
    // The ration lines are left out; the herd itself still shows.
  }
  return {'herd': herd, 'feed': feed};
}

_FarmHerdGroupDef? _farmGroupDef(String? key) {
  for (final g in _farmCattleGroups) {
    if (g.key == key) return g;
  }
  return null;
}

/// "বিস্তারিত" of the cattle farm. Without a group it shows how every group
/// stands; with a group it shows that group's animals and what each is fed.
/// All animals of the farm are one tap away on the "সব প্রাণী" page.
class FarmSectionDetailPage extends StatefulWidget {
  const FarmSectionDetailPage({required this.scope, this.group, super.key});
  final FarmScope scope;
  final String? group;

  @override
  State<FarmSectionDetailPage> createState() => _FarmSectionDetailPageState();
}

class _FarmSectionDetailPageState extends State<FarmSectionDetailPage> {
  String query = '';
  int shown = 30;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  Widget build(BuildContext context) {
    final def = _farmGroupDef(widget.group);
    return FarmScaffold(
      copy: copy,
      title: def == null
          ? copy('বিভাগের অবস্থা', 'Section status')
          : copy(def.bn, def.en),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => _farmHerdAndFeed(scope),
          isEmpty: (d) =>
              FarmJson.rows(FarmJson.map(d['herd']), 'animals').isEmpty,
          empty: FarmEmpty(
            title: copy('এখনো কোনো প্রাণী নেই', 'No animals yet'),
            body: copy(
              'প্রাণী যোগ করলে দলের অবস্থা এখানে আসবে।',
              'Add animals to see how each group stands.',
            ),
            icon: Icons.pets_outlined,
          ),
          builder: (data, reload) =>
              def == null ? _overview(data) : _group(data, def, reload),
        ),
      ],
    );
  }

  Map<String, Map<String, dynamic>> _feedGroups(Map<String, dynamic> data) => {
    for (final g in FarmJson.rows(FarmJson.map(data['feed']), 'groups'))
      FarmJson.text(g['group']): g,
  };

  // ---------------------------------------------------------- all groups

  Widget _overview(Map<String, dynamic> data) {
    final herd = FarmJson.rows(FarmJson.map(data['herd']), 'animals');
    final feed = _feedGroups(data);
    final weigh = herd
        .where((a) => FarmJson.text(a['weightStatus'], 'MISSING') != 'OK')
        .length;
    final pregnant = herd.where((a) => FarmJson.flag(a['pregnant'])).length;
    final noRation = feed.values.fold<int>(
      0,
      (sum, g) => sum + FarmJson.rows(g, 'uncovered').length,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmStatGrid(
          children: [
            FarmStat(
              label: copy('মোট প্রাণী', 'Animals'),
              value: copy.digits('${herd.length}'),
              icon: Icons.pets_outlined,
              tone: FarmTone.primary,
              onTap: () => FarmNav.open(context, scope, FarmPage.animalList),
            ),
            FarmStat(
              label: copy('ওজন যাচাই বাকি', 'Weights to check'),
              value: copy.digits('$weigh'),
              icon: Icons.scale_outlined,
              tone: weigh > 0 ? FarmTone.warn : FarmTone.primary,
              onTap: () => FarmNav.open(context, scope, FarmPage.herdWeight),
            ),
            FarmStat(
              label: copy('গাভিন', 'Pregnant'),
              value: copy.digits('$pregnant'),
              icon: Icons.favorite_border,
              tone: FarmTone.info,
              onTap: () => FarmNav.open(context, scope, FarmPage.herdBreeding),
            ),
            FarmStat(
              label: copy('রেশন বাকি', 'No ration yet'),
              value: copy.digits('$noRation'),
              icon: Icons.grass,
              tone: noRation > 0 ? FarmTone.warn : FarmTone.primary,
              onTap: () =>
                  FarmNav.open(context, scope, FarmPage.rationCoverage),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FarmSectionHead(title: copy('দলের অবস্থা', 'Group status')),
        const SizedBox(height: 8),
        for (final def in _farmCattleGroups)
          if (herd.any(
            (a) => _farmAnimalGroup(FarmJson.text(a['stage'])) == def.key,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _groupStatusCard(
                def,
                herd
                    .where(
                      (a) =>
                          _farmAnimalGroup(FarmJson.text(a['stage'])) ==
                          def.key,
                    )
                    .toList(),
                feed[def.key],
              ),
            ),
        const SizedBox(height: 4),
        FarmButton(
          label: copy('সব প্রাণী দেখুন', 'See all animals'),
          icon: Icons.format_list_bulleted,
          kind: FarmButtonKind.outline,
          onPressed: () => FarmNav.open(context, scope, FarmPage.animalList),
        ),
      ],
    );
  }

  Widget _groupStatusCard(
    _FarmHerdGroupDef def,
    List<Map<String, dynamic>> animals,
    Map<String, dynamic>? feed,
  ) {
    final weigh = animals
        .where((a) => FarmJson.text(a['weightStatus'], 'MISSING') != 'OK')
        .length;
    final pregnant = animals.where((a) => FarmJson.flag(a['pregnant'])).length;
    final saved = feed != null && FarmJson.flag(feed['saved']);
    final left = feed == null ? 0 : FarmJson.rows(feed, 'uncovered').length;
    final lines = <(String, FarmTone)>[
      (
        weigh > 0
            ? copy(
                '${copy.digits('$weigh')}টির ওজন যাচাই বাকি',
                '$weigh weights to check',
              )
            : copy('সব ওজন ঠিক আছে', 'All weights are current'),
        weigh > 0 ? FarmTone.warn : FarmTone.primary,
      ),
      if (def.key == 'DAIRY' || def.key == 'HEIFER')
        (
          copy('${copy.digits('$pregnant')}টি গাভিন', '$pregnant pregnant'),
          FarmTone.info,
        ),
      if (feed != null)
        (
          saved
              ? left > 0
                    ? copy(
                        'রেশন তৈরি, ${copy.digits('$left')}টির বাকি',
                        'Ration set, $left still missing',
                      )
                    : copy('রেশন তৈরি আছে', 'Ration is set')
              : copy('রেশন এখনো তৈরি হয়নি', 'No ration yet'),
          saved && left == 0 ? FarmTone.primary : FarmTone.warn,
        ),
    ];
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => FarmNav.open(
          context,
          scope,
          FarmPage.sectionDetail,
          group: def.key,
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: def.edge),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: def.soft,
                  shape: BoxShape.circle,
                ),
                child: const _FarmCowImage(size: 34),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${copy(def.bn, def.en)} · ${copy.digits('${animals.length}')}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: def.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final l in lines)
                          FarmChip(label: l.$1, tone: l.$2),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: FarmPalette.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- one group

  Widget _group(
    Map<String, dynamic> data,
    _FarmHerdGroupDef def,
    VoidCallback reload,
  ) {
    final herd = FarmJson.rows(FarmJson.map(data['herd']), 'animals');
    final animals = [
      for (final a in herd)
        if (_farmAnimalGroup(FarmJson.text(a['stage'])) == def.key) a,
    ];
    final feed = _feedGroups(data)[def.key];
    final rations = {
      for (final r in FarmJson.rows(feed ?? const {}, 'animals'))
        FarmJson.text(r['animalId']): r,
    };
    final missing = {
      for (final r in FarmJson.rows(feed ?? const {}, 'uncovered'))
        FarmJson.text(r['animalId']): FarmJson.text(r['messageBn']),
    };
    final needle = query.trim().toLowerCase();
    final matching = needle.isEmpty
        ? animals
        : animals.where((a) {
            final name = FarmJson.text(a['name']).toLowerCase();
            final tag = FarmJson.text(a['tagNumber']).toLowerCase();
            return name.contains(needle) || tag.contains(needle);
          }).toList();
    final weigh = animals
        .where((a) => FarmJson.text(a['weightStatus'], 'MISSING') != 'OK')
        .length;
    final saved = feed != null && FarmJson.flag(feed['saved']);
    final mix = FarmJson.rows(feed ?? const {}, 'mix');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmStatGrid(
          children: [
            FarmStat(
              label: copy('প্রাণী', 'Animals'),
              value: copy.digits('${animals.length}'),
              icon: Icons.pets_outlined,
              tone: FarmTone.primary,
            ),
            FarmStat(
              label: copy('ওজন যাচাই বাকি', 'Weights to check'),
              value: copy.digits('$weigh'),
              icon: Icons.scale_outlined,
              tone: weigh > 0 ? FarmTone.warn : FarmTone.primary,
              onTap: () => FarmNav.open(context, scope, FarmPage.herdWeight),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FarmSectionHead(title: copy('রেশন', 'Ration')),
        const SizedBox(height: 8),
        FarmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!saved)
                Text(
                  copy(
                    'এই দলের রেশন এখনো তৈরি হয়নি।',
                    "This group's ration is not set yet.",
                  ),
                  style: const TextStyle(color: FarmPalette.muted),
                )
              else ...[
                Text(
                  copy(
                    'দলের মিশ্রণ: দিনে ${copy.text(feed['mixKgPerDay'])} কেজি',
                    'Group mix: ${feed['mixKgPerDay']} kg a day',
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                const SizedBox(height: 6),
                for (final m in mix)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '${FarmJson.text(m['nameBn'])} · ${copy.text(m['sharePercent'])}% · ${copy.text(m['kgPerDay'])} ${copy('কেজি', 'kg')}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: FarmPalette.muted,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 10),
              FarmButton(
                label: saved
                    ? copy('রেশন দেখুন ও বদলান', 'See or change the ration')
                    : copy('রেশন তৈরি করুন', 'Set the ration'),
                icon: Icons.grass,
                kind: saved ? FarmButtonKind.outline : FarmButtonKind.filled,
                onPressed: () async {
                  await FarmNav.open(
                    context,
                    scope,
                    FarmPage.groupHome,
                    group: def.key,
                  );
                  reload();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FarmSectionHead(
          title:
              '${copy('এই দলের প্রাণী', 'Animals in this group')} (${copy.digits('${animals.length}')})',
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() {
            query = v;
            shown = 30;
          }),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: copy('নাম বা কানের ট্যাগ নম্বর', 'Name or ear tag'),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: FarmPalette.border),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (matching.isEmpty)
          FarmEmpty(
            title: copy('মিলছে না', 'Nothing matches'),
            icon: Icons.search_off,
          ),
        for (final a in matching.take(shown))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _animalCard(
              a,
              def,
              rations[FarmJson.text(a['id'])],
              missing[FarmJson.text(a['id'])],
              reload,
            ),
          ),
        if (matching.length > shown)
          FarmButton(
            label: copy(
              'আরও দেখান (${copy.digits('${matching.length - shown}')}টি বাকি)',
              'Show more (${matching.length - shown} left)',
            ),
            kind: FarmButtonKind.outline,
            onPressed: () => setState(() => shown += 30),
          ),
        const SizedBox(height: 8),
        FarmButton(
          label: copy('এই দলে প্রাণী যোগ করুন', 'Add animals to this group'),
          icon: Icons.add,
          kind: FarmButtonKind.outline,
          onPressed: () async {
            await FarmNav.open(
              context,
              scope,
              FarmPage.groupAddAnimals,
              group: def.key,
            );
            reload();
          },
        ),
      ],
    );
  }

  Widget _animalCard(
    Map<String, dynamic> a,
    _FarmHerdGroupDef def,
    Map<String, dynamic>? ration,
    String? missing,
    VoidCallback reload,
  ) {
    final kg = FarmJson.number(a['weightKg']);
    final tag = FarmJson.text(a['tagNumber']);
    final ok = FarmJson.text(a['weightStatus'], 'MISSING') == 'OK';
    final lines = <String>[
      if (tag.isNotEmpty) copy('ট্যাগ ${copy.digits(tag)}', 'Tag $tag'),
      if (kg != null) '${copy.digits(_farmNumber(kg))} ${copy('কেজি', 'kg')}',
      if (FarmJson.flag(a['pregnant'])) copy('গাভিন', 'Pregnant'),
    ];
    String rationLine;
    if (ration != null) {
      final rough = [
        for (final r in FarmJson.rows(ration, 'roughage'))
          '${FarmJson.text(r['nameBn'])} ${copy.text(r['kgPerDay'])} ${copy('কেজি', 'kg')}',
      ];
      rationLine = [
        '${copy('মিশ্রণ', 'Mix')} ${copy.text(ration['mixKgPerDay'])} ${copy('কেজি', 'kg')}',
        ...rough,
      ].join(' · ');
    } else {
      rationLine = (missing ?? '').isNotEmpty
          ? missing!
          : copy('রেশন তৈরি হয়নি', 'No ration yet');
    }
    return FarmCard(
      padding: const EdgeInsets.all(10),
      onTap: () async {
        await FarmNav.open(
          context,
          scope,
          FarmPage.animalProfile,
          animalId: FarmJson.text(a['id']),
        );
        reload();
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FarmAnimalAvatar(
            controller: scope.controller,
            path: FarmJson.optional(a['photoUrl']),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FarmJson.text(a['name'], copy('প্রাণী', 'Animal')),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                if (lines.isNotEmpty)
                  Text(
                    lines.join(' · '),
                    style: const TextStyle(
                      fontSize: 13,
                      color: FarmPalette.muted,
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.grass,
                      size: 15,
                      color: ration != null
                          ? FarmPalette.primary
                          : FarmPalette.warnInk,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        rationLine,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 17 / 12.5,
                          color: ration != null
                              ? FarmPalette.ink
                              : FarmPalette.warnInk,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!ok)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: FarmChip(
                      label: copy('ওজন যাচাই বাকি', 'Weight to check'),
                      tone: FarmTone.warn,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: FarmPalette.muted),
        ],
      ),
    );
  }
}

// ======================================================= breeding & pregnancy

/// Every female of the section by where she stands: pregnant, due, to be
/// checked, in heat soon. Dates come from the server (breed rules and the
/// vet-verified heat cycle); the app never works them out.
class FarmBreedingBoardPage extends StatefulWidget {
  const FarmBreedingBoardPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmBreedingBoardPage> createState() => _FarmBreedingBoardPageState();
}

class _FarmBreedingBoardPageState extends State<FarmBreedingBoardPage> {
  int tab = 0;
  String query = '';
  int shown = 30;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  static Map<String, dynamic> _br(Map<String, dynamic> a) =>
      FarmJson.map(a['breeding']);
  static bool _pregnant(Map<String, dynamic> a) => FarmJson.flag(a['pregnant']);
  static bool _check(Map<String, dynamic> a) =>
      FarmJson.flag(_br(a)['pregnancyCheckDue']);
  static bool _soon(Map<String, dynamic> a) {
    final d = FarmJson.integer(_br(a)['daysToCalving']);
    return d != null && d >= 0 && d <= 30;
  }

  static bool _heat(Map<String, dynamic> a) {
    final d = FarmJson.integer(_br(a)['daysToHeat']);
    return !_pregnant(a) && d != null && d >= -2 && d <= 3;
  }

  @override
  Widget build(BuildContext context) => FarmScaffold(
    copy: copy,
    title: copy('প্রজনন ও গর্ভ', 'Breeding & pregnancy'),
    subtitle: scope.section?.name(scope.controller.language),
    onBack: () => Navigator.of(context).pop(),
    children: [
      FarmAsync<Map<String, dynamic>>(
        copy: copy,
        load: () => scope.api.farm(scope.farmId, 'herd-status'),
        builder: (data, reload) {
          final females = [
            for (final a in FarmJson.rows(data, 'animals'))
              if (FarmJson.text(a['sex']) == 'FEMALE') a,
          ];
          if (females.isEmpty) {
            return FarmEmpty(
              title: copy(
                'এই বিভাগে স্ত্রী প্রাণী নেই',
                'No female animals in this section',
              ),
              icon: Icons.pets_outlined,
            );
          }
          bool pick(Map<String, dynamic> a) => switch (tab) {
            1 => _pregnant(a),
            2 => _check(a),
            3 => _soon(a),
            4 => _heat(a),
            5 => !_pregnant(a),
            _ => true,
          };
          final needle = query.trim().toLowerCase();
          final rows = [
            for (final a in females)
              if (pick(a) &&
                  (needle.isEmpty ||
                      FarmJson.text(a['name']).toLowerCase().contains(needle) ||
                      FarmJson.text(a['tagNumber'])
                          .toLowerCase()
                          .contains(needle)))
                a,
          ];
          String n(bool Function(Map<String, dynamic>) f) =>
              copy.digits('${females.where(f).length}');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FarmStatGrid(
                children: [
                  FarmStat(
                    label: copy('গর্ভবতী', 'Pregnant'),
                    value: n(_pregnant),
                    icon: Icons.favorite,
                    tone: FarmTone.primary,
                    onTap: () => setState(() => tab = 1),
                  ),
                  FarmStat(
                    label: copy('গর্ভ পরীক্ষা বাকি', 'Pregnancy check due'),
                    value: n(_check),
                    icon: Icons.fact_check_outlined,
                    tone: FarmTone.warn,
                    onTap: () => setState(() => tab = 2),
                  ),
                  FarmStat(
                    label: copy('প্রসব ৩০ দিনে', 'Calving in 30 days'),
                    value: n(_soon),
                    icon: Icons.child_friendly_outlined,
                    tone: FarmTone.info,
                    onTap: () => setState(() => tab = 3),
                  ),
                  FarmStat(
                    label: copy('হিট আসন্ন', 'Heat expected'),
                    value: n(_heat),
                    icon: Icons.local_fire_department_outlined,
                    tone: FarmTone.error,
                    onTap: () => setState(() => tab = 4),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FarmFilters(
                values: [
                  copy('সব', 'All'),
                  copy('গর্ভবতী', 'Pregnant'),
                  copy('পরীক্ষা বাকি', 'Check due'),
                  copy('প্রসব সন্নিকটে', 'Calving soon'),
                  copy('হিট আসন্ন', 'Heat soon'),
                  copy('গর্ভবতী নয়', 'Not pregnant'),
                ],
                index: tab,
                onChanged: (v) => setState(() {
                  tab = v;
                  shown = 30;
                }),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() {
                  query = v;
                  shown = 30;
                }),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: copy('নাম বা কানের ট্যাগ নম্বর', 'Name or ear tag'),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: FarmPalette.border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                FarmEmpty(
                  title: copy('এই তালিকায় কেউ নেই', 'Nobody in this list'),
                  icon: Icons.search_off,
                ),
              for (final a in rows.take(shown))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _row(a, reload),
                ),
              if (rows.length > shown)
                FarmButton(
                  label: copy(
                    'আরও দেখান (${copy.digits('${rows.length - shown}')}টি বাকি)',
                    'Show more (${rows.length - shown} left)',
                  ),
                  kind: FarmButtonKind.outline,
                  onPressed: () => setState(() => shown += 30),
                ),
              const SizedBox(height: 8),
              FarmNotice(
                copy(
                  'তারিখগুলো সার্ভারের খসড়া নিয়মে হিসাব করা, চিকিৎসক যাচাই বাকি। হিটের তারিখ শুধু যাচাই করা চক্র থাকলেই আসে।',
                  'Dates follow the server\'s draft rules, not yet vet-reviewed. A heat date appears only when a verified cycle exists.',
                ),
                tone: FarmTone.neutral,
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _row(Map<String, dynamic> a, VoidCallback reload) {
    final br = _br(a);
    String date(String key) => FarmJson.text(br[key]);
    final chips = <(String, FarmTone)>[
      if (_pregnant(a))
        (copy('গর্ভবতী', 'Pregnant'), FarmTone.primary)
      else
        (copy('গর্ভবতী নয়', 'Not pregnant'), FarmTone.neutral),
      if (_check(a)) (copy('গর্ভ পরীক্ষা বাকি', 'Check due'), FarmTone.warn),
      if (_soon(a)) (copy('প্রসব সন্নিকটে', 'Calving soon'), FarmTone.info),
      if (_heat(a)) (copy('হিট আসন্ন', 'Heat soon'), FarmTone.error),
      if (br['breedingAgeReached'] == true)
        (copy('প্রজননের বয়স হয়েছে', 'Old enough to breed'), FarmTone.accent),
    ];
    final lines = <String>[
      if (date('expectedCalvingDate').isNotEmpty)
        copy(
          'প্রসব আনুমানিক ${copy.date(date('expectedCalvingDate'))} (${copy.digits('${FarmJson.integer(br['daysToCalving']) ?? 0}')} দিন)',
          'Calving about ${copy.date(date('expectedCalvingDate'))}',
        ),
      if (date('dryOffDate').isNotEmpty)
        copy(
          'শুকানো ${copy.date(date('dryOffDate'))}',
          'Dry off ${copy.date(date('dryOffDate'))}',
        ),
      if (date('lastInseminationDate').isNotEmpty)
        copy(
          'শেষ এআই ${copy.date(date('lastInseminationDate'))}',
          'Last AI ${copy.date(date('lastInseminationDate'))}',
        ),
      if (date('pregnancyCheckDate').isNotEmpty && !_pregnant(a))
        copy(
          'গর্ভ পরীক্ষা ${copy.date(date('pregnancyCheckDate'))}',
          'Check on ${copy.date(date('pregnancyCheckDate'))}',
        ),
      if (date('lastHeatDate').isNotEmpty)
        copy(
          'শেষ হিট ${copy.date(date('lastHeatDate'))}',
          'Last heat ${copy.date(date('lastHeatDate'))}',
        ),
      if (date('nextHeatDate').isNotEmpty)
        copy(
          'পরবর্তী হিট ${copy.date(date('nextHeatDate'))}',
          'Next heat ${copy.date(date('nextHeatDate'))}',
        ),
    ];
    final tag = FarmJson.text(a['tagNumber']);
    return FarmCard(
      padding: const EdgeInsets.all(10),
      onTap: () async {
        await FarmNav.open(
          context,
          scope,
          FarmPage.breedingRecord,
          animalId: FarmJson.text(a['id']),
        );
        reload();
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FarmAnimalAvatar(
            controller: scope.controller,
            path: FarmJson.optional(a['photoUrl']),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    FarmJson.text(a['name'], copy('প্রাণী', 'Animal')),
                    if (tag.isNotEmpty) copy.digits(tag),
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in chips) FarmChip(label: c.$1, tone: c.$2),
                  ],
                ),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      l,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: FarmPalette.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: FarmPalette.muted),
        ],
      ),
    );
  }
}

/// One animal's breeding record: its dates and every breeding event, with the
/// buttons to record heat, insemination, pregnancy and calving. The full
/// profile is a link, not where the list sends you.
class FarmBreedingRecordPage extends StatelessWidget {
  const FarmBreedingRecordPage({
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
      title: copy('প্রজনন রেকর্ড', 'Breeding record'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final profile = await scope.api.farm(
              scope.farmId,
              'animals/$animalId/profile',
            );
            var dates = const <String, dynamic>{};
            try {
              final herd = await scope.api.farm(scope.farmId, 'herd-status');
              for (final a in FarmJson.rows(herd, 'animals')) {
                if (FarmJson.text(a['id']) == animalId) {
                  dates = FarmJson.map(a['breeding']);
                }
              }
            } catch (_) {}
            return {...profile, '_dates': dates};
          },
          builder: (data, reload) {
            final animal = FarmJson.map(data['animal']);
            final dates = FarmJson.map(data['_dates']);
            String d(String key) => FarmJson.text(dates[key]);
            final facts = <(String, String)>[
              if (d('expectedCalvingDate').isNotEmpty)
                (
                  copy('আনুমানিক প্রসব', 'Expected calving'),
                  '${copy.date(d('expectedCalvingDate'))} (${copy.digits('${FarmJson.integer(dates['daysToCalving']) ?? 0}')} ${copy('দিন', 'days')})',
                ),
              if (d('dryOffDate').isNotEmpty)
                (
                  copy('শুকানোর তারিখ', 'Dry-off date'),
                  copy.date(d('dryOffDate')),
                ),
              if (d('lastInseminationDate').isNotEmpty)
                (
                  copy('শেষ এআই', 'Last AI'),
                  copy.date(d('lastInseminationDate')),
                ),
              if (d('pregnancyCheckDate').isNotEmpty &&
                  FarmJson.text(animal['pregnant']) != 'true')
                (
                  copy('গর্ভ পরীক্ষা', 'Pregnancy check'),
                  copy.date(d('pregnancyCheckDate')),
                ),
              if (d('lastHeatDate').isNotEmpty)
                (copy('শেষ হিট', 'Last heat'), copy.date(d('lastHeatDate'))),
              if (d('nextHeatDate').isNotEmpty)
                (
                  copy('পরবর্তী হিট', 'Next heat'),
                  copy.date(d('nextHeatDate')),
                ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FarmAnimalHeader(
                  scope: scope,
                  animal: animal,
                  data: data,
                  ageMonths: FarmJson.integer(data['ageMonths']),
                ),
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FarmCard(
                    child: Column(
                      children: [
                        for (final f in facts)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    f.$1,
                                    style: const TextStyle(
                                      color: FarmPalette.muted,
                                    ),
                                  ),
                                ),
                                Text(
                                  f.$2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: FarmPalette.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _FarmProfileRepro(
                  scope: scope,
                  data: data,
                  reload: reload,
                  datesShownElsewhere: facts.isNotEmpty,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('পুরো প্রোফাইল দেখুন', 'Open the full profile'),
                  icon: Icons.badge_outlined,
                  kind: FarmButtonKind.outline,
                  onPressed: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.animalProfile,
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
