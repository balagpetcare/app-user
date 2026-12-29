import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Two cattle sections, a layer section that fails, and one animal without any.
class _ThreeSections extends FixtureFarmDataSource {
  _ThreeSections() : super('default');

  static Map<String, dynamic> _section(String id, String type, String name) => {
    'id': id,
    'name': name,
    'type': type,
    'subType': '',
    'active': true,
  };

  @override
  Future<Map<String, dynamic>> site() async => {
    ...await super.site(),
    'sections': [
      _section('fat', 'CATTLE', 'ফ্যাটেনিং'),
      _section('dairy', 'CATTLE', 'ডেইরি'),
      _section('layer', 'POULTRY', 'লেয়ার'),
    ],
  };

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async {
    calls.add('GET $farmId/$part');
    if (farmId == 'layer') throw Exception('down');
    final id = '$farmId-1';
    return switch (part) {
      'animals' => {
        'animals': [
          {
            'id': id,
            'name': farmId == 'fat' ? 'ভজন' : 'লক্ষ্মী',
            'tagNumber': farmId == 'fat' ? 'BD-0021' : 'BD-0012',
            'sex': farmId == 'fat' ? 'MALE' : 'FEMALE',
            'ageMonths': 32,
            'stage': farmId == 'fat' ? 'FATTENING' : 'DAIRY_MILKING',
          },
        ],
      },
      'herd-status' => {
        'animals': [
          {
            'id': id,
            'weightStatus': farmId == 'fat' ? 'MISSING' : 'OK',
            'weightKg': farmId == 'fat' ? null : 420,
            'pregnant': farmId == 'dairy',
          },
        ],
      },
      _ => super.farm(farmId, part),
    };
  }

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path != '/animals?unassigned=true') {
      return super.route(method, path, body);
    }
    return {
      'animals': [
        {
          'id': 'loose-1',
          'name': 'একা',
          'sex': 'FEMALE',
          'species': {'code': 'COW'},
          'photos': <Object>[],
        },
      ],
    };
  }
}

Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3000),
}) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = _ThreeSections();
  final resolved = await FarmTab.resolve(api);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: FarmAnimalListPage(
        scope: FarmScope(controller: controller, api: api, site: resolved.site),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('weights of ticked animals are saved one by one', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppController.load();
    final api = _ThreeSections();
    final resolved = await FarmTab.resolve(api);
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: FarmBulkWeightPage(
          scope: FarmScope(
            controller: controller,
            api: api,
            site: resolved.site,
          ),
          animals: const [
            {'id': 'a1', 'name': 'লক্ষ্মী', 'tagNumber': 'BD-1'},
            {'id': 'a2', 'name': 'ভজন', 'tagNumber': 'BD-2'},
          ],
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '320');
    await tester.tap(find.text('সংরক্ষণ করুন'));
    await tester.pumpAndSettle();
    expect(
      api.calls.where((c) => c.contains('/animals/a1/weight')),
      hasLength(1),
    );
    // The empty one is left alone.
    expect(api.calls.where((c) => c.contains('/animals/a2/weight')), isEmpty);
    expect(
      api.bodies.entries
          .firstWhere((e) => e.key.contains('a1/weight'))
          .value
          .first['weightKg'],
      320,
    );
  });

  testWidgets('long press ticks animals and offers one dose job for them', (
    tester,
  ) async {
    await _open(tester);
    await tester.longPress(find.text('লক্ষ্মী'));
    await tester.pumpAndSettle();
    expect(find.text('১টি বাছাই করা'), findsOneWidget);
    expect(find.text('টিকা বা কৃমিনাশক দিন'), findsOneWidget);
    // A tap now ticks too instead of opening the profile.
    await tester.tap(find.text('ভজন'));
    await tester.pumpAndSettle();
    expect(find.text('২টি বাছাই করা'), findsOneWidget);
    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();
    expect(find.text('নতুন প্রাণী যোগ করুন'), findsOneWidget);
  });

  testWidgets('animals of every section are on one page', (tester) async {
    await _open(tester);
    expect(find.text('ভজন'), findsOneWidget);
    expect(find.text('লক্ষ্মী'), findsOneWidget);
    expect(find.text('একা'), findsOneWidget);
    // The section that failed is named instead of silently missing.
    expect(find.textContaining('লেয়ার: তালিকা আনা যায়নি'), findsOneWidget);
  });

  testWidgets('section, summary and Bengali tag search narrow the list', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('ডেইরি ১'));
    await tester.pumpAndSettle();
    expect(find.text('ভজন'), findsNothing);
    expect(find.text('লক্ষ্মী'), findsOneWidget);

    await tester.tap(find.text('সব বিভাগ'));
    await tester.tap(find.text('ওজন বাকি'));
    await tester.pumpAndSettle();
    expect(find.text('ভজন'), findsOneWidget);
    expect(find.text('লক্ষ্মী'), findsNothing);

    await tester.tap(find.text('সব দেখুন'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '০০১২');
    await tester.pumpAndSettle();
    expect(find.text('লক্ষ্মী'), findsOneWidget);
    expect(find.text('ভজন'), findsNothing);
  });

  testWidgets('360dp at 1.3x text: nothing overflows', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester, size: const Size(360, 3000));
    expect(tester.takeException(), isNull);
  });
}
