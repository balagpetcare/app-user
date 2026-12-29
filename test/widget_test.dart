import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show ThemeMode, Drawer, Scrollable;
import 'package:pranidoctor_user/features/shop/shop.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Bengali and English translations are available', () {
    expect(T.of(AppLanguage.bengali, 'home'), 'হোম');
    expect(T.of(AppLanguage.english, 'home'), 'Home');
    expect(T.of(AppLanguage.bengali, 'system'), 'ডিভাইসের ডিফল্ট');
  });

  test('language and appearance persist', () async {
    final controller = await AppController.load();
    await controller.setLanguage(AppLanguage.english);
    await controller.setAppearance(AppAppearance.dark);
    final restored = await AppController.load();
    expect(restored.language, AppLanguage.english);
    expect(restored.appearance, AppAppearance.dark);
    expect(restored.themeMode, ThemeMode.dark);
  });

  test('system and light appearance map to ThemeMode', () async {
    final controller = await AppController.load();
    expect(controller.themeMode, ThemeMode.system);
    await controller.setAppearance(AppAppearance.light);
    expect(controller.themeMode, ThemeMode.light);
  });

  testWidgets('home shell opens the drawer and shows service navigation', (
    tester,
  ) async {
    final controller = await AppController.load();
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.pump();
    expect(find.text('কাকে দরকার?'), findsOneWidget);
    expect(find.text('সেবা'), findsWidgets);
    expect(find.text('ইনবক্স'), findsWidgets);
    await tester.tap(find.byTooltip('মেনু'));
    await tester.pumpAndSettle();
    expect(find.text('ইনবক্স'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('সেটিংস'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('সেটিংস'), findsOneWidget);
  });

  testWidgets('navigation opens farm, services, inbox and shop', (
    tester,
  ) async {
    final controller = await AppController.load();
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.pumpAndSettle();
    final navigation = find.byType(BottomAppNavigation);
    final labels = ['হোম', 'খামার', 'সেবা', 'ইনবক্স', 'দোকান'];
    double previousX = -1;
    for (final label in labels) {
      final item = find.descendant(of: navigation, matching: find.text(label));
      expect(item, findsOneWidget);
      final x = tester.getCenter(item).dx;
      expect(x, greaterThan(previousX));
      previousX = x;
    }
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('খামার')),
    );
    await tester.pumpAndSettle();
    expect(find.text('খামার দেখতে লগইন করুন'), findsOneWidget);
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('দোকান')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShopHomePage), findsOneWidget);
  });

  testWidgets('bars hide on downward scroll and return when idle', (
    tester,
  ) async {
    final controller = await AppController.load();
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(BottomAppNavigation), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(BottomAppNavigation), findsOneWidget);
  });
}
