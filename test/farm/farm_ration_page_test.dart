import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/main.dart';

/// The ration hub's "one animal's ration" shortcut carries no animal id. The
/// page used to call `/animals//profile`, take the 404 and paint it as a dead
/// internet connection.
Future<(FarmScope, FixtureFarmDataSource)> _scope(String scene) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = FixtureFarmDataSource(scene);
  final resolved = await FarmTab.resolve(api);
  return (
    FarmScope(
      controller: controller,
      api: api,
      site: resolved.site,
      section: resolved.section,
    ),
    api,
  );
}

Future<void> _open(
  WidgetTester tester,
  FarmScope scope, {
  double width = 1200,
}) async {
  tester.view.physicalSize = Size(width, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: FarmAnimalRationPage(scope: scope, animalId: ''),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with no animal the ration page asks which one', (tester) async {
    final (scope, api) = await _scope('default');
    await _open(tester, scope);

    expect(find.text('কার রেশন দেখবেন?'), findsOneWidget);
    expect(find.text('তথ্য আনা যায়নি'), findsNothing);
    expect(api.calls.where((c) => c.contains('/profile')), isEmpty);
    // Every animal is offered by name, with the tag beside it.
    expect(find.text('হিরোআলম'), findsOneWidget);
    expect(find.text('BD-0029'), findsOneWidget);
  });

  testWidgets('the picker counts rations and names who has none', (
    tester,
  ) async {
    final (scope, _) = await _scope('default');
    await _open(tester, scope);

    expect(find.text('প্রাণী ৬'), findsOneWidget);
    expect(find.text('মিশ্রণে নেই ৬'), findsOneWidget);
    // The server's own reason, not an invented one.
    expect(find.text('ওজন যোগ করে খাবারের হিসাব ঠিক করুন'), findsOneWidget);
    expect(find.text('আজকের মিশ্রণে নেই'), findsWidgets);
  });

  testWidgets('search and group chips narrow the list', (tester) async {
    final (scope, _) = await _scope('default');
    await _open(tester, scope);
    Finder tile(String name) => find.descendant(
      of: find.byType(PdAnimalTile),
      matching: find.text(name),
    );
    expect(tile('হিরোআলম'), findsOneWidget);
    expect(tile('বিজলী'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'বিজলী');
    await tester.pumpAndSettle();
    expect(tile('বিজলী'), findsOneWidget);
    expect(tile('হিরোআলম'), findsNothing);

    await tester.enterText(find.byType(TextField), 'কিছুই না');
    await tester.pumpAndSettle();
    expect(find.text('এই খোঁজে প্রাণী নেই'), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 393.0]) {
    testWidgets('no overflow in the picker at ${width}dp, 1.3x text', (
      tester,
    ) async {
      final (scope, _) = await _scope('default');
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, scope, width: width);

      expect(find.text('কার রেশন দেখবেন?'), findsOneWidget);
      expect(find.byType(PdAnimalTile), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
