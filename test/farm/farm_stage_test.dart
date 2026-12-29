import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The fixture herd plus one animal whose sex nobody has said yet.
class _NewAnimalSource extends FixtureFarmDataSource {
  _NewAnimalSource() : super('default');

  String sex = 'UNKNOWN';

  @override
  Future<Map<String, dynamic>> post(
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) {
    if (path == 'animals/new-1/sex') sex = '${body?['sex']}';
    return super.post(farmId, path, body);
  }

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async {
    final data = await super.farm(farmId, part);
    if (part != 'animals') return data;
    return {
      ...data,
      'animals': [
        ...data['animals'] as List,
        {
          'id': 'new-1',
          'name': 'নতুন গরু',
          'tagNumber': 'BD-0099',
          'sex': sex,
          'ageMonths': 20,
          'stage': null,
          'suggestedStage': null,
          'allowedStages': switch (sex) {
            'MALE' => ['FATTENING', 'GROWING', 'BREEDING_BULL'],
            'FEMALE' => ['HEIFER', 'DAIRY_MILKING', 'DRY', 'FATTENING'],
            _ => <String>[],
          },
          'photoUrl': null,
        },
      ],
    };
  }
}

/// As many section types as the live catalogue sends.
class _ManyTypesSource extends FixtureFarmDataSource {
  _ManyTypesSource() : super('default');

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path != '/farm-types') return super.route(method, path, body);
    return {
      'types': [
        for (var i = 1; i <= 12; i++)
          {'code': 'TYPE_$i', 'labelBn': 'ধরন $i', 'labelEn': 'Type $i'},
      ],
    };
  }
}

Future<FarmScope> _scope(FixtureFarmDataSource api) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final resolved = await FarmTab.resolve(api);
  return FarmScope(
    controller: controller,
    api: api,
    site: resolved.site,
    section: resolved.section,
  );
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('an animal with no sex is asked its sex, then its group', (
    tester,
  ) async {
    final api = _NewAnimalSource();
    final scope = await _scope(api);
    _size(tester, const Size(400, 5000));
    await tester.pumpWidget(
      MaterialApp(
        home: FarmGroupAddAnimalsPage(scope: scope, group: 'HEIFER'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('নতুন গরু'));
    await tester.pumpAndSettle();
    expect(find.text('আগে বলুন, এটি কী?'), findsOneWidget);

    await tester.tap(find.text('গাই / বকনা'));
    await tester.pumpAndSettle();
    // A cow is never offered the breeding bull's place.
    expect(find.text('প্রজননের ষাঁড়'), findsNothing);
    await tester.tap(find.text('এখনো বাচ্চা দেয়নি'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('এই দলে রাখুন'));
    await tester.pumpAndSettle();

    final sexCall = api.calls.singleWhere((c) => c.endsWith('/new-1/sex'));
    final stageCall = api.calls.singleWhere((c) => c.endsWith('/new-1/stage'));
    expect(api.bodies[sexCall]!.single, {'sex': 'FEMALE'});
    expect(api.bodies[stageCall]!.single, {'stage': 'HEIFER'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('the section list scrolls on a phone instead of overflowing', (
    tester,
  ) async {
    final api = _ManyTypesSource();
    final scope = await _scope(api);
    _size(tester, const Size(360, 560));
    await tester.pumpWidget(
      MaterialApp(
        home: FarmPageHost(scope: scope, page: FarmPage.farmSettings),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('যোগ');
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('বিভাগ যোগ করুন'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The last type can be reached and chosen.
    await tester.ensureVisible(find.text('ধরন 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ধরন 12'));
    await tester.pumpAndSettle();
    expect(api.bodies['POST /site/sections']!.single, {'type': 'TYPE_12'});
    expect(tester.takeException(), isNull);
  });
}
