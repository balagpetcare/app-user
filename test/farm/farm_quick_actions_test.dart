import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/main.dart';

const _fattening = {
  'id': 'sec-fat',
  'type': 'CATTLE',
  'subType': 'CATTLE_FATTENING',
  'active': true,
  'subKind': {'labelBn': 'ফ্যাটেনিং', 'labelEn': 'Fattening'},
};
const _dairy = {
  'id': 'sec-dairy',
  'type': 'CATTLE',
  'subType': 'CATTLE_DAIRY',
  'active': true,
  'subKind': {'labelBn': 'ডেইরি', 'labelEn': 'Dairy'},
};
const _layer = {
  'id': 'sec-layer',
  'type': 'POULTRY',
  'subType': 'POULTRY_LAYER',
  'active': true,
  'subKind': {'labelBn': 'লেয়ার', 'labelEn': 'Layer'},
};

/// The usual fixtures, with the farm holding the given sections.
class _Sections extends FixtureFarmDataSource {
  _Sections(this.sections) : super('owner');
  final List<Map<String, Object>> sections;

  @override
  Future<Map<String, dynamic>> site() async => {
    'site': {'id': 'site-1', 'name': 'Bala G Dairy LTD'},
    'sections': sections,
  };

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path != '/site/overview') return super.route(method, path, body);
    return {
      'sections': [
        for (final s in sections) {'farmId': s['id'], 'animals': 1},
      ],
      'totals': {'animals': 1},
    };
  }

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async {
    calls.add('GET $farmId/$part');
    if (part == 'daily') {
      return {
        'items': <Object>[],
        'summary': {'eggCount': 0, 'deathCount': 0},
      };
    }
    return super.farm(farmId, part);
  }
}

Future<_Sections> _pump(
  WidgetTester tester,
  List<Map<String, Object>> sections, {
  Map<String, Object>? chosen,
}) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = _Sections(sections);
  final resolved = await FarmTab.resolve(api);
  tester.view.physicalSize = const Size(400, 7000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: FarmPageHost(
        page: FarmPage.home,
        scope: FarmScope(
          controller: controller,
          api: api,
          site: resolved.site,
          section: chosen == null ? resolved.section : FarmSectionInfo(chosen),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Set<FarmQuick> _of(String type, [String subType = '']) =>
    farmQuickFor(FarmSectionInfo({'type': type, 'subType': subType}));

void _shown(List<String> present, List<String> absent) {
  for (final label in present) {
    expect(find.text(label), findsWidgets, reason: label);
  }
  for (final label in absent) {
    expect(find.text(label), findsNothing, reason: label);
  }
}

void main() {
  test('every catalogue type gets its own jobs', () {
    expect(_of('CATTLE', 'CATTLE_DAIRY'), contains(FarmQuick.milk));
    expect(_of('CATTLE', 'CATTLE_FATTENING'), isNot(contains(FarmQuick.milk)));
    expect(_of('POULTRY', 'POULTRY_LAYER'), contains(FarmQuick.eggs));
    for (final sub in ['POULTRY_BROILER', 'POULTRY_SONALI']) {
      expect(_of('POULTRY', sub), contains(FarmQuick.deaths));
      expect(_of('POULTRY', sub), isNot(contains(FarmQuick.eggs)));
    }
    expect(_of('DUCK'), contains(FarmQuick.eggs));
    expect(_of('GOAT'), isNot(contains(FarmQuick.milk)));
    // A member's section has no type: nothing they had is taken away.
    expect(_of('OTHER'), containsAll([FarmQuick.milk, FarmQuick.weight]));
  });

  testWidgets('every section shows only its own block of jobs', (tester) async {
    await _pump(tester, [_fattening, _dairy, _layer]);
    // Section jobs appear once, under the section that owns them.
    _shown(['দুধ লিখুন', 'ওজন', 'ডিম লিখুন', 'মৃত্যু লিখুন'], []);
    // The common jobs are one block for the whole farm.
    _shown([
      'টিকা',
      'কৃমিনাশক',
      'খরচ লিখুন',
      'সমস্যা জানান',
      'কৃত্রিম প্রজনন কর্মী ডাকুন',
    ], []);
    expect(find.text('রেশন'), findsWidgets);
    expect(find.text('আজকের খাবার'), findsWidgets);
    expect(find.text('আজ ডিম'), findsOneWidget);
    expect(find.text('ওজন যাচাই বাকি'), findsOneWidget);
    // No milk figure for fattening or layer: only the dairy block has it.
    expect(find.text('আজ দুধ (লিটার)'), findsOneWidget);
  });

  testWidgets('a fattening-only farm shows no milk and no eggs', (
    tester,
  ) async {
    await _pump(tester, [_fattening]);
    _shown(['ওজন', 'রেশন', 'আজকের খাবার'], ['ডিম লিখুন', 'আজ দুধ (লিটার)']);
  });

  testWidgets('a layer job opens its own section without asking', (
    tester,
  ) async {
    final api = await _pump(tester, [_fattening, _dairy, _layer]);
    await tester.tap(find.text('ডিম লিখুন'));
    await tester.pumpAndSettle();
    expect(find.text('কোন বিভাগ?'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '১২০');
    await tester.tap(find.text('জমা দিন'));
    await tester.pumpAndSettle();
    final sent = api.bodies['POST /farm-ops/farms/sec-layer/daily']!.single;
    expect(sent['kind'], 'EGG');
    expect(sent['quantity'], 120);
    expect(sent['unit'], 'COUNT');
  });

  testWidgets('a dairy job opens the dairy section without asking', (
    tester,
  ) async {
    final api = await _pump(tester, [_fattening, _dairy, _layer]);
    await tester.tap(find.text('দুধ লিখুন').first);
    await tester.pumpAndSettle();
    expect(find.text('কোন বিভাগ?'), findsNothing);
    expect(api.calls.where((c) => c.contains('sec-')), isNotEmpty);
  });

  testWidgets('a whole-farm job asks which section, offering all', (
    tester,
  ) async {
    await _pump(tester, [_fattening, _dairy, _layer]);
    await tester.tap(find.text('খরচ লিখুন').first);
    await tester.pumpAndSettle();
    expect(find.text('কোন বিভাগ?'), findsOneWidget);
  });

  testWidgets(
    'milk chart and compare list are gone; details open per section',
    (tester) async {
      await _pump(tester, [_fattening, _dairy, _layer]);
      expect(find.text('দুধ — গত ৭ দিন'), findsNothing);
      expect(find.text('সব তুলনা'), findsNothing);
      expect(find.text('এ মাসের নিট (৳)'), findsNothing);
      expect(find.text('খোলা কাজ'), findsNothing);
      // The poultry card's details button opens that section's list.
      final details = find.text('বিস্তারিত');
      await tester.ensureVisible(details.last);
      await tester.tap(details.last);
      await tester.pumpAndSettle();
      expect(find.text('নাম বা কানের ট্যাগ নম্বর'), findsOneWidget);
    },
  );
}
