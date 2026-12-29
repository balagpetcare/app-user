import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';

/// `_planToday()` in `farm_planning.dart`: the app's Dhaka day key.
String _today() => DateTime.now()
    .toUtc()
    .add(const Duration(hours: 6))
    .toIso8601String()
    .substring(0, 10);

const _farmId = 'farm-0e14d9ef-6629-4897-98f2-61c68f9ec029';
const _postBase = 'POST /farm-ops/farms/$_farmId';

Future<FarmScope> _scope(String scene) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = FixtureFarmDataSource(scene);
  // Resolve exactly like the real tab does: `/site` + `/farm-ops/my-farms`,
  // then the summed `/site/overview`; the role comes from whichever answered.
  final resolved = await FarmTab.resolve(api);
  return FarmScope(
    controller: controller,
    api: api,
    site: resolved.site,
    section: resolved.section,
  );
}

/// Pumps one farm page with the fixtures behind it and returns the data source
/// so the test can inspect the calls and bodies the screen sent.
Future<FixtureFarmDataSource> _pump(
  WidgetTester tester,
  String scene,
  FarmPage page, {
  String? animalId,
}) async {
  final scope = await _scope(scene);
  // A tall surface builds the whole page, so an assertion does not depend on
  // which rows happen to be scrolled into view.
  tester.view.physicalSize = const Size(1200, 4800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: FarmPageHost(scope: scope, page: page, animalId: animalId),
    ),
  );
  await tester.pumpAndSettle();
  return scope.api as FixtureFarmDataSource;
}

void main() {
  group('farm home', () {
    testWidgets('owner sees the dashboard figures and finance', (tester) async {
      await _pump(tester, 'owner', FarmPage.home);
      expect(find.text('Bala G Dairy LTD'), findsWidgets);
      expect(find.text('মোট প্রাণী'), findsOneWidget);
      // The monthly net figure is no longer on the home page.
      expect(find.text('এ মাসের নিট (৳)'), findsNothing);
      expect(find.textContaining('মনোযোগ দরকার'), findsOneWidget);
      expect(find.text('১টি কাজ দেরি হয়েছে'), findsOneWidget);
    });

    testWidgets('worker does not get the finance tile', (tester) async {
      await _pump(tester, 'worker', FarmPage.home);
      expect(find.text('মোট প্রাণী'), findsOneWidget);
      expect(find.text('এ মাসের নিট (৳)'), findsNothing);
      expect(find.text('কর্মী'), findsOneWidget);
    });

    testWidgets('empty farm shows the start prompt', (tester) async {
      final scope = await _scope('empty');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: FarmHomeShell(scope: scope)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('আজকের চেকলিস্ট তৈরি হয়নি'), findsNothing);
      expect(find.text('আপনার খামার'), findsWidgets);
      expect(find.text('প্রথম বিভাগ যোগ করুন'), findsOneWidget);
    });

    testWidgets('error state offers a retry', (tester) async {
      await _pump(tester, 'error', FarmPage.home);
      expect(find.text('তথ্য আনা যায়নি'), findsOneWidget);
      expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
    });
  });

  group('main pages', () {
    testWidgets('animal list renders rows and flags', (tester) async {
      await _pump(tester, 'default', FarmPage.animalList);
      expect(find.text('লক্ষ্মী'), findsOneWidget);
      // The card shows sex and age as the line under the name; the tag is a chip.
      expect(find.text('গাই · ৬০ মাস'), findsOneWidget);
      expect(find.text('BD-0012'), findsOneWidget);
      expect(find.text('সব ৬'), findsOneWidget);
    });

    testWidgets('animal list empty state', (tester) async {
      await _pump(tester, 'empty', FarmPage.animalList);
      expect(find.text('এখনো কোনো প্রাণী নেই'), findsOneWidget);
    });

    testWidgets('approvals show decisions for the owner only', (tester) async {
      await _pump(tester, 'owner', FarmPage.approvals);
      expect(find.text('অনুরোধ ও অনুমোদন'), findsWidgets);
      expect(find.text('অনুমোদন'), findsOneWidget);

      await _pump(tester, 'worker', FarmPage.approvals);
      expect(find.text('মালিক অনুমোদন দিলে কার্যকর হবে।'), findsWidgets);
      expect(find.text('অনুমোদন'), findsNothing);
    });

    testWidgets('ledger is blocked for a worker', (tester) async {
      await _pump(tester, 'worker', FarmPage.ledger);
      expect(find.text('শুধু মালিক দেখতে পারেন'), findsOneWidget);
    });

    testWidgets('health shows late and upcoming rows', (tester) async {
      await _pump(tester, 'default', FarmPage.health);
      expect(find.text('হিরোআলম · ট্যাগ BD-০০১৮'), findsWidgets);
      expect(find.text('দেরি হয়ে গেছে'), findsWidgets);
      expect(find.text('৬ প্রাণী দেখা হয়েছে · ১ এর তথ্য নেই'), findsOneWidget);
    });

    testWidgets('feeding lists morning, noon and afternoon', (tester) async {
      await _pump(tester, 'default', FarmPage.feeding);
      expect(find.text('সকাল'), findsWidgets);
      expect(find.text('দুপুর'), findsWidgets);
      expect(find.text('বিকেল'), findsWidgets);
      expect(find.text('সকাল · ৪০% খাবার · ৭টা'), findsOneWidget);
    });

    testWidgets('members list roles', (tester) async {
      await _pump(tester, 'default', FarmPage.members);
      expect(find.text('করিম'), findsWidgets);
      expect(find.text('ম্যানেজার'), findsWidgets);
    });
  });

  group('animal profile', () {
    testWidgets('summary shows the tabs and today block', (tester) async {
      await _pump(tester, 'default', FarmPage.animalProfile, animalId: 'a1');
      expect(find.text('লক্ষ্মী'), findsWidgets);
      expect(find.text('সারাংশ'), findsWidgets);
      expect(find.text('রেশন'), findsWidgets);
      // The summary tab leads with the today block; milk lives on its own tab.
      expect(find.text('আজ যা করবেন'), findsOneWidget);
    });

    testWidgets('weight tab lists history', (tester) async {
      await _pump(tester, 'default', FarmPage.animalProfile, animalId: 'a1');
      await tester.tap(find.widgetWithText(PdChoiceChip, 'ওজন'));
      await tester.pumpAndSettle();
      expect(find.text('সর্বশেষ ওজন'), findsOneWidget);
      expect(find.text('৪২০ কেজি'), findsWidgets);
    });

    testWidgets('empty profile still renders without throwing', (tester) async {
      await _pump(tester, 'empty', FarmPage.animalProfile, animalId: 'a1');
      expect(find.byType(PdPage), findsOneWidget);
    });
  });

  group('feed and care', () {
    testWidgets('shopping list offers the not-in-shop fallback', (
      tester,
    ) async {
      await _pump(tester, 'default', FarmPage.shoppingList);
      expect(find.text('গমের ভুষি'), findsWidgets);
      expect(find.text('শপ থেকে কিনুন'), findsWidgets);
    });

    testWidgets('ration coverage names the blocking reason', (tester) async {
      await _pump(tester, 'default', FarmPage.rationCoverage);
      expect(find.text('রেশন ২ · বাকি ০ · ৳৪২১/দিন'), findsOneWidget);
      expect(
        find.text('বাছুর · ওজন যোগ করে খাবারের হিসাব ঠিক করুন'),
        findsOneWidget,
      );
    });

    testWidgets('deworming plan is marked as general guidance', (tester) async {
      await _pump(tester, 'default', FarmPage.dewormPlan, animalId: 'a1');
      expect(find.text('ডাক্তারের যাচাই চলছে'), findsOneWidget);
    });

    // The products route answers for one planned dose, so it needs `?itemId=`;
    // the plan supplies it. The server sends `brands`, not `products`.
    testWidgets('deworm buy lists the brands the plan item resolves to', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        'default',
        FarmPage.dewormBuy,
        animalId: 'a1',
      );
      expect(find.text('অ্যালমেক্স ভেট'), findsOneWidget);
      expect(
        api.calls.where((c) => c.contains('/products?itemId=')),
        isNotEmpty,
      );
    });

    testWidgets('group dose lists the doses that are due', (tester) async {
      await _pump(tester, 'default', FarmPage.groupDose);
      expect(find.text('ক্ষুরারোগ টিকা'), findsOneWidget);
      expect(find.text('কৃমির ওষুধ খাওয়ান'), findsOneWidget);
      // Not due yet, so it cannot be recorded for a group.
      expect(find.text('বাদলা টিকা'), findsNothing);
    });

    testWidgets('weight page groups the herd by weight status', (tester) async {
      await _pump(tester, 'default', FarmPage.herdWeight);
      expect(find.text('ওজন নেই (১)'), findsOneWidget);
      expect(find.text('ঠিক আছে (১)'), findsOneWidget);
    });

    testWidgets('breeding page leaves males out', (tester) async {
      await _pump(tester, 'default', FarmPage.herdBreeding);
      expect(find.textContaining('লক্ষ্মী'), findsOneWidget);
      expect(find.textContaining('হিরোআলম'), findsNothing);
    });

    testWidgets('new animal care lists the five steps', (tester) async {
      await _pump(tester, 'default', FarmPage.newAnimalCare, animalId: 'a1');
      expect(find.text('নিবন্ধন ও ওজন'), findsOneWidget);
      expect(find.text('টিকা শুরু'), findsOneWidget);
    });
  });

  group('wizards', () {
    // The "how do you want to add?" chooser is gone: add-animal now opens the
    // shared registry form directly (see the report).
    testWidgets('add animal opens the registry form', (tester) async {
      final scope = await _scope('default');
      tester.view.physicalSize = const Size(1200, 4800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: FarmPageHost(scope: scope, page: FarmPage.addAnimal),
        ),
      );
      // The registry form loads its own catalog over HTTP, which the test
      // binding never answers, so it keeps a spinner: pump, do not settle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(RegistryForm), findsOneWidget);
    });

    testWidgets('registration welcome explains the five steps', (tester) async {
      await _pump(tester, 'default', FarmPage.registration);
      expect(find.text('এখন খামার সাজান'), findsOneWidget);
      expect(find.text('শুরু করুন'), findsWidgets);
    });
  });

  group('farm tab resolve', () {
    test(
      'owner with sections gets the section and the summed totals',
      () async {
        final source = _FakeSource(
          site: {
            'site': {'id': 'site-1', 'name': 'Bala G Dairy LTD'},
            'sections': [_section('sec-1')],
          },
          overview: {
            'farmName': 'Bala G Dairy LTD',
            'totals': {'animals': 6, 'members': 3},
          },
        );
        final resolved = await FarmTab.resolve(source);
        expect(resolved.site.role, 'OWNER');
        expect(resolved.site.id, 'site-1');
        expect(resolved.site.animalCount, 6);
        expect(resolved.site.staffCount, 3);
        expect(resolved.section?.id, 'sec-1');
      },
    );

    test('a member resolves through /farm-ops/my-farms', () async {
      final source = _FakeSource(
        site: {'site': null, 'sections': <Object>[]},
        myFarms: {
          'farms': [
            {
              'farmId': 'farm-9',
              'farmName': 'Bala G Dairy LTD',
              'role': 'MANAGER',
            },
          ],
        },
        overview: {
          'totals': {'animals': 4},
        },
      );
      final resolved = await FarmTab.resolve(source);
      expect(resolved.site.role, 'MANAGER');
      expect(resolved.site.id, 'farm-9');
      expect(resolved.site.animalCount, 4);
      expect(resolved.section?.id, 'farm-9');
    });

    test(
      'a site without sections keeps the farm and picks no section',
      () async {
        final source = _FakeSource(
          site: {
            'site': {'id': 'site-2', 'name': 'Bala G Dairy LTD'},
            'sections': <Object>[],
          },
        );
        final resolved = await FarmTab.resolve(source);
        expect(resolved.site.id, 'site-2');
        expect(resolved.section, isNull);
      },
    );

    test('no site and no membership means start a farm', () async {
      final source = _FakeSource(site: {'site': null, 'sections': <Object>[]});
      final resolved = await FarmTab.resolve(source);
      expect(resolved.site.id, isEmpty);
      expect(resolved.section, isNull);
    });

    test('a failed request throws instead of reading as no farm', () async {
      final source = _FakeSource(myFarmsFails: true);
      await expectLater(FarmTab.resolve(source), throwsA(isA<Exception>()));
    });
  });

  group('what the screens send', () {
    testWidgets('a known weight matches the strict server body', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        'default',
        FarmPage.weightEntry,
        animalId: 'a1',
      );
      await tester.enterText(
        find.widgetWithText(FarmField, 'ওজন (কেজি) *').first,
        '৪২৫',
      );
      await tester.tap(find.text('সংরক্ষণ').first);
      await tester.pumpAndSettle();
      expect(api.bodies['POST /animals/a1/weight'], [
        {'method': 'KNOWN', 'weightKg': 425.0},
      ]);
    });

    testWidgets('a vaccine record matches the strict server body', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        'default',
        FarmPage.recordVaccine,
        animalId: 'a1',
      );
      await tester.tap(find.text('ক্ষুরারোগ'));
      await tester.pump();
      await tester.tap(find.text('সংরক্ষণ').first);
      await tester.pumpAndSettle();
      expect(api.bodies['POST /vaccination/animals/a1/events'], [
        {
          'diseaseCode': 'FMD',
          'administeredOnKey': _today(),
          'datePrecision': 'EXACT',
          'doseNo': 2,
        },
      ]);
    });

    testWidgets('deworming is not sent without a medicine and a photo', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        'default',
        FarmPage.recordDeworm,
        animalId: 'a1',
      );
      await tester.tap(find.text('সংরক্ষণ').first);
      await tester.pumpAndSettle();
      expect(
        find.text('কোন ওষুধ দিয়েছেন তা বাছুন বা নাম লিখুন।'),
        findsOneWidget,
      );
      expect(api.bodies.keys.where((k) => k.contains('complete')), isEmpty);
    });

    testWidgets('the daily form posts milk, feed and a note', (tester) async {
      final api = await _pump(tester, 'default', FarmPage.dailyUpdate);
      await tester.enterText(
        find.widgetWithText(FarmField, 'দুধ (লিটার)').first,
        '8.5',
      );
      await tester.enterText(
        find.widgetWithText(FarmField, 'কোনো সমস্যা? (ঐচ্ছিক)').first,
        'জ্বর',
      );
      await tester.tap(find.text('জমা দিন'));
      await tester.pumpAndSettle();
      expect(api.bodies['$_postBase/daily'], [
        {
          'kind': 'MILK',
          'quantity': 8.5,
          'session': DateTime.now().hour < 12 ? 'MORNING' : 'EVENING',
          'date': _today(),
        },
        {'kind': 'FEED', 'asPerRation': true, 'date': _today()},
        {'kind': 'HEALTH', 'note': 'জ্বর', 'date': _today()},
      ]);
    });

    testWidgets('a task is closed with an empty body', (tester) async {
      final api = await _pump(tester, 'default', FarmPage.tasks);
      await tester.tap(find.text('করেছি').first);
      await tester.pumpAndSettle();
      expect(api.bodies['$_postBase/tasks/t1/done'], [<String, dynamic>{}]);
    });

    testWidgets('closing the day sends only the day', (tester) async {
      final api = await _pump(tester, 'default', FarmPage.dayClose);
      await tester.tap(find.text('দিন সমাপ্ত করুন'));
      await tester.pumpAndSettle();
      expect(api.bodies['$_postBase/day-close'], [
        {'day': _today()},
      ]);
    });

    testWidgets('the ledger sheet posts a category, amount and note', (
      tester,
    ) async {
      final api = await _pump(tester, 'default', FarmPage.ledger);
      await tester.tap(find.text('লিখুন'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(FarmField, 'টাকা (৳)').last,
        '1500',
      );
      await tester.enterText(
        find.widgetWithText(FarmField, 'বিবরণ').last,
        'ভাটা খরচ',
      );
      // The sheet disposes its controllers the moment it pops, so the field
      // must not still own the text-input connection when the pop starts.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.tap(find.text('সংরক্ষণ').first);
      await tester.pump();
      expect(api.bodies['$_postBase/ledger'], [
        {
          'category': 'OTHER_EXPENSE',
          'amountTk': 1500.0,
          'note': 'ভাটা খরচ',
          'date': _today(),
        },
      ]);
    });

    testWidgets('confirming a slot posts the farm, slot and fed flag', (
      tester,
    ) async {
      final api = await _pump(tester, 'default', FarmPage.feeding);
      await tester.tap(find.text('সকালের খাবার নিশ্চিত করুন'));
      await tester.pumpAndSettle();
      expect(api.bodies['POST /feed/today'], [
        {'farmId': _farmId, 'slot': 0, 'fed': true},
      ]);
    });

    testWidgets('inviting a member posts phone, name and role', (tester) async {
      final api = await _pump(tester, 'default', FarmPage.members);
      await tester.tap(find.text('সদস্য যোগ'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(FarmField, 'ফোন নম্বর').last,
        '01712345678',
      );
      await tester.enterText(
        find.widgetWithText(FarmField, 'নাম').last,
        'সেলিম',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.tap(find.text('ডাকুন'));
      await tester.pump();
      expect(api.bodies['$_postBase/members'], [
        {'phone': '01712345678', 'displayName': 'সেলিম', 'role': 'WORKER'},
      ]);
    });

    testWidgets('approving a request posts approve and no note', (
      tester,
    ) async {
      final api = await _pump(tester, 'owner', FarmPage.approvals);
      await tester.tap(find.text('অনুমোদন'));
      await tester.pumpAndSettle();
      expect(api.bodies['$_postBase/requests/r1/decide'], [
        {'approve': true},
      ]);
    });

    testWidgets('recording milk posts per animal for the chosen session', (
      tester,
    ) async {
      final api = await _pump(tester, 'default', FarmPage.sectionMilk);
      // The first field is the search box; the litres field comes after it.
      await tester.enterText(find.byType(TextField).at(1), '8');
      await tester.pump();
      await tester.tap(find.text('সংরক্ষণ').first);
      await tester.pumpAndSettle();
      expect(api.bodies['POST /milk'], [
        {
          'animalId': 'a1',
          'quantityLiters': 8.0,
          'session': 'MORNING',
          'recordedDate': _today(),
        },
      ]);
    });
  });
}

Map<String, dynamic> _section(String id) => {
  'id': id,
  'name': 'Bala G Dairy LTD',
  'type': 'CATTLE',
  'subType': 'CATTLE_DAIRY',
  'subKind': {'code': 'CATTLE_DAIRY', 'labelBn': 'ডেইরি', 'labelEn': 'Dairy'},
};

/// A hand-built [FarmDataSource] for the five resolve outcomes: only the two
/// account calls and the overview are needed, and each can fail on demand.
class _FakeSource implements FarmDataSource {
  _FakeSource({
    Map<String, dynamic>? site,
    Map<String, dynamic>? myFarms,
    Map<String, dynamic>? overview,
    this.myFarmsFails = false,
  }) : _site = site ?? const {'site': null, 'sections': <Object>[]},
       _myFarms = myFarms ?? const {'farms': <Object>[]},
       _overview = overview ?? const {};

  final Map<String, dynamic> _site;
  final Map<String, dynamic> _myFarms;
  final Map<String, dynamic> _overview;
  final bool myFarmsFails;

  @override
  Future<Map<String, dynamic>> site() async => _site;

  @override
  Future<Map<String, dynamic>> myFarms() async {
    if (myFarmsFails) throw Exception('network down');
    return _myFarms;
  }

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async => path == '/site/overview' ? _overview : <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async =>
      <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> post(
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) async => <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> write(
    String method,
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) async => <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> animal(String animalId, String part) async =>
      <String, dynamic>{};
}
