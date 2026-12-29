import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/main.dart';

Future<FarmScope> _scope() async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = FixtureFarmDataSource('default');
  final resolved = await FarmTab.resolve(api);
  return FarmScope(
    controller: controller,
    api: api,
    site: resolved.site,
    section: resolved.section,
  );
}

void main() {
  testWidgets('an outside animal is checked with its own weight', (
    tester,
  ) async {
    final scope = await _scope();
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FarmQuickCheckPage(scope: scope)),
    );
    await tester.pumpAndSettle();

    expect(find.text('যেকোনো গরুর রেশন মিলিয়ে দেখুন'), findsOneWidget);
    expect(find.text('প্রাণীর উদ্দেশ্য'), findsOneWidget);

    // One kilo of the first feed in the catalogue.
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();

    // Without a weight the check cannot run: the button stays disabled.
    final button = find.widgetWithText(PdButton, 'মিলিয়ে দেখুন');
    expect(tester.widget<PdButton>(button).onPressed, isNull);

    // name, weight, age, (milk, fat for a dairy animal) — the weight is second.
    await tester.enterText(find.byType(TextField).at(1), '250');
    await tester.pumpAndSettle();
    expect(tester.widget<PdButton>(button).onPressed, isNotNull);

    await tester.tap(button);
    await tester.pumpAndSettle();

    final api = scope.api as FixtureFarmDataSource;
    expect(api.calls, contains('POST /feed/quick-check'));
    final sent = api.bodies['POST /feed/quick-check']!.single;
    expect(sent['animal'], containsPair('purpose', 'DAIRY'));
    expect(sent['animal'], containsPair('bodyWeightKg', 250.0));
    expect(sent['animal'], isNot(contains('livestockId')));
    expect((sent['amounts'] as List), hasLength(1));
  });

  for (final width in [320.0, 360.0, 393.0]) {
    testWidgets('no overflow on the outside-animal page at ${width}dp', (
      tester,
    ) async {
      final scope = await _scope();
      tester.view.physicalSize = Size(width, 2600);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(home: FarmQuickCheckPage(scope: scope)),
      );
      await tester.pumpAndSettle();
      expect(find.text('প্রাণীর তথ্য'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('every feed carries its own nutrition figures', (tester) async {
    final scope = await _scope();
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FarmQuickCheckPage(scope: scope)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('প্রোটিন ১৫.৮%'), findsOneWidget);
    expect(find.textContaining('আঁশ ১১%'), findsOneWidget);
    expect(find.textContaining('ক্যালসিয়াম ০.১৪%'), findsOneWidget);
    expect(find.textContaining('১০.৪ MJ/kg'), findsOneWidget);
    // An ungraded catalogue row says so instead of pretending to have numbers.
    expect(find.textContaining('যাচাই বাকি'), findsOneWidget);
  });

  testWidgets('the search box narrows the list to one feed', (tester) async {
    final scope = await _scope();
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FarmQuickCheckPage(scope: scope)),
    );
    await tester.pumpAndSettle();
    expect(find.text('গমের ভুষি'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'সয়াবিন');
    await tester.pumpAndSettle();

    expect(find.text('সয়াবিন মিল'), findsOneWidget);
    expect(find.text('গমের ভুষি'), findsNothing);
    expect(find.text('এই নামে খাবার নেই'), findsNothing);
  });

  testWidgets('with no connection the list comes from the phone', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'farm.feed-catalogue.v2':
          '{"items":[{"code":"BD_WHEAT_BRAN","nameBn":"গমের ভুষি",'
          '"group":"BYPRODUCT","dmPercent":88,"cpPercent":15.8,"tdnPercent":70}]}',
    });
    final controller = await AppController.load();
    final api = FixtureFarmDataSource('error');
    final resolved = await FarmTab.resolve(api);
    final scope = FarmScope(
      controller: controller,
      api: api,
      site: resolved.site,
      section: resolved.section,
    );
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FarmQuickCheckPage(scope: scope)),
    );
    await tester.pumpAndSettle();

    expect(find.text('গমের ভুষি'), findsOneWidget);
    expect(find.text('ফোনে রাখা তালিকা'), findsOneWidget);
  });

  testWidgets('with no farm the checker still offers an outside animal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppController.load();
    final scope = FarmScope(
      controller: controller,
      api: FixtureFarmDataSource('error'),
      site: FarmSite(const {}),
    );
    expect(scope.farmId, isEmpty);
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FarmRationCheckerPage(scope: scope)),
    );
    await tester.pumpAndSettle();

    // No per-animal route to ask, so no error card and no "one animal" choice.
    expect(find.text('একটি প্রাণী'), findsNothing);
    expect(find.text('বাইরের প্রাণী'), findsOneWidget);
    expect(find.text('তথ্য দিয়ে শুরু করুন'), findsWidgets);
  });
}
