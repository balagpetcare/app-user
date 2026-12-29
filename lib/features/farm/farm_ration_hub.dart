part of '../../main.dart';

/// Ration hub (design page 2). Every figure comes from `GET /feed/farm-plan`:
/// the daily concentrate cost, how many animals a saved mix covers, and the
/// state of all five groups.
class FarmRationHubPage extends StatelessWidget {
  const FarmRationHubPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final bn = copy.bengali;
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('রেশন কেন্দ্র', 'Ration hub'),
            subtitle: copy(
              'খামারের সব খাবারের হিসাব এক জায়গায়',
              'All the farm’s feed figures in one place',
            ),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: FarmAsync<Map<String, dynamic>>(
              copy: copy,
              load: () => scope.api.route(
                'GET',
                '/feed/farm-plan?farmId=${Uri.encodeComponent(scope.farmId)}',
              ),
              builder: (data, reload) {
                final totals = FarmJson.map(data['totals']);
                final setup = FarmJson.map(data['setup']);
                final groups = FarmJson.rows(data, 'groups');
                final animals = FarmJson.integer(totals['animals']);
                final covered = FarmJson.integer(totals['coveredAnimals']);
                final uncovered = FarmJson.integer(totals['uncoveredAnimals']);
                final library = FarmJson.integer(setup['libraryCount']);
                return PdBody(
                  children: [
                    _FarmHubCostCard(
                      copy: copy,
                      cost: FarmJson.number(totals['costPerDayTk']),
                      animals: animals,
                      covered: covered,
                      uncovered: uncovered,
                      bn: bn,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _FarmHubShortcut(
                            icon: Icons.groups_rounded,
                            tone: PdTone.ok,
                            title: copy('দলের রেশন', 'Group ration'),
                            meta: copy(
                              'এক মিশ্রণে পুরো দল',
                              'One mix for the group',
                            ),
                            onTap: () => FarmNav.open(
                              context,
                              scope,
                              FarmPage.groupRations,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _FarmHubShortcut(
                            icon: Icons.pets_rounded,
                            tone: PdTone.info,
                            title: copy(
                              'একটি প্রাণীর রেশন',
                              'One animal’s ration',
                            ),
                            meta: copy(
                              'শুধু একটির জন্য',
                              'For a single animal',
                            ),
                            onTap: () => FarmNav.open(
                              context,
                              scope,
                              FarmPage.animalRation,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _FarmHubShortcut(
                            icon: Icons.fact_check_rounded,
                            tone: PdTone.warn,
                            title: copy('রেশন চেকার', 'Ration checker'),
                            meta: copy(
                              'এখনকার খাবার ঠিক আছে কি না',
                              'Is the current feed right?',
                            ),
                            onTap: () => FarmNav.open(
                              context,
                              scope,
                              FarmPage.rationChecker,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _FarmHubShortcut(
                            icon: Icons.inventory_2_rounded,
                            tone: PdTone.neutral,
                            title: copy('খাবারের ভাণ্ডার', 'Feed library'),
                            meta: library == null
                                ? copy('খাবার দেখুন', 'See the feeds')
                                : copy(
                                    '${copy.digits('$library')}টি খাবার আছে',
                                    '$library feeds',
                                  ),
                            onTap: () => FarmNav.open(
                              context,
                              scope,
                              FarmPage.feedStock,
                            ),
                          ),
                        ),
                      ],
                    ),
                    PdSectionTitle(
                      copy('৫টি দলের অবস্থা', 'The five groups'),
                      action: copy('সব দেখুন', 'See all'),
                      onAction: () =>
                          FarmNav.open(context, scope, FarmPage.groupRations),
                    ),
                    PdCard(
                      flush: true,
                      child: Column(
                        children: [
                          for (final raw in groups)
                            _FarmHubGroupRow(
                              scope: scope,
                              raw: raw,
                              last: raw == groups.last,
                              onTap: () => FarmNav.open(
                                context,
                                scope,
                                FarmPage.groupHome,
                                group: FarmJson.text(raw['group']),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmHubCostCard extends StatelessWidget {
  const _FarmHubCostCard({
    required this.copy,
    required this.cost,
    required this.animals,
    required this.covered,
    required this.uncovered,
    required this.bn,
  });
  final FarmCopy copy;
  final double? cost;
  final int? animals;
  final int? covered;
  final int? uncovered;
  final bool bn;

  @override
  Widget build(BuildContext context) {
    final total = animals ?? 0;
    final inRation = covered ?? 0;
    final share = total > 0 ? (inRation / total).clamp(0, 1).toDouble() : 0.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [PdColors.primary, PdColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy('দিনে দানাদার মিশ্রণের খরচ', 'Concentrate mix cost per day'),
            style: const TextStyle(
              fontSize: 14,
              height: 20 / 14,
              color: Color(0xE6FFFFFF),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  cost == null
                      ? copy.text(null)
                      : copy.digits(
                          '৳${pdDigits(_farmFigure(cost!), bengali: bn)}',
                        ),
                  style: const TextStyle(
                    fontSize: 30,
                    height: 42 / 30,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (animals != null)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      copy(
                        '${copy.digits('$total')}টির মধ্যে ${copy.digits('$inRation')}টি রেশনে আছে',
                        '$inRation of $total in a ration',
                      ),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 20 / 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (animals != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Stack(
                  children: [
                    Container(color: const Color(0x4DFFFFFF)),
                    FractionallySizedBox(
                      widthFactor: share,
                      child: Container(color: PdColors.accent),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              (uncovered ?? 0) > 0
                  ? copy(
                      '${copy.digits('${uncovered!}')}টি প্রাণীর রেশন এখনো ঠিক করা হয়নি',
                      '${uncovered!} animals have no ration yet',
                    )
                  : copy(
                      'সব প্রাণীর রেশন ঠিক করা আছে',
                      'Every animal has a ration',
                    ),
              style: const TextStyle(
                fontSize: 14,
                height: 20 / 14,
                color: Color(0xF2FFFFFF),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FarmHubShortcut extends StatelessWidget {
  const _FarmHubShortcut({
    required this.icon,
    required this.tone,
    required this.title,
    required this.meta,
    required this.onTap,
  });
  final IconData icon;
  final PdTone tone;
  final String title;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PdCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdIconTile(icon: icon, tone: tone),
        const SizedBox(height: 8),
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
          meta,
          style: const TextStyle(
            fontSize: 13.5,
            height: 20 / 13.5,
            color: PdColors.muted,
          ),
        ),
      ],
    ),
  );
}

class _FarmHubGroupRow extends StatelessWidget {
  const _FarmHubGroupRow({
    required this.scope,
    required this.raw,
    required this.last,
    required this.onTap,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final group = FarmJson.text(raw['group']);
    final head = FarmJson.integer(raw['headCount']) ?? 0;
    final covered = FarmJson.integer(raw['coveredAnimals']) ?? 0;
    final saved = FarmJson.flag(raw['saved']);
    final pending = (head - covered).clamp(0, head);
    final detail = head == 0
        ? copy('এই দলে প্রাণী নেই', 'No animals in this group')
        : !saved
        ? copy('মিশ্রণ বানানো হয়নি', 'No mix yet')
        : pending == 0
        ? copy(
            '${copy.digits('$covered')}টি প্রাণী রেশনে আছে',
            '$covered animals in the ration',
          )
        : copy(
            '${copy.digits('$covered')}টি খাচ্ছে, ${copy.digits('$pending')}টির তথ্য বাকি',
            '$covered eating, $pending need details',
          );
    final (icon, tone) = _farmGroupStyle(group);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: PdColors.rowLine)),
        ),
        child: Row(
          children: [
            PdIconTile(icon: icon, tone: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _farmGroupLabel(group, copy),
                        style: const TextStyle(
                          fontSize: 16,
                          height: 23 / 16,
                          fontWeight: FontWeight.w700,
                          color: PdColors.ink,
                        ),
                      ),
                      if (head > 0)
                        Text(
                          copy('${copy.digits('$head')}টি', '$head'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: PdColors.muted,
                          ),
                        ),
                    ],
                  ),
                  Text(
                    detail,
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
            PdStatusChip(
              saved && covered > 0
                  ? copy('চলছে', 'Running')
                  : copy('বাকি', 'Pending'),
              tone: saved && covered > 0 ? PdTone.ok : PdTone.warn,
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: PdColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

(IconData, PdTone) _farmGroupStyle(String group) => switch (group) {
  'CALF' => (Icons.child_care_rounded, PdTone.info),
  'HEIFER' => (Icons.female_rounded, PdTone.ok),
  'GROWING' => (Icons.trending_up_rounded, PdTone.ok),
  'FATTENING' => (Icons.scale_rounded, PdTone.warn),
  'DAIRY' => (Icons.water_drop_rounded, PdTone.info),
  _ => (Icons.groups_rounded, PdTone.neutral),
};
