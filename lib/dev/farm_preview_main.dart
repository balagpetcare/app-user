// Run with:
//   flutter run -t lib/dev/farm_preview_main.dart
//   flutter run -t lib/dev/farm_preview_main.dart --dart-define=SCENE=home:empty
// This entry point is deliberately unreachable from main.dart.
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../features/auth/auth_models.dart';
import 'farm_fixtures.dart';

const _scenes = <String, FarmPage>{
  'home': FarmPage.home,
  'sections': FarmPage.sections,
  'registration': FarmPage.registration,
  'animalList': FarmPage.animalList,
  'animalProfile': FarmPage.animalProfile,
  'animalTimeline': FarmPage.animalTimeline,
  'animalMilk': FarmPage.animalMilk,
  'weightEntry': FarmPage.weightEntry,
  'lifeEnd': FarmPage.animalLifeEnd,
  'daily': FarmPage.dailyUpdate,
  'ledger': FarmPage.ledger,
  'feeding': FarmPage.feeding,
  'health': FarmPage.health,
  'members': FarmPage.members,
  'approvals': FarmPage.approvals,
  'sheds': FarmPage.sheds,
  'tasks': FarmPage.tasks,
  'dayClose': FarmPage.dayClose,
  'sectionMilk': FarmPage.sectionMilk,
  'payroll': FarmPage.payroll,
  'reports': FarmPage.reports,
  'settings': FarmPage.farmSettings,
  'archive': FarmPage.archive,
  'ration': FarmPage.animalRation,
  'shopping': FarmPage.shoppingList,
  'formula': FarmPage.sectionFormula,
  'stock': FarmPage.feedStock,
  'coverage': FarmPage.rationCoverage,
  'deworm': FarmPage.dewormPlan,
  'dewormBuy': FarmPage.dewormBuy,
  'recordDeworm': FarmPage.recordDeworm,
  'vaccine': FarmPage.vaccinePlan,
  'recordVaccine': FarmPage.recordVaccine,
  'newAnimalCare': FarmPage.newAnimalCare,
  'groupDose': FarmPage.groupDose,
  'addAnimal': FarmPage.addAnimal,
  'addAnimalBulk': FarmPage.addAnimalBulk,
};

const _sceneArg = String.fromEnvironment('SCENE');

/// The index lists the default state of each screen; the empty and error
/// states are reached with `--dart-define=SCENE=home:empty` (or `:error`).
const _variants = ['default'];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final controller = AppController(prefs);
  // Every screen here is drawn from fixtures, so the farm shell only needs a
  // signed-in user to get past its sign-in prompt.
  controller.user = const AuthUser(
    id: 'preview',
    name: 'প্রিভিউ',
    phone: '01700000000',
  );
  runApp(_FarmPreviewApp(controller: controller, scene: _sceneArg));
}

class _FarmPreviewApp extends StatelessWidget {
  const _FarmPreviewApp({required this.controller, required this.scene});
  final AppController controller;
  final String scene;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Farm preview',
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: FarmPalette.bg,
      colorScheme: ColorScheme.fromSeed(seedColor: FarmPalette.primary),
      fontFamily: 'NotoSansBengali',
    ),
    home: scene.isEmpty
        ? _FarmSceneIndex(controller: controller)
        : _FarmScene(controller: controller, scene: scene),
  );
}

class _FarmSceneIndex extends StatelessWidget {
  const _FarmSceneIndex({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Farm scenes')),
    body: ListView(
      children: [
        for (final entry in _scenes.entries)
          for (final variant in _variants)
            ListTile(
              dense: true,
              title: Text(
                variant == 'default' ? entry.key : '${entry.key} · $variant',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _FarmScene(
                    controller: controller,
                    scene: variant == 'default'
                        ? entry.key
                        : '${entry.key}:$variant',
                  ),
                ),
              ),
            ),
      ],
    ),
  );
}

class _FarmScene extends StatefulWidget {
  const _FarmScene({required this.controller, required this.scene});
  final AppController controller;
  final String scene;

  @override
  State<_FarmScene> createState() => _FarmSceneState();
}

class _FarmSceneState extends State<_FarmScene> {
  late final parts = widget.scene.split(':');
  late final fixture = FixtureFarmDataSource(
    parts.length > 1 ? parts[1] : 'default',
  );
  late Future<FarmSite> siteFuture = Future.wait([
    fixture.site(),
    fixture.route('GET', '/site/overview'),
  ]).then((r) => FarmSite.account(r[0], role: fixture.role, overview: r[1]));

  @override
  Widget build(BuildContext context) => FutureBuilder<FarmSite>(
    future: siteFuture,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final scope = FarmScope(
        controller: widget.controller,
        api: fixture,
        site: snapshot.data!,
      );
      final page = _scenes[parts.first] ?? FarmPage.home;
      const animalPages = {
        FarmPage.animalProfile,
        FarmPage.animalTimeline,
        FarmPage.animalMilk,
        FarmPage.weightEntry,
        FarmPage.animalLifeEnd,
        FarmPage.animalRation,
        FarmPage.dewormPlan,
        FarmPage.dewormBuy,
        FarmPage.recordDeworm,
        FarmPage.vaccinePlan,
        FarmPage.recordVaccine,
        FarmPage.newAnimalCare,
      };
      return FarmPageHost(
        scope: scope,
        page: page,
        animalId: animalPages.contains(page) ? 'a1' : null,
      );
    },
  );
}
