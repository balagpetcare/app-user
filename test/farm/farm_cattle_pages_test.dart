import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One cattle farm with a milking cow due to calve, a heifer old enough to
/// breed, and a fattening bull; plus what the server says each is fed.
class _Herd extends FixtureFarmDataSource {
  _Herd() : super('default');

  @override
  Future<Map<String, dynamic>> site() async => {
    ...await super.site(),
    'sections': [
      {
        'id': 'cattle',
        'name': 'গরুর খামার',
        'type': 'CATTLE',
        'subType': '',
        'active': true,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async {
    calls.add('GET $farmId/$part');
    if (part == 'herd-status') {
      return {
        'animals': [
          {
            'id': 'cow1',
            'name': 'লক্ষ্মী',
            'tagNumber': 'D-1',
            'sex': 'FEMALE',
            'stage': 'DAIRY_MILKING',
            'weightStatus': 'OK',
            'weightKg': 420,
            'pregnant': true,
            'breeding': {
              'expectedCalvingDate': '2027-01-20',
              'daysToCalving': 21,
              'dryOffDate': '2026-11-21',
              'pregnancyCheckDue': false,
              'lastHeatDate': '2026-04-01',
              'lastInseminationDate': '2026-04-20',
            },
          },
          {
            'id': 'cow2',
            'name': 'বাসন্তী',
            'tagNumber': 'H-1',
            'sex': 'FEMALE',
            'stage': 'HEIFER',
            'weightStatus': 'MISSING',
            'pregnant': false,
            'breeding': {
              'pregnancyCheckDue': true,
              'pregnancyCheckDate': '2026-12-01',
              'breedingAgeReached': true,
              'nextHeatDate': '2026-12-30',
              'daysToHeat': 1,
            },
          },
          {
            'id': 'bull1',
            'name': 'ভজন',
            'tagNumber': 'F-1',
            'sex': 'MALE',
            'stage': 'FATTENING',
            'weightStatus': 'OK',
            'weightKg': 300,
          },
        ],
      };
    }
    return super.farm(farmId, part);
  }

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path.startsWith('/feed/today')) {
      return {
        'groups': [
          {
            'group': 'DAIRY',
            'saved': true,
            'mixKgPerDay': 5.5,
            'mix': [
              {'nameBn': 'ভুট্টা ভাঙা', 'sharePercent': 60, 'kgPerDay': 3.3},
            ],
            'animals': [
              {
                'animalId': 'cow1',
                'mixKgPerDay': 5.5,
                'roughage': [
                  {'nameBn': 'কাঁচা ঘাস', 'kgPerDay': 20},
                ],
              },
            ],
            'uncovered': <Object>[],
          },
          {
            'group': 'HEIFER',
            'saved': false,
            'animals': <Object>[],
            'uncovered': [
              {
                'animalId': 'cow2',
                'label': 'বাসন্তী',
                'messageBn': 'ওজন যোগ করুন।',
              },
            ],
          },
        ],
      };
    }
    return super.route(method, path, body);
  }
}

Future<void> _open(
  WidgetTester tester,
  Widget Function(FarmScope scope) page,
) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = _Herd();
  final resolved = await FarmTab.resolve(api);
  tester.view.physicalSize = const Size(400, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: page(
        FarmScope(
          controller: controller,
          api: api,
          site: resolved.site,
          section: resolved.section,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('section details show how each group stands', (tester) async {
    await _open(tester, (scope) => FarmSectionDetailPage(scope: scope));
    expect(find.text('বিভাগের অবস্থা'), findsOneWidget);
    expect(find.textContaining('দুধেল ও গাভিন · ১'), findsOneWidget);
    expect(find.textContaining('বকনা · ১'), findsOneWidget);
    expect(find.text('রেশন তৈরি আছে'), findsOneWidget);
    expect(find.text('রেশন এখনো তৈরি হয়নি'), findsWidgets);
    // All animals are a separate button, not what the details page lists.
    expect(find.text('সব প্রাণী দেখুন'), findsOneWidget);
    expect(find.text('লক্ষ্মী'), findsNothing);
  });

  testWidgets('a group page lists only its animals with their ration', (
    tester,
  ) async {
    await _open(
      tester,
      (scope) => FarmSectionDetailPage(scope: scope, group: 'DAIRY'),
    );
    expect(find.text('লক্ষ্মী'), findsOneWidget);
    expect(find.text('বাসন্তী'), findsNothing);
    expect(find.text('ভজন'), findsNothing);
    expect(find.textContaining('ভুট্টা ভাঙা'), findsOneWidget);
    expect(find.textContaining('কাঁচা ঘাস'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'নেই');
    await tester.pump();
    expect(find.text('লক্ষ্মী'), findsNothing);
  });

  testWidgets('a group without a mix says why an animal has no ration', (
    tester,
  ) async {
    await _open(
      tester,
      (scope) => FarmSectionDetailPage(scope: scope, group: 'HEIFER'),
    );
    expect(find.text('বাসন্তী'), findsOneWidget);
    expect(find.text('ওজন যোগ করুন।'), findsOneWidget);
    expect(find.text('রেশন তৈরি করুন'), findsOneWidget);
  });

  testWidgets('the breeding board shows dates and opens the record', (
    tester,
  ) async {
    await _open(tester, (scope) => FarmBreedingBoardPage(scope: scope));
    expect(find.text('প্রজনন ও গর্ভ'), findsOneWidget);
    // Males are left out; the dates come from the server.
    expect(find.textContaining('ভজন'), findsNothing);
    expect(find.textContaining('প্রসব আনুমানিক'), findsOneWidget);
    expect(find.textContaining('শুকানো'), findsOneWidget);
    expect(find.text('গর্ভ পরীক্ষা বাকি'), findsWidgets);
    expect(find.text('হিট আসন্ন'), findsWidgets);
    await tester.tap(find.textContaining('বাসন্তী'));
    await tester.pumpAndSettle();
    // The list leads to the breeding record, not straight to the profile.
    expect(find.text('প্রজনন রেকর্ড'), findsOneWidget);
    expect(find.text('পুরো প্রোফাইল দেখুন'), findsOneWidget);
  });

  testWidgets('vaccines and deworming are separate pages', (tester) async {
    await _open(tester, (scope) => FarmHealthPage(scope: scope, only: 1));
    expect(find.text('টিকা'), findsWidgets);
    expect(find.byType(FarmFilters), findsNothing);
    await _open(tester, (scope) => FarmHealthPage(scope: scope, only: 2));
    expect(find.text('কৃমিনাশক'), findsWidgets);
    expect(find.byType(FarmFilters), findsNothing);
  });
}
