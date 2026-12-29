part of '../../main.dart';

/// Everything a farm screen needs: the account's farm, its role, the API
/// gateway and the active section filter.
class FarmScope {
  FarmScope({
    required this.controller,
    required this.api,
    required this.site,
    this.section,
    this.onSignOut,
  });

  final AppController controller;
  final FarmDataSource api;

  /// Replaced after a section is added, so every page sharing this scope sees it.
  FarmSite site;
  FarmSectionInfo? section;
  final VoidCallback? onSignOut;

  FarmCopy get copy => FarmCopy(controller.language);

  /// Every `/farm-ops/farms/:id/*` route wants a **section** (Farm) id, never
  /// the `FarmSite` id. With "all sections" selected we still send the first
  /// section, because the per-section routes have no all-sections form; the
  /// summed numbers come from `GET /site/overview` instead.
  String get farmId =>
      section?.id ??
      (site.activeSections.isNotEmpty ? site.activeSections.first.id : '');
  bool get hasSections => site.activeSections.isNotEmpty;

  /// A member can hold a different role in each farm, so the section's own
  /// role wins over the account's.
  String get role =>
      FarmJson.text(section?.raw['role'], site.role).toUpperCase();
  bool get isOwner => role == 'OWNER';
  bool get isManager => role == 'MANAGER' || role == 'SITE_MANAGER';
  bool get financeVisible => isOwner || isManager;

  /// Count on the bell, set by the farm home when its figures arrive.
  final ValueNotifier<int> alertCount = ValueNotifier(0);

  FarmScope withSection(FarmSectionInfo value) => FarmScope(
    controller: controller,
    api: api,
    site: site,
    section: value,
    onSignOut: onSignOut,
  );

  /// Path prefix that keeps the active section filter for farm-wide pages.
  Map<String, String> get sectionQuery =>
      section == null ? const {} : {'section': section!.id};
}

enum FarmPage {
  home,
  sections,
  registration,
  animalList,
  animalProfile,
  animalTimeline,
  animalMilk,
  animalLifeEnd,
  weightEntry,
  dailyUpdate,
  ledger,
  feeding,
  health,
  members,
  approvals,
  sheds,
  tasks,
  dayClose,
  sectionMilk,
  payroll,
  reports,
  farmSettings,
  animalRation,
  shoppingList,
  sectionFormula,
  feedStock,
  rationCoverage,
  dewormPlan,
  dewormBuy,
  recordDeworm,
  vaccinePlan,
  recordVaccine,
  newAnimalCare,
  groupDose,
  addAnimal,
  addAnimalBulk,
  archive,
  alerts,
  herdWeight,
  herdBreeding,
  animalBreeding,
  rationHub,
  groupRations,
  groupHome,
  groupMixCreate,
  groupMixDetail,
  groupAddAnimals,
  rationChecker,
  groupCheck,
  milkCalves,
  feedLibrary,
  customFeed,
  eggEntry,
  deathEntry,
  sectionDetail,
  vaccines,
  deworming,
  breedingRecord,
}

class FarmNav {
  const FarmNav._();

  static Future<void> open(
    BuildContext context,
    FarmScope scope,
    FarmPage page, {
    String? animalId,
    String? title,
    String? group,
  }) async {
    var target = scope;
    if (scope.section == null &&
        scope.site.activeSections.length > 1 &&
        _farmNeedsSection(page)) {
      // Only sections the page makes sense for are offered (no milk for a
      // layer flock); when a single one is left there is nothing to ask.
      final fitting = scope.site.activeSections
          .where((s) => _farmPageFits(page, s))
          .toList();
      final picked = fitting.length == 1
          ? fitting.first
          : await _farmPickSection(
              context,
              scope,
              sections: fitting.isEmpty ? null : fitting,
            );
      if (picked == null || !context.mounted) return;
      target = scope.withSection(picked);
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FarmPageHost(
          scope: target,
          page: page,
          animalId: animalId,
          title: title,
          group: group,
        ),
      ),
    );
  }

  static Widget build(
    FarmScope scope,
    FarmPage page,
    String? animalId, {
    String? group,
  }) => switch (page) {
    FarmPage.home => FarmHomeShell(scope: scope),
    FarmPage.sections => FarmSectionsPage(scope: scope),
    FarmPage.registration => FarmRegistrationWizard(scope: scope),
    FarmPage.animalList => FarmAnimalListPage(scope: scope),
    FarmPage.animalProfile => FarmAnimalProfilePage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.animalTimeline => FarmAnimalTimelinePage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.animalMilk => FarmAnimalMilkPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.animalLifeEnd => FarmAnimalLifeEndPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.weightEntry => FarmWeightEntryPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.dailyUpdate => FarmDailyUpdatePage(scope: scope),
    FarmPage.ledger => FarmLedgerPage(scope: scope),
    FarmPage.feeding => FarmFeedingPage(scope: scope),
    FarmPage.health => FarmHealthPage(scope: scope),
    FarmPage.members => FarmMembersPage(scope: scope),
    FarmPage.approvals => FarmApprovalsPage(scope: scope),
    FarmPage.sheds => FarmShedsPage(scope: scope),
    FarmPage.tasks => FarmTasksPage(scope: scope),
    FarmPage.dayClose => FarmDayClosePage(scope: scope),
    FarmPage.sectionMilk => FarmSectionMilkPage(scope: scope),
    FarmPage.payroll => FarmPayrollPage(scope: scope),
    FarmPage.reports => FarmReportsPage(scope: scope),
    FarmPage.farmSettings => FarmSettingsPage(scope: scope),
    FarmPage.archive => FarmArchivePage(scope: scope),
    FarmPage.animalRation => FarmAnimalRationPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.shoppingList => FarmShoppingListPage(scope: scope),
    FarmPage.sectionFormula => FarmSectionFormulaPage(scope: scope),
    FarmPage.feedStock => FarmFeedStockPage(scope: scope),
    FarmPage.rationCoverage => FarmRationCoveragePage(scope: scope),
    FarmPage.dewormPlan => FarmDewormPlanPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.dewormBuy => FarmDewormBuyPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.recordDeworm => FarmRecordDewormPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.vaccinePlan => FarmVaccinePlanPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.recordVaccine => FarmRecordVaccinePage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.newAnimalCare => FarmNewAnimalCarePage(
      scope: scope,
      animalId: animalId ?? '',
    ),
    FarmPage.groupDose => FarmGroupDosePage(scope: scope),
    FarmPage.addAnimal => FarmAddAnimalWizard(scope: scope),
    FarmPage.addAnimalBulk => FarmAddAnimalBulkPage(scope: scope),
    FarmPage.alerts => FarmAlertsPage(scope: scope),
    FarmPage.herdWeight => FarmHerdFocusPage(
      scope: scope,
      focus: FarmHerdFocus.weight,
    ),
    FarmPage.herdBreeding => FarmBreedingBoardPage(scope: scope),
    FarmPage.animalBreeding => FarmAnimalProfilePage(
      scope: scope,
      animalId: animalId ?? '',
      initialTab: 'breeding',
    ),
    FarmPage.rationHub => FarmRationHubPage(scope: scope),
    FarmPage.groupRations => FarmGroupRationListPage(scope: scope),
    FarmPage.groupHome => FarmGroupHomePage(
      scope: scope,
      group: group ?? 'FATTENING',
    ),
    FarmPage.groupMixCreate => FarmGroupMixCreatePage(
      scope: scope,
      group: group ?? 'FATTENING',
    ),
    FarmPage.groupMixDetail => FarmGroupMixDetailPage(
      scope: scope,
      group: group ?? 'FATTENING',
    ),
    FarmPage.groupAddAnimals => FarmGroupAddAnimalsPage(
      scope: scope,
      group: group ?? 'FATTENING',
    ),
    FarmPage.rationChecker => FarmRationCheckerPage(
      scope: scope,
      animalId: animalId,
    ),
    FarmPage.groupCheck => FarmGroupCheckPage(
      scope: scope,
      group: group ?? 'FATTENING',
    ),
    FarmPage.milkCalves => FarmMilkCalvesPage(scope: scope),
    FarmPage.feedLibrary => FarmFeedLibraryPage(scope: scope),
    FarmPage.customFeed => FarmCustomFeedPage(scope: scope),
    FarmPage.eggEntry => FarmCountEntryPage(scope: scope, kind: 'EGG'),
    FarmPage.deathEntry => FarmCountEntryPage(scope: scope, kind: 'DEATH'),
    // Groups exist only in the cattle farm; other sections keep their list.
    FarmPage.sectionDetail =>
      scope.section != null && !scope.section!.isCattle
          ? FarmAnimalListPage(scope: scope, initialGroup: group)
          : FarmSectionDetailPage(scope: scope, group: group),
    FarmPage.vaccines => FarmHealthPage(scope: scope, only: 1),
    FarmPage.deworming => FarmHealthPage(scope: scope, only: 2),
    FarmPage.breedingRecord => FarmBreedingRecordPage(
      scope: scope,
      animalId: animalId ?? '',
    ),
  };
}

/// Hosts a single farm page so every page shares the same entry contract.
class FarmPageHost extends StatelessWidget {
  const FarmPageHost({
    required this.scope,
    required this.page,
    this.animalId,
    this.title,
    this.group,
    super.key,
  });
  final FarmScope scope;
  final FarmPage page;
  final String? animalId;
  final String? title;
  final String? group;

  @override
  Widget build(BuildContext context) =>
      FarmNav.build(scope, page, animalId, group: group);
}

// ---------------------------------------------------------------- farm shell

class FarmHomeShell extends StatefulWidget {
  const FarmHomeShell({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmHomeShell> createState() => _FarmHomeShellState();
}

class _FarmHomeShellState extends State<FarmHomeShell> {
  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;
  int revision = 0;

  void reload() => setState(() => revision++);

  Future<void> openMenu() => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: copy('মেনু বন্ধ করুন', 'Close menu'),
    barrierColor: const Color(0x8517211D),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, _, _) => Align(
      alignment: Alignment.centerLeft,
      child: FarmDrawerPanel(
        scope: scope,
        onOpen: (page) async {
          Navigator.of(context).pop();
          if (page == FarmPage.home) return;
          await FarmNav.open(context, scope, page);
          if (mounted) reload();
        },
        onPickSection: () async {
          Navigator.of(context).pop();
          final picked = await _farmPickSection(context, scope);
          if (picked == null || !mounted) return;
          scope.section = picked;
          reload();
        },
      ),
    ),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(-1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
      child: child,
    ),
  );

  Future<void> openPanel() => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: copy('বন্ধ করুন', 'Close'),
    barrierColor: const Color(0x8517211D),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, _, _) => Align(
      alignment: Alignment.centerRight,
      child: FarmRightPanel(scope: scope, onChanged: reload),
    ),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Material(
      color: FarmPalette.bg,
      child: Column(
        children: [
          FarmHomeHeader(
            copy: copy,
            title: copy('আমার খামার', 'My farm'),
            onMenu: openMenu,
            onAlerts: openPanel,
            alerts: _FarmAlertBadge(scope: scope, copy: copy),
          ),
          Expanded(
            child: FarmHomePage(
              key: ValueKey(revision),
              scope: scope,
              onMenu: openMenu,
              onPanel: openPanel,
            ),
          ),
        ],
      ),
    );
  }
}

class FarmHomeHeader extends StatelessWidget {
  const FarmHomeHeader({
    required this.copy,
    required this.title,
    this.onMenu,
    this.onAlerts,
    this.alerts,
    super.key,
  });
  final FarmCopy copy;
  final String title;
  final VoidCallback? onMenu;
  final VoidCallback? onAlerts;
  final Widget? alerts;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: FarmPalette.border)),
    ),
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                onPressed: onMenu,
                tooltip: copy('মেনু', 'Menu'),
                icon: const Icon(Icons.menu, size: 24, color: FarmPalette.ink),
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  height: 26 / 18,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
            ),
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    onPressed: onAlerts,
                    tooltip: copy('সতর্কতা', 'Alerts'),
                    icon: const Icon(
                      Icons.notifications_none,
                      size: 24,
                      color: FarmPalette.ink,
                    ),
                  ),
                  if (alerts != null)
                    Positioned(top: 6, right: 4, child: alerts!),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// --------------------------------------------------------------- farm tab host

/// Entry point used by the app's farm tab: resolves the account's farm, then
/// hands over to [FarmHomeShell]. Without a farm it offers the setup wizard.
///
/// Five outcomes, in this order:
/// 1. `/site` with sections → that farm's home, single section auto-selected.
/// 2. `/site` without sections → home, which asks for the first section.
/// 3. no `/site` but a membership in `/farm-ops/my-farms` → that farm, that role.
/// 4. neither → "start your farm" wizard.
/// 5. any API failure → [FarmAsync] renders the retry view. A failure is never
///    read as "no farm", because both calls must succeed before we decide.
class FarmTab extends StatelessWidget {
  const FarmTab({required this.controller, this.api, super.key});
  final AppController controller;
  final FarmDataSource? api;

  /// Resolves the account's farm from both endpoints at once. Throws on API
  /// failure so the caller shows an error instead of an empty farm.
  static Future<({FarmSite site, FarmSectionInfo? section})> resolve(
    FarmDataSource source,
  ) async {
    final List<Map<String, dynamic>> results;
    results = await Future.wait([source.site(), source.myFarms()]);
    final payload = results[0];
    // The summed numbers come from the server too. A failed overview must not
    // turn "has a farm" into "no farm", so it degrades to empty totals.
    final overview = await source
        .route('GET', '/site/overview')
        .catchError((Object _) => <String, dynamic>{});

    final owned = FarmJson.map(payload['site']);
    if (owned.isNotEmpty) {
      final site = FarmSite.account(payload, role: 'OWNER', overview: overview);
      final sections = site.activeSections;
      return (
        site: site,
        section: sections.length == 1 ? sections.first : null,
      );
    }

    final memberships = FarmJson.rows(results[1], 'farms');
    final rows = [
      for (final raw in memberships)
        if (FarmJson.text(raw['farmId']).isNotEmpty)
          <String, dynamic>{
            'id': FarmJson.text(raw['farmId']),
            'name': FarmJson.text(raw['farmName']),
            'type': 'OTHER',
            'role': FarmJson.text(raw['role'], 'WORKER'),
          },
    ];
    if (rows.isNotEmpty) {
      final first = rows.first;
      final name = FarmJson.text(first['name']);
      final totals = FarmJson.map(overview['totals']);
      return (
        site: FarmSite({
          ...first,
          'name': name.isEmpty ? overview['farmName'] : name,
          'sections': rows,
          'animalCount': totals['animals'],
          'memberCount': totals['members'],
        }, role: first['role'] as String),
        section: FarmSectionInfo(first),
      );
    }

    return (site: FarmSite(const {}), section: null);
  }

  @override
  Widget build(BuildContext context) {
    final copy = FarmCopy(controller.language);
    if (controller.user == null) {
      return ColoredBox(
        color: FarmPalette.bg,
        child: FarmBody(
          children: [
            FarmEmpty(
              title: copy('খামার দেখতে লগইন করুন', 'Sign in to see your farm'),
              body: copy(
                'অ্যাকাউন্টে ঢুকলে আপনার খামার, প্রাণী ও সূচি এখানে দেখা যাবে।',
                'Once signed in, your farm, animals and schedule appear here.',
              ),
              icon: Icons.lock_outline,
            ),
          ],
        ),
      );
    }
    final source = api ?? LiveFarmDataSource(controller.authApi);
    return ColoredBox(
      color: FarmPalette.bg,
      child: FarmAsync<({FarmSite site, FarmSectionInfo? section})>(
        copy: copy,
        load: () => resolve(source),
        builder: (resolved, reload) {
          final site = resolved.site;
          if (site.id.isEmpty) {
            final scope = FarmScope(
              controller: controller,
              api: source,
              site: site,
            );
            return FarmBody(
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy('খামার চালু করুন', 'Start your farm'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        copy(
                          '৫টি ছোট ধাপে খামার সাজান। প্রাণী, খাবার, স্বাস্থ্য ও হিসাব সব এক জায়গায় থাকবে।',
                          'Five short steps to set up the farm: animals, feed, health and accounts in one place.',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FarmButton(
                        label: copy('শুরু করুন', 'Start'),
                        icon: Icons.arrow_forward,
                        onPressed: () async {
                          await FarmNav.open(
                            context,
                            scope,
                            FarmPage.registration,
                          );
                          reload();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );
          }
          return FarmHomeShell(
            key: ValueKey(site.id),
            scope: FarmScope(
              controller: controller,
              api: source,
              site: site,
              section: resolved.section,
            ),
          );
        },
      ),
    );
  }
}

// --------------------------------------------------------------- home board

class FarmHomePage extends StatelessWidget {
  const FarmHomePage({
    required this.scope,
    required this.onMenu,
    required this.onPanel,
    super.key,
  });
  final FarmScope scope;
  final VoidCallback onMenu;
  final VoidCallback onPanel;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return ColoredBox(
      color: FarmPalette.bg,
      child: FarmAsync<Map<String, dynamic>>(
        copy: copy,
        load: () async {
          final data = await scope.api.route('GET', '/site/overview');
          scope.alertCount.value = _farmAlertRows(scope, data).length;
          return data;
        },
        builder: (data, reload) => RefreshIndicator(
          color: FarmPalette.primary,
          onRefresh: () async => reload(),
          child: FarmHomeContent(
            scope: scope,
            data: data,
            onMenu: onMenu,
            onPanel: onPanel,
            reload: reload,
          ),
        ),
      ),
    );
  }
}

class FarmHomeContent extends StatelessWidget {
  const FarmHomeContent({
    required this.scope,
    required this.data,
    required this.onMenu,
    required this.onPanel,
    required this.reload,
    super.key,
  });
  final FarmScope scope;
  final Map<String, dynamic> data;
  final VoidCallback onMenu;
  final VoidCallback onPanel;
  final VoidCallback reload;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final alerts = _farmAlertRows(scope, data);
    final shown = scope.section == null
        ? scope.site.activeSections
        : [scope.section!];
    final rows = FarmJson.rows(data, 'sections');

    void open(FarmPage page, {String? animalId}) =>
        FarmNav.open(context, scope, page, animalId: animalId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _FarmHeroCard(scope: scope),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          FarmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy('প্রথম বিভাগ যোগ করুন', 'Add your first section'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  copy(
                    'খামার তৈরি হয়েছে। এখন কোন ধরনের খামার সেটিংস থেকে বেছে নিন।',
                    'Your farm exists. Pick what kind of section it holds from settings.',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    color: FarmPalette.muted,
                  ),
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('বিভাগ যোগ করুন', 'Add a section'),
                  icon: Icons.add,
                  onPressed: () => open(FarmPage.farmSettings),
                ),
              ],
            ),
          )
        else ...[
          if (alerts.isNotEmpty) ...[
            _FarmAttentionPanel(
              scope: scope,
              alerts: alerts,
              onAll: () => open(FarmPage.alerts),
            ),
            const SizedBox(height: 16),
          ],
          ..._farmQuickSections(scope, shown, open),
          const SizedBox(height: 16),
          for (final section in shown) ...[
            _FarmSectionBlock(
              scope: scope,
              section: section,
              row:
                  rows
                      .where((r) => FarmJson.text(r['farmId']) == section.id)
                      .firstOrNull ??
                  const {},
            ),
            const SizedBox(height: 16),
          ],
        ],
      ],
    );
  }
}

/// Colours of one section card, so a dairy, a fattening and a layer section
/// never look alike.
class _FarmSectionTheme {
  const _FarmSectionTheme(this.ink, this.soft, this.edge, this.icon);
  final Color ink;
  final Color soft;
  final Color edge;
  final IconData icon;
}

_FarmSectionTheme _farmSectionTheme(FarmSectionInfo section) {
  final sub = section.subtype;
  if (sub.contains('DAIRY') ||
      (section.isCattle && !sub.contains('FATTENING'))) {
    return const _FarmSectionTheme(
      Color(0xFF245B9E),
      Color(0xFFE3EEFB),
      Color(0xFFB9D2F0),
      Icons.water_drop_outlined,
    );
  }
  if (sub.contains('FATTENING')) {
    return const _FarmSectionTheme(
      Color(0xFF8A5A00),
      Color(0xFFFFF0D0),
      Color(0xFFF2D58F),
      Icons.fitness_center_outlined,
    );
  }
  if (sub.contains('LAYER')) {
    return const _FarmSectionTheme(
      Color(0xFFB4452A),
      Color(0xFFFDE6DD),
      Color(0xFFF2B9A8),
      Icons.egg_outlined,
    );
  }
  if (section.type == 'POULTRY' || section.type == 'CHICKEN') {
    return const _FarmSectionTheme(
      Color(0xFF6B3FA0),
      Color(0xFFEFE6FA),
      Color(0xFFD2BCEE),
      Icons.flutter_dash,
    );
  }
  if (section.type == 'GOAT' || section.type == 'SHEEP') {
    return const _FarmSectionTheme(
      Color(0xFF0B6B57),
      Color(0xFFDFF3EA),
      Color(0xFFABD9C6),
      Icons.pets_outlined,
    );
  }
  return const _FarmSectionTheme(
    Color(0xFF4A5953),
    Color(0xFFEDF1EF),
    Color(0xFFD3DBD7),
    Icons.grid_view_outlined,
  );
}

/// One figure with its icon on the left: tinted by its own tone, so the tiles
/// of a card are not all the same colour.
/// Herd groups of one cattle section, counted from each animal's own stage
/// (a section is the whole cattle farm; dairy, calves, fattening are groups).
List<(String, int)> _farmHerdGroups(
  List<Map<String, dynamic>> animals,
  FarmCopy copy,
) {
  const groups = <(String, String, List<String>)>[
    ('দুধেল ও গাভিন', 'Milking & dry', ['DAIRY_MILKING', 'DRY', 'CLOSE_UP']),
    ('বকনা', 'Heifers', ['HEIFER']),
    ('বাছুর', 'Calves', ['CALF']),
    ('মোটাতাজা', 'Fattening', ['FATTENING']),
    ('বাড়ন্ত', 'Growing', ['GROWING']),
    ('ষাঁড়', 'Bulls', ['BREEDING_BULL']),
  ];
  return [
    for (final g in groups)
      if (animals.any((a) => g.$3.contains(FarmJson.text(a['stage']))))
        (
          copy(g.$1, g.$2),
          animals.where((a) => g.$3.contains(FarmJson.text(a['stage']))).length,
        ),
  ];
}

class _FarmMiniStat extends StatelessWidget {
  const _FarmMiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
    this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final FarmTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = FarmChip.colors(tone);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: fg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        height: 24 / 20,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 16 / 12,
                        fontWeight: FontWeight.w500,
                        color: FarmPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmMiniGrid extends StatelessWidget {
  const _FarmMiniGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: children[i]),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// The part of the farm home that belongs to one section: its own figures and
/// its own quick jobs, in a card coloured for that kind of section. Nothing
/// from another kind of section shows up here.
class _FarmSectionBlock extends StatefulWidget {
  const _FarmSectionBlock({
    required this.scope,
    required this.section,
    required this.row,
  });
  final FarmScope scope;
  final FarmSectionInfo section;
  final Map<String, dynamic> row;

  @override
  State<_FarmSectionBlock> createState() => _FarmSectionBlockState();
}

class _FarmSectionBlockState extends State<_FarmSectionBlock> {
  late final Future<Map<String, dynamic>> extra = _load();

  /// Herd weights for cattle, today's flock counts for birds. A failure only
  /// hides those figures; the rest of the card still shows.
  Future<Map<String, dynamic>> _load() async {
    final jobs = farmQuickFor(widget.section);
    try {
      if (widget.section.isCattle) {
        return await widget.scope.api.farm(widget.section.id, 'herd-status');
      }
      if (jobs.contains(FarmQuick.eggs) || jobs.contains(FarmQuick.deaths)) {
        final day = await widget.scope.api.farm(widget.section.id, 'daily');
        return FarmJson.map(day['summary']);
      }
    } catch (_) {}
    return const {};
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope.withSection(widget.section);
    final copy = scope.copy;
    final section = widget.section;
    final row = widget.row;
    final theme = _farmSectionTheme(section);
    final jobs = farmQuickFor(section);
    void open(FarmPage page, {String? animalId}) =>
        FarmNav.open(context, scope, page, animalId: animalId);
    final care = FarmJson.map(row['care']);
    final careDue =
        (FarmJson.integer(care['late']) ?? 0) +
        (FarmJson.integer(care['due']) ?? 0);
    final animals = FarmJson.integer(row['animals']) ?? section.animalCount;
    final flock =
        jobs.contains(FarmQuick.eggs) || jobs.contains(FarmQuick.deaths);
    final kind = _farmSectionKind(section, copy);
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.edge, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: theme.soft,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: section.isCattle
                      ? const Padding(
                          padding: EdgeInsets.all(5),
                          child: _FarmCowImage(size: 34),
                        )
                      : Icon(theme.icon, size: 24, color: theme.ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.name(scope.controller.language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          height: 24 / 18,
                          fontWeight: FontWeight.w700,
                          color: theme.ink,
                        ),
                      ),
                      if (kind != null)
                        Text(
                          kind,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 16 / 12,
                            color: FarmPalette.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!flock)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      copy(
                        '${copy.digits('$animals')}টি প্রাণী',
                        '$animals animals',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: FutureBuilder<Map<String, dynamic>>(
              future: extra,
              builder: (context, snapshot) {
                final more = snapshot.data ?? const <String, dynamic>{};
                final weightsDue = [
                  for (final a in FarmJson.rows(more, 'animals'))
                    if (FarmJson.text(a['weightStatus'], 'MISSING') != 'OK') a,
                ].length;
                final groups = section.isCattle
                    ? _farmHerdGroups(FarmJson.rows(more, 'animals'), copy)
                    : [
                        for (final f in FarmJson.rows(row, 'flocks'))
                          (
                            FarmJson.text(f['groupNameBn']),
                            FarmJson.integer(f['quantity']) ?? 0,
                          ),
                      ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (groups.isNotEmpty && !section.isCattle)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final g in groups)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.soft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${g.$1} ${copy.digits('${g.$2}')}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: theme.ink,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    _FarmMiniGrid(
                      children: [
                        if (jobs.contains(FarmQuick.milk))
                          _FarmMiniStat(
                            label: copy('আজ দুধ (লিটার)', 'Milk today (L)'),
                            value: copy.text(row['milkTodayL'] ?? 0),
                            icon: Icons.water_drop_outlined,
                            tone: FarmTone.info,
                            onTap: () => open(FarmPage.sectionMilk),
                          ),
                        if (jobs.contains(FarmQuick.weight) && section.isCattle)
                          _FarmMiniStat(
                            label: copy('ওজন যাচাই বাকি', 'Weights to verify'),
                            value: snapshot.hasData
                                ? copy.digits('$weightsDue')
                                : '—',
                            icon: Icons.scale_outlined,
                            tone: weightsDue > 0
                                ? FarmTone.warn
                                : FarmTone.primary,
                            onTap: () => open(FarmPage.herdWeight),
                          ),
                        if (jobs.contains(FarmQuick.eggs))
                          _FarmMiniStat(
                            label: copy('আজ ডিম', 'Eggs today'),
                            value: snapshot.hasData
                                ? copy.text(more['eggCount'] ?? 0)
                                : '—',
                            icon: Icons.egg_outlined,
                            tone: FarmTone.accent,
                            onTap: () => open(FarmPage.eggEntry),
                          ),
                        if (jobs.contains(FarmQuick.deaths))
                          _FarmMiniStat(
                            label: copy('আজ মৃত্যু', 'Deaths today'),
                            value: snapshot.hasData
                                ? copy.text(more['deathCount'] ?? 0)
                                : '—',
                            icon: Icons.remove_circle_outline,
                            tone: FarmTone.error,
                            onTap: () => open(FarmPage.deathEntry),
                          ),
                        if (!flock)
                          _FarmMiniStat(
                            label: copy('মোট প্রাণী', 'Animals'),
                            value: copy.digits('$animals'),
                            icon: Icons.pets_outlined,
                            tone: FarmTone.primary,
                            onTap: () => open(FarmPage.animalList),
                          ),
                        _FarmMiniStat(
                          label: copy('টিকা ও কৃমি বাকি', 'Care due'),
                          value: copy.digits('$careDue'),
                          icon: Icons.vaccines_outlined,
                          tone: careDue > 0 ? FarmTone.error : FarmTone.primary,
                          onTap: () => open(FarmPage.health),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            child: _FarmQuickActions(
              scope: scope,
              jobs: jobs.where((j) => !_farmCommonJobs.contains(j)).toList()
                ..sort((a, b) => a.index.compareTo(b.index)),
              onOpen: open,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                if (!flock) ...[
                  Expanded(
                    child: _FarmSoftButton(
                      label: copy('সব প্রাণী', 'All animals'),
                      icon: Icons.format_list_bulleted,
                      ink: theme.ink,
                      soft: theme.soft,
                      onTap: () => open(FarmPage.animalList),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: _FarmSoftButton(
                    label: copy('বিস্তারিত', 'Details'),
                    icon: Icons.arrow_forward,
                    ink: theme.ink,
                    soft: theme.soft,
                    onTap: () => open(FarmPage.sectionDetail),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!section.isCattle) return card;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.soft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: theme.edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card,
          FutureBuilder<Map<String, dynamic>>(
            future: extra,
            builder: (context, snapshot) {
              final herd = FarmJson.rows(snapshot.data ?? const {}, 'animals');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final g in _farmCattleGroups)
                    if (herd.any(
                      (a) =>
                          _farmAnimalGroup(FarmJson.text(a['stage'])) == g.key,
                    ))
                      _FarmHerdGroupCard(
                        scope: scope,
                        def: g,
                        summary: _farmGroupSummary(
                          g.key,
                          herd.where(
                            (a) =>
                                _farmAnimalGroup(FarmJson.text(a['stage'])) ==
                                g.key,
                          ),
                          row,
                          copy,
                        ),
                        count: herd
                            .where(
                              (a) =>
                                  _farmAnimalGroup(FarmJson.text(a['stage'])) ==
                                  g.key,
                            )
                            .length,
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One line under a group's name: what needs attention in that group.
String _farmGroupSummary(
  String key,
  Iterable<Map<String, dynamic>> animals,
  Map<String, dynamic> row,
  FarmCopy copy,
) {
  final weigh = animals
      .where((a) => FarmJson.text(a['weightStatus'], 'MISSING') != 'OK')
      .length;
  final pregnant = animals.where((a) => FarmJson.flag(a['pregnant'])).length;
  Map<String, dynamic> br(Map<String, dynamic> a) =>
      FarmJson.map(a['breeding']);
  final checks = animals
      .where((a) => FarmJson.flag(br(a)['pregnancyCheckDue']))
      .length;
  final soon = animals.where((a) {
    final d = FarmJson.integer(br(a)['daysToCalving']);
    return d != null && d >= 0 && d <= 30;
  }).length;
  final ready = animals
      .where((a) => br(a)['breedingAgeReached'] == true)
      .length;
  final parts = <String>[
    if ((key == 'DAIRY' || key == 'HEIFER') && pregnant > 0)
      copy('${copy.digits('$pregnant')}টি গাভিন', '$pregnant pregnant'),
    if (key == 'DAIRY')
      copy(
        'আজ ${copy.text(row['milkTodayL'] ?? 0)} লিটার',
        '${row['milkTodayL'] ?? 0} L today',
      ),
    if (key == 'DAIRY' && checks > 0)
      copy(
        '${copy.digits('$checks')}টি গর্ভ পরীক্ষা বাকি',
        '$checks pregnancy checks due',
      ),
    if (key == 'DAIRY' && soon > 0)
      copy(
        '${copy.digits('$soon')}টির প্রসব ৩০ দিনের মধ্যে',
        '$soon calving within 30 days',
      ),
    if (key == 'HEIFER' && ready > 0)
      copy(
        '${copy.digits('$ready')}টি প্রজননের বয়সে',
        '$ready old enough to breed',
      ),
    if (weigh > 0)
      copy('${copy.digits('$weigh')}টির ওজন যাচাই বাকি', '$weigh to weigh'),
  ];
  return parts.join(' · ');
}

class _FarmHerdGroupDef {
  const _FarmHerdGroupDef(
    this.key,
    this.bn,
    this.en,
    this.ink,
    this.soft,
    this.edge,
    this.icon,
    this.jobs,
  );
  final String key;
  final String bn;
  final String en;
  final Color ink;
  final Color soft;
  final Color edge;
  final IconData icon;
  final List<(String, String, IconData, FarmPage)> jobs;
}

const _farmCattleGroups = <_FarmHerdGroupDef>[
  _FarmHerdGroupDef(
    'DAIRY',
    'দুধেল ও গাভিন',
    'Milking & dry',
    Color(0xFF0F6E6E),
    Color(0xFFDDF2F0),
    Color(0xFFA9D8D3),
    Icons.water_drop_outlined,
    [
      ('দুধ লিখুন', 'Milk', Icons.water_drop_outlined, FarmPage.sectionMilk),
      (
        'প্রজনন ও গর্ভ',
        'Breeding',
        Icons.favorite_border,
        FarmPage.herdBreeding,
      ),
      ('রেশন', 'Ration', Icons.grass, FarmPage.groupHome),
      ('টিকা', 'Vaccine', Icons.vaccines_outlined, FarmPage.vaccines),
      ('কৃমিনাশক', 'Deworm', Icons.medication_outlined, FarmPage.deworming),
    ],
  ),
  _FarmHerdGroupDef(
    'HEIFER',
    'বকনা',
    'Heifers',
    Color(0xFFB0356B),
    Color(0xFFFBE4EE),
    Color(0xFFEFB5CD),
    Icons.favorite_border,
    [
      ('প্রজনন', 'Breeding', Icons.favorite_border, FarmPage.herdBreeding),
      ('ওজন', 'Weight', Icons.scale_outlined, FarmPage.herdWeight),
      ('রেশন', 'Ration', Icons.grass, FarmPage.groupHome),
    ],
  ),
  _FarmHerdGroupDef(
    'CALF',
    'বাছুর',
    'Calves',
    Color(0xFF6B3FA0),
    Color(0xFFEFE6FA),
    Color(0xFFD2BCEE),
    Icons.child_care,
    [
      ('ওজন', 'Weight', Icons.scale_outlined, FarmPage.herdWeight),
      (
        'দুধ খাওয়া বাছুর',
        'Milk calves',
        Icons.child_care,
        FarmPage.milkCalves,
      ),
      ('রেশন', 'Ration', Icons.grass, FarmPage.groupHome),
    ],
  ),
  _FarmHerdGroupDef(
    'FATTENING',
    'মোটাতাজা',
    'Fattening',
    Color(0xFF8A5A00),
    Color(0xFFFFF0D0),
    Color(0xFFF2D58F),
    Icons.fitness_center_outlined,
    [
      ('ওজন যাচাই', 'Weigh', Icons.scale_outlined, FarmPage.herdWeight),
      ('রেশন', 'Ration', Icons.grass, FarmPage.groupHome),
    ],
  ),
  _FarmHerdGroupDef(
    'GROWING',
    'বাড়ন্ত',
    'Growing',
    Color(0xFF2E7D32),
    Color(0xFFE3F4E4),
    Color(0xFFB4DDB6),
    Icons.trending_up,
    [
      ('ওজন', 'Weight', Icons.scale_outlined, FarmPage.herdWeight),
      ('রেশন', 'Ration', Icons.grass, FarmPage.groupHome),
    ],
  ),
];

/// One herd group of the cattle farm: its own colour, its head count and the
/// jobs that belong to it; "বিস্তারিত" opens the animals of just this group.
class _FarmHerdGroupCard extends StatelessWidget {
  const _FarmHerdGroupCard({
    required this.scope,
    required this.def,
    required this.count,
    required this.summary,
  });
  final FarmScope scope;
  final _FarmHerdGroupDef def;
  final int count;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: def.edge),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: def.soft,
                    shape: BoxShape.circle,
                  ),
                  child: const _FarmCowImage(size: 30),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${copy(def.bn, def.en)} · ${copy.digits('$count')}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: def.ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.sectionDetail,
                    group: def.key,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        copy('বিস্তারিত', 'Details'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: def.ink,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward, size: 16, color: def.ink),
                    ],
                  ),
                ),
              ],
            ),
            if (summary.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 50, bottom: 4),
                child: Text(
                  summary,
                  style: TextStyle(fontSize: 13, color: def.ink),
                ),
              ),
            if ((def.key == 'DAIRY' || def.key == 'HEIFER') &&
                summary.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 50, bottom: 4),
                child: Text(
                  copy(
                    'তারিখের নিয়ম খসড়া, চিকিৎসক যাচাই বাকি',
                    'Date rules are a draft, not yet vet-reviewed',
                  ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: FarmPalette.muted,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, box) {
                final width = (box.maxWidth - 8 * 2) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final j in def.jobs)
                      SizedBox(
                        width: width,
                        child: Material(
                          color: def.soft.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => FarmNav.open(
                              context,
                              scope,
                              j.$4,
                              group: j.$4 == FarmPage.groupHome
                                  ? def.key
                                  : null,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 10,
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(j.$3, size: 19, color: def.ink),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    copy(j.$1, j.$2),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 16 / 12,
                                      fontWeight: FontWeight.w600,
                                      color: FarmPalette.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The cow face used for the cattle farm and its groups.
class _FarmCowImage extends StatelessWidget {
  const _FarmCowImage({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/animals/cow.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => Icon(Icons.pets, size: size * 0.8),
  );
}

class _FarmSoftButton extends StatelessWidget {
  const _FarmSoftButton({
    required this.label,
    required this.icon,
    required this.ink,
    required this.soft,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color ink;
  final Color soft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: soft,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(icon, size: 18, color: ink),
          ],
        ),
      ),
    ),
  );
}

class _FarmHeroCard extends StatelessWidget {
  const _FarmHeroCard({required this.scope});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final site = scope.site;
    final parts = [
      if (site.activeSections.isNotEmpty)
        copy(
          '${copy.digits('${site.activeSections.length}')} বিভাগ',
          '${site.activeSections.length} sections',
        ),
      if (site.animalCount != null)
        copy(
          '${copy.digits('${site.animalCount}')} প্রাণী',
          '${site.animalCount} animals',
        ),
      if (site.staffCount != null)
        copy(
          '${copy.digits('${site.staffCount}')} কর্মী',
          '${site.staffCount} staff',
        ),
    ];
    return FarmCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox(
                height: 132,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  child: _FarmCover(
                    url: FarmJson.optional(site.raw['coverPhotoUrl']),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: FarmChip(
                  label: _farmRoleLabel(scope.role, copy),
                  icon: Icons.shield_outlined,
                  tone: FarmTone.neutral,
                ),
              ),
              Positioned(
                left: 16,
                bottom: -34,
                child: _FarmProfilePhoto(
                  url: scope.controller.user?.avatarUrl,
                  name: site.name,
                ),
              ),
            ],
          ),
          const SizedBox(height: 34),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  site.name.isEmpty
                      ? copy('আপনার খামার', 'Your farm')
                      : site.name,
                  style: const TextStyle(
                    fontSize: 20,
                    height: 28 / 20,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                if (site.address != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: FarmPalette.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            site.address!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 20 / 14,
                              color: FarmPalette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (parts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      parts.join(' · '),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        color: FarmPalette.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _farmRoleLabel(String role, FarmCopy copy) => switch (role) {
  'OWNER' => copy('মালিক', 'Owner'),
  'MANAGER' => copy('ম্যানেজার', 'Manager'),
  'SITE_MANAGER' => copy('সাইট ম্যানেজার', 'Site manager'),
  'WORKER' => copy('কর্মী', 'Worker'),
  'VET' => copy('চিকিৎসক', 'Vet'),
  _ => copy('সদস্য', 'Member'),
};

/// Farm cover: the owner's photo when there is one, a green wash otherwise.
class _FarmCover extends StatelessWidget {
  const _FarmCover({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    const wash = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [FarmPalette.primary, FarmPalette.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
    final raw = url?.trim();
    final uri = raw == null || raw.isEmpty
        ? null
        : Uri.tryParse(AppConfig.apiBaseUrl)?.resolve(raw);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return wash;
    }
    return Image(
      image: publicMediaImage(uri.toString()),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => wash,
    );
  }
}

/// Round profile picture on the farm card (the owner's photo; the farm's
/// first letter when there is none).
class _FarmProfilePhoto extends StatelessWidget {
  const _FarmProfilePhoto({required this.url, required this.name});
  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final raw = url?.trim();
    final uri = raw == null || raw.isEmpty
        ? null
        : Uri.tryParse(AppConfig.apiBaseUrl)?.resolve(raw);
    final ok =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    final fallback = Center(
      child: Text(
        name.trim().isEmpty ? '🐄' : name.trim().characters.first,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: FarmPalette.primary,
        ),
      ),
    );
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: FarmPalette.light,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8)],
      ),
      clipBehavior: Clip.antiAlias,
      child: ok
          ? Image(
              image: publicMediaImage(uri.toString()),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            )
          : fallback,
    );
  }
}

/// "মনোযোগ দরকার": a highlighted panel whose cards sit in two rows and slide
/// sideways, the next column half visible so the farmer sees there is more.
class _FarmAttentionPanel extends StatelessWidget {
  const _FarmAttentionPanel({
    required this.scope,
    required this.alerts,
    required this.onAll,
  });
  final FarmScope scope;
  final List<Map<String, dynamic>> alerts;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final shown = alerts.take(12).toList();
    // Two rows only when there are enough cards to fill them; a few cards
    // stay in one row so the strip always slides sideways.
    final rows = shown.length > 3 ? 2 : 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 0, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF2D58F)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: FarmPalette.warnInk,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    copy('মনোযোগ দরকার', 'Needs attention'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: FarmPalette.warnInk,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: FarmPalette.errorInk,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    copy.digits('${alerts.length}'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onAll,
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    copy('সব', 'All'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, box) {
              // The next column shows half: card = (visible - gap) / 1.5.
              final cardWidth = (box.maxWidth - 8) / 1.5;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < shown.length; i += rows)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: cardWidth,
                          child: Column(
                            children: [
                              for (
                                var k = i;
                                k < i + rows && k < shown.length;
                                k++
                              )
                                Padding(
                                  padding: EdgeInsets.only(
                                    bottom:
                                        k == i &&
                                            rows == 2 &&
                                            i + 1 < shown.length
                                        ? 8
                                        : 0,
                                  ),
                                  child: _FarmAlertCard(
                                    scope: scope,
                                    item: FarmItem(shown[k]),
                                    onTap: () => _farmOpenAlert(
                                      context,
                                      scope,
                                      shown[k],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FarmAlertCard extends StatelessWidget {
  const _FarmAlertCard({
    required this.scope,
    required this.item,
    required this.onTap,
  });
  final FarmScope scope;
  final FarmItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = switch (item.tone) {
      'error' || 'LATE' => FarmTone.error,
      'warn' || 'WARNING' => FarmTone.warn,
      'info' => FarmTone.info,
      _ => FarmTone.primary,
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              FarmIconTile(icon: _farmIconFor(item.icon), tone: tone, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 18 / 13.5,
                        fontWeight: FontWeight.w600,
                        color: FarmPalette.ink,
                      ),
                    ),
                    if ((item.subtitle ?? '').isNotEmpty)
                      Text(
                        item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: FarmPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: FarmPalette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmAlertRow extends StatelessWidget {
  const _FarmAlertRow({
    required this.scope,
    required this.item,
    required this.onAction,
  });
  final FarmScope scope;
  final FarmItem item;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final tone = switch (item.tone) {
      'error' || 'LATE' => FarmTone.error,
      'warn' || 'WARNING' => FarmTone.warn,
      'info' => FarmTone.info,
      _ => FarmTone.primary,
    };
    return FarmRow(
      leading: FarmIconTile(icon: _farmIconFor(item.icon), tone: tone),
      title: item.title,
      subtitle: item.subtitle,
      trailing: item.action == null
          ? null
          : Text(
              item.action! == 'কিনুন' ? copy('কিনুন', 'Buy') : item.action!,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: FarmPalette.primary,
              ),
            ),
      onTap: onAction,
    );
  }
}

IconData _farmIconFor(String? key) => switch (key) {
  'vaccine' || 'syringe' => Icons.vaccines_outlined,
  'feed' || 'grass' => Icons.grass_outlined,
  'weight' => Icons.scale_outlined,
  'money' => Icons.payments_outlined,
  'milk' => Icons.water_drop_outlined,
  'shed' => Icons.home_work_outlined,
  'animal' => Icons.pets_outlined,
  'approval' => Icons.fact_check_outlined,
  'alert' => Icons.warning_amber_rounded,
  'doctor' => Icons.medical_services_outlined,
  'ration' => Icons.grass_outlined,
  'task' => Icons.checklist_rtl,
  _ => Icons.info_outline,
};

/// The jobs offered under "দ্রুত কাজ", in the order the grid shows them.
enum FarmQuick {
  milk,
  eggs,
  breeding,
  weight,
  ration,
  feedToday,
  deaths,
  vaccine,
  feedStock,
  addAnimal,
  cost,
  problem,
  doctor,
  deworm,
  aiTech,
}

/// The daily jobs of one section, by its type in the farm-type catalogue.
/// Birds are kept as a flock: they are not registered, weighed or given a
/// ration one by one, so those jobs are left out.
Set<FarmQuick> farmQuickFor(FarmSectionInfo section) {
  const care = {
    FarmQuick.vaccine,
    FarmQuick.cost,
    FarmQuick.problem,
    FarmQuick.doctor,
  };
  if (section.isCattle) {
    final dairy = section.subtype.contains('DAIRY');
    final fattening = section.subtype.contains('FATTENING');
    return {
      FarmQuick.aiTech,
      if (!fattening) ...[FarmQuick.milk, FarmQuick.breeding],
      if (!dairy) FarmQuick.weight,
      FarmQuick.feedToday,
      FarmQuick.feedStock,
      FarmQuick.deworm,
      FarmQuick.ration,
      FarmQuick.addAnimal,
      ...care,
    };
  }
  return switch (section.type) {
    'GOAT' || 'SHEEP' => {
      FarmQuick.aiTech,
      FarmQuick.deworm,
      FarmQuick.breeding,
      FarmQuick.weight,
      FarmQuick.addAnimal,
      ...care,
    },
    'POULTRY' || 'CHICKEN' || 'DUCK' || 'QUAIL' || 'TURKEY' || 'PIGEON' => {
      if (section.subtype.contains('LAYER') ||
          section.type == 'DUCK' ||
          section.type == 'QUAIL')
        FarmQuick.eggs,
      FarmQuick.deaths,
      FarmQuick.feedStock,
      ...care,
    },
    // A member's farm arrives without its type, so nothing is hidden there.
    _ => {
      FarmQuick.milk,
      FarmQuick.weight,
      FarmQuick.ration,
      FarmQuick.addAnimal,
      ...care,
    },
  };
}

/// Jobs every kind of section has; shown once for the whole farm.
const _farmManageJobs = [
  FarmQuick.feedStock,
  FarmQuick.cost,
  FarmQuick.problem,
];
const _farmHealthJobs = [
  FarmQuick.vaccine,
  FarmQuick.deworm,
  FarmQuick.doctor,
  FarmQuick.aiTech,
];
const _farmCommonJobs = [..._farmManageJobs, ..._farmHealthJobs];

/// A title with one line of explanation under it, for a group of jobs.
class _FarmGroupTitle extends StatelessWidget {
  const _FarmGroupTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            height: 26 / 18,
            fontWeight: FontWeight.w700,
            color: FarmPalette.ink,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            height: 18 / 13,
            color: FarmPalette.muted,
          ),
        ),
      ],
    ),
  );
}

/// The whole-farm jobs, in two groups, each with its own title and subtitle.
List<Widget> _farmQuickSections(
  FarmScope scope,
  List<FarmSectionInfo> shown,
  void Function(FarmPage page, {String? animalId}) open,
) {
  final copy = scope.copy;
  final all = {for (final s in shown) ...farmQuickFor(s)};
  final manage = [
    for (final j in _farmManageJobs)
      if (all.contains(j)) j,
  ];
  final health = [
    for (final j in _farmHealthJobs)
      if (all.contains(j)) j,
  ];
  return [
    if (manage.isNotEmpty) ...[
      _FarmGroupTitle(
        title: copy('খামার ব্যবস্থাপনা', 'Farm management'),
        subtitle: copy(
          'মজুদ, খরচ ও দৈনন্দিন সমস্যা',
          'Stock, costs and daily problems',
        ),
      ),
      _FarmQuickActions(scope: scope, jobs: manage, onOpen: open, perRow: 3),
      const SizedBox(height: 8),
    ],
    if (health.isNotEmpty) ...[
      _FarmGroupTitle(
        title: copy('স্বাস্থ্য ও সেবা', 'Health & services'),
        subtitle: copy(
          'টিকা, কৃমিনাশক ও চিকিৎসক-সেবা',
          'Vaccines, deworming and vet services',
        ),
      ),
      _FarmQuickActions(scope: scope, jobs: health, onOpen: open, perRow: 2),
    ],
  ];
}

String _farmQuickHint(FarmQuick quick, FarmCopy copy) => switch (quick) {
  FarmQuick.milk => copy('সকাল ও বিকাল', 'Morning & evening'),
  FarmQuick.eggs => copy('আজকের ডিম', "Today's eggs"),
  FarmQuick.breeding => copy('গর্ভ, হিট, প্রসব', 'Heat, pregnancy, calving'),
  FarmQuick.weight => copy('ওজন যাচাই', 'Check weights'),
  FarmQuick.ration => copy('খাদ্য তালিকা', 'Feeding plan'),
  FarmQuick.feedToday => copy('কাকে কত খাবার', 'Who gets how much'),
  FarmQuick.deaths => copy('মৃত্যুর হিসাব', 'Death count'),
  FarmQuick.vaccine => copy('টিকার সূচি ও রেকর্ড', 'Schedule and records'),
  FarmQuick.deworm => copy('কৃমির সূচি ও রেকর্ড', 'Schedule and records'),
  FarmQuick.feedStock => copy('কত আছে, কত দিন চলবে', 'What is left'),
  FarmQuick.addAnimal => copy('নতুন প্রাণী', 'New animal'),
  FarmQuick.cost => copy('আয় ও ব্যয়', 'Income and cost'),
  FarmQuick.problem => copy('অসুখ বা ঘটনা', 'Illness or incident'),
  FarmQuick.doctor => copy('কাছের চিকিৎসক', 'Nearby vets'),
  FarmQuick.aiTech => copy(
    'কাছের কৃত্রিম প্রজনন কর্মী',
    'Nearby AI technicians',
  ),
};

/// Whether [page] has anything to do in [section]; the section picker offers
/// only those that fit.
bool _farmPageFits(FarmPage page, FarmSectionInfo section) {
  if (_farmCattleOnly(page)) return section.isCattle;
  final jobs = farmQuickFor(section);
  return switch (page) {
    FarmPage.sectionMilk => jobs.contains(FarmQuick.milk),
    FarmPage.eggEntry => jobs.contains(FarmQuick.eggs),
    FarmPage.deathEntry => jobs.contains(FarmQuick.deaths),
    FarmPage.rationCoverage => jobs.contains(FarmQuick.ration),
    // Dairy cattle are weighed too, although it is not a daily job there.
    FarmPage.herdWeight ||
    FarmPage.addAnimal => jobs.contains(FarmQuick.addAnimal),
    FarmPage.herdBreeding =>
      section.type == 'OTHER' || jobs.contains(FarmQuick.breeding),
    _ => true,
  };
}

class _FarmQuickActions extends StatelessWidget {
  const _FarmQuickActions({
    required this.scope,
    required this.jobs,
    required this.onOpen,
    this.perRow = 3,
  });
  final FarmScope scope;
  final int perRow;
  final List<FarmQuick> jobs;
  final void Function(FarmPage page, {String? animalId}) onOpen;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final actions = [for (final quick in jobs) _entry(quick, context, copy)];
    return Column(
      children: [
        for (var start = 0; start < actions.length; start += perRow)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start; i < start + perRow; i++) ...[
                    if (i > start) const SizedBox(width: 8),
                    Expanded(
                      child: i < actions.length
                          ? _tile(actions[i], _farmQuickHint(jobs[i], copy))
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  (IconData, String, FarmTone, VoidCallback) _entry(
    FarmQuick quick,
    BuildContext context,
    FarmCopy copy,
  ) {
    VoidCallback page(FarmPage value) =>
        () => onOpen(value);
    return switch (quick) {
      FarmQuick.milk => (
        Icons.water_drop_outlined,
        copy('দুধ লিখুন', 'Record milk'),
        FarmTone.info,
        page(FarmPage.sectionMilk),
      ),
      FarmQuick.eggs => (
        Icons.egg_outlined,
        copy('ডিম লিখুন', 'Record eggs'),
        FarmTone.accent,
        page(FarmPage.eggEntry),
      ),
      FarmQuick.breeding => (
        Icons.favorite_border,
        copy('প্রজনন ও গর্ভ', 'Breeding'),
        FarmTone.error,
        page(FarmPage.herdBreeding),
      ),
      FarmQuick.weight => (
        Icons.scale_outlined,
        copy('ওজন', 'Weight'),
        FarmTone.neutral,
        page(FarmPage.herdWeight),
      ),
      FarmQuick.ration => (
        Icons.grass_outlined,
        copy('রেশন', 'Ration'),
        FarmTone.primary,
        page(FarmPage.rationCoverage),
      ),
      FarmQuick.feedToday => (
        Icons.schedule,
        copy('আজকের খাবার', 'Feed today'),
        FarmTone.accent,
        page(FarmPage.feeding),
      ),
      FarmQuick.deaths => (
        Icons.remove_circle_outline,
        copy('মৃত্যু লিখুন', 'Record deaths'),
        FarmTone.error,
        page(FarmPage.deathEntry),
      ),
      FarmQuick.deworm => (
        Icons.medication_outlined,
        copy('কৃমিনাশক', 'Deworming'),
        FarmTone.info,
        page(FarmPage.deworming),
      ),
      FarmQuick.vaccine => (
        Icons.vaccines_outlined,
        copy('টিকা', 'Vaccines'),
        FarmTone.primary,
        page(FarmPage.vaccines),
      ),
      FarmQuick.feedStock => (
        Icons.inventory_2_outlined,
        copy('খাবারের মজুদ', 'Feed stock'),
        FarmTone.primary,
        page(FarmPage.feedStock),
      ),
      FarmQuick.addAnimal => (
        Icons.add_circle_outline,
        copy('প্রাণী যোগ', 'Add animal'),
        FarmTone.primary,
        page(FarmPage.addAnimal),
      ),
      FarmQuick.cost => (
        Icons.payments_outlined,
        copy('খরচ লিখুন', 'Record cost'),
        FarmTone.accent,
        page(FarmPage.ledger),
      ),
      FarmQuick.problem => (
        Icons.report_problem_outlined,
        copy('সমস্যা জানান', 'Report a problem'),
        FarmTone.error,
        page(FarmPage.dailyUpdate),
      ),
      FarmQuick.doctor => (
        Icons.medical_services_outlined,
        copy('ডাক্তার ডাকুন', 'Call a vet'),
        FarmTone.info,
        () => _farmOpenDoctors(context, scope),
      ),
      FarmQuick.aiTech => (
        Icons.support_agent,
        copy('কৃত্রিম প্রজনন কর্মী ডাকুন', 'Call an AI technician'),
        FarmTone.accent,
        () => _farmOpenTechnicians(context, scope, null),
      ),
    };
  }

  Widget _tile(
    (IconData, String, FarmTone, VoidCallback) action,
    String hint,
  ) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: FarmPalette.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: action.$4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Column(
          children: [
            FarmIconTile(icon: action.$1, tone: action.$3),
            const SizedBox(height: 6),
            Text(
              action.$2,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 18 / 12,
                fontWeight: FontWeight.w600,
                color: FarmPalette.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              hint,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 15 / 11,
                color: FarmPalette.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------ drawer (left)

class FarmDrawerPanel extends StatelessWidget {
  const FarmDrawerPanel({
    required this.scope,
    required this.onOpen,
    this.onPickSection,
    super.key,
  });
  final VoidCallback? onPickSection;
  final FarmScope scope;
  final ValueChanged<FarmPage> onOpen;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final site = scope.site;
    final items = _farmMenu(scope);
    return Material(
      color: Colors.white,
      child: Container(
        width: 316,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
          boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 32)],
        ),
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [PdColors.primary, PdColors.primaryDark],
                  ),
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.agriculture_rounded,
                            color: PdColors.primary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                site.name.isEmpty
                                    ? copy('আপনার খামার', 'Your farm')
                                    : site.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 24 / 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                [
                                  _farmRoleLabel(scope.role, copy),
                                  if (site.animalCount != null)
                                    copy(
                                      '${copy.digits('${site.animalCount}')}টি প্রাণী',
                                      '${site.animalCount} animals',
                                    ),
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 20 / 14,
                                  color: Color(0xE6FFFFFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: site.activeSections.length > 1
                          ? onPickSection
                          : null,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0x4DFFFFFF)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    copy('বিভাগ', 'Section'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 16 / 12,
                                      color: Color(0xB3FFFFFF),
                                    ),
                                  ),
                                  Text(
                                    scope.section?.name(
                                          scope.controller.language,
                                        ) ??
                                        copy('সব বিভাগ', 'All sections'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      height: 22 / 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (site.activeSections.length > 1)
                              const Icon(
                                Icons.expand_more,
                                size: 20,
                                color: Colors.white,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: FarmPalette.border),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final entry in items) ...[
                      if (entry is String)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(28, 16, 28, 4),
                          child: Text(
                            entry,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: FarmPalette.muted,
                            ),
                          ),
                        )
                      else
                        _FarmMenuItem(
                          copy: copy,
                          entry: entry as _FarmMenuEntry,
                          onTap: () => onOpen(entry.page),
                        ),
                    ],
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: FarmPalette.border)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: FarmPalette.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        copy(
                          'মেনু আপনার ভূমিকা অনুযায়ী',
                          'The menu follows your role',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmMenuEntry {
  const _FarmMenuEntry(
    this.page,
    this.icon,
    this.bn,
    this.en, {
    this.isNew = false,
  });
  final FarmPage page;
  final IconData icon;
  final String bn;
  final String en;
  final bool isNew;
}

/// The drawer, in the order of design page 1. Everything the design does not
/// list is kept: the related part sits in its own section, the rest goes under
/// "আরও" so no page becomes unreachable.
List<Object> _farmMenu(FarmScope scope) {
  final copy = scope.copy;
  final finance = scope.financeVisible;
  final manager = scope.isOwner || scope.isManager;
  return [
    _FarmMenuEntry(
      FarmPage.home,
      Icons.home_rounded,
      'খামারের হোম',
      'Farm home',
    ),
    _FarmMenuEntry(
      FarmPage.animalList,
      Icons.pets_rounded,
      'সব প্রাণী',
      'All animals',
    ),
    _FarmMenuEntry(
      FarmPage.tasks,
      Icons.checklist_rounded,
      'আজকের কাজ',
      'Today’s tasks',
    ),
    copy('রেশন ও খাবার', 'Ration & feed'),
    _FarmMenuEntry(
      FarmPage.rationHub,
      Icons.dashboard_rounded,
      'রেশন কেন্দ্র',
      'Ration hub',
    ),
    _FarmMenuEntry(
      FarmPage.groupRations,
      Icons.groups_rounded,
      'দলের রেশন বানান',
      'Build a group ration',
      isNew: true,
    ),
    _FarmMenuEntry(
      FarmPage.animalRation,
      Icons.pets_rounded,
      'একটি প্রাণীর রেশন',
      'One animal’s ration',
    ),
    _FarmMenuEntry(
      FarmPage.rationChecker,
      Icons.fact_check_rounded,
      'রেশন চেকার',
      'Ration checker',
      isNew: true,
    ),
    _FarmMenuEntry(
      FarmPage.feeding,
      Icons.schedule_rounded,
      'আজ কী খাওয়াবেন',
      'What to feed today',
    ),
    _FarmMenuEntry(
      FarmPage.feedLibrary,
      Icons.menu_book_rounded,
      'খাবারের ভাণ্ডার',
      'Feed library',
      isNew: true,
    ),
    _FarmMenuEntry(
      FarmPage.feedStock,
      Icons.inventory_2_rounded,
      'মজুদ ও কেনাকাটা',
      'Stock & buying',
    ),
    _FarmMenuEntry(
      FarmPage.shoppingList,
      Icons.shopping_cart_rounded,
      'কী কিনতে হবে',
      'What to buy',
    ),
    copy('স্বাস্থ্য', 'Health'),
    _FarmMenuEntry(
      FarmPage.health,
      Icons.vaccines_rounded,
      'টিকা ও কৃমির ওষুধ',
      'Vaccines & deworming',
    ),
    _FarmMenuEntry(FarmPage.herdWeight, Icons.scale_rounded, 'ওজন', 'Weight'),
    copy('হিসাব ও দল', 'Accounts & team'),
    if (finance)
      _FarmMenuEntry(
        FarmPage.ledger,
        Icons.account_balance_wallet_rounded,
        'আয়-ব্যয়',
        'Income & expense',
      )
    else
      _FarmMenuEntry(
        FarmPage.ledger,
        Icons.lock_rounded,
        'আয়-ব্যয় (মালিক)',
        'Income (owner only)',
      ),
    _FarmMenuEntry(
      FarmPage.members,
      Icons.badge_rounded,
      'কর্মী ও অনুমতি',
      'Team & permissions',
    ),
    _FarmMenuEntry(
      FarmPage.farmSettings,
      Icons.settings_rounded,
      'খামারের সেটিংস',
      'Farm settings',
    ),
    copy('আরও', 'More'),
    _FarmMenuEntry(
      FarmPage.alerts,
      Icons.warning_amber_rounded,
      'সতর্কতা',
      'Alerts',
    ),
    _FarmMenuEntry(
      FarmPage.sections,
      Icons.bar_chart_rounded,
      'সব বিভাগের তুলনা',
      'Compare sections',
    ),
    _FarmMenuEntry(
      FarmPage.sheds,
      Icons.home_work_rounded,
      'শেড ও বরাদ্দ',
      'Sheds & allocation',
    ),
    _FarmMenuEntry(
      FarmPage.herdBreeding,
      Icons.favorite_rounded,
      'প্রজনন ও গর্ভ',
      'Breeding & pregnancy',
    ),
    _FarmMenuEntry(
      FarmPage.groupDose,
      Icons.medication_rounded,
      'দলকে ডোজ',
      'Dose a group',
    ),
    _FarmMenuEntry(
      FarmPage.sectionMilk,
      Icons.water_drop_rounded,
      'দুধ',
      'Milk',
    ),
    if (finance)
      _FarmMenuEntry(
        FarmPage.payroll,
        Icons.groups_rounded,
        'বেতন ও হাজিরা',
        'Salary & attendance',
      ),
    if (finance)
      _FarmMenuEntry(
        FarmPage.reports,
        Icons.description_rounded,
        'রিপোর্ট',
        'Reports',
      ),
    _FarmMenuEntry(
      FarmPage.approvals,
      Icons.fact_check_rounded,
      'অনুরোধ ও অনুমোদন',
      'Requests & approvals',
    ),
    if (manager)
      _FarmMenuEntry(
        FarmPage.dayClose,
        Icons.event_available_rounded,
        'দিন সমাপ্তি',
        'Close the day',
      ),
    _FarmMenuEntry(
      FarmPage.archive,
      Icons.inventory_2_rounded,
      'আর্কাইভ',
      'Archive',
    ),
  ];
}

class _FarmMenuItem extends StatelessWidget {
  const _FarmMenuItem({
    required this.copy,
    required this.entry,
    required this.onTap,
  });
  final FarmCopy copy;
  final _FarmMenuEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 43),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Row(
              children: [
                Icon(entry.icon, size: 22, color: const Color(0xFF4A5953)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    copy(entry.bn, entry.en),
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 22 / 15.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF26352F),
                    ),
                  ),
                ),
                if (entry.isNew)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    decoration: BoxDecoration(
                      color: FarmPalette.accent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      copy('নতুন', 'New'),
                      style: const TextStyle(
                        fontSize: 12,
                        height: 18 / 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF3D2700),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- right panel board

class FarmRightPanel extends StatefulWidget {
  const FarmRightPanel({required this.scope, this.onChanged, super.key});
  final FarmScope scope;
  final VoidCallback? onChanged;

  @override
  State<FarmRightPanel> createState() => _FarmRightPanelState();
}

class _FarmRightPanelState extends State<FarmRightPanel> {
  int tab = 0;

  FarmScope _scopeOf(Map<String, dynamic> raw) {
    final section = widget.scope.site.activeSections
        .where((s) => s.id == raw['farmId'])
        .firstOrNull;
    return section == null ? widget.scope : widget.scope.withSection(section);
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.scope.copy;
    return Material(
      color: Colors.white,
      child: Container(
        width: 330,
        height: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.horizontal(left: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  copy('সতর্কতা ও অনুমোদন', 'Alerts & approvals'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FarmFilters(
                  values: [
                    copy('সতর্কতা', 'Alerts'),
                    copy('অনুমোদন', 'Approvals'),
                    copy('কাজ', 'Tasks'),
                  ],
                  index: tab,
                  onChanged: (i) => setState(() => tab = i),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: FarmAsync<Map<String, dynamic>>(
                  copy: copy,
                  load: () async {
                    // Each row remembers its section, so opening or deciding
                    // it always goes to the farm it came from.
                    final scope = widget.scope;
                    final sections = scope.section != null
                        ? [scope.section!]
                        : scope.site.activeSections;
                    final out = {
                      for (final part in const ['alerts', 'requests', 'tasks'])
                        part: <Map<String, dynamic>>[],
                    };
                    await Future.wait([
                      for (final section in sections)
                        for (final part in out.keys)
                          scope.api.farm(section.id, part).then((data) {
                            for (final raw in FarmJson.rows(data, part)) {
                              if (part == 'tasks' && raw['status'] == 'DONE') {
                                continue;
                              }
                              out[part]!.add({...raw, 'farmId': section.id});
                            }
                          }),
                    ]);
                    return out;
                  },
                  builder: (data, reload) {
                    final rows = switch (tab) {
                      0 => FarmJson.rows(data['alerts']),
                      1 => FarmJson.rows(data['requests']),
                      _ => FarmJson.rows(data['tasks']),
                    };
                    if (rows.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: FarmEmpty(
                          title: copy('কিছু নেই', 'Nothing here'),
                          body: copy(
                            'নতুন কিছু এলে এখানে দেখা যাবে।',
                            'New items will appear here.',
                          ),
                          icon: Icons.inbox_outlined,
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        for (final raw in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: tab == 1
                                ? FarmApprovalCard(
                                    scope: _scopeOf(raw),
                                    item: FarmItem(raw),
                                    compact: true,
                                    onDecided: () {
                                      reload();
                                      widget.onChanged?.call();
                                    },
                                  )
                                : _FarmAlertRow(
                                    scope: widget.scope,
                                    item: FarmItem(raw),
                                    onAction: () => tab == 0
                                        ? _farmOpenAlert(
                                            context,
                                            widget.scope,
                                            raw,
                                          )
                                        : FarmNav.open(
                                            context,
                                            _scopeOf(raw),
                                            FarmPage.tasks,
                                          ),
                                  ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The count on the bell; nothing at all when there is nothing to count.
class _FarmAlertBadge extends StatelessWidget {
  const _FarmAlertBadge({required this.scope, required this.copy});
  final FarmScope scope;
  final FarmCopy copy;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: scope.alertCount,
    builder: (context, count, _) => count == 0
        ? const SizedBox.shrink()
        : IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              decoration: BoxDecoration(
                color: FarmPalette.errorInk,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: Text(
                copy.digits('$count'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
  );
}
