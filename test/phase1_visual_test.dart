import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await fonts.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in [AppLanguage.bengali, AppLanguage.english]) {
        testWidgets('phase 1 visuals $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = await AppController.load();
          controller.language = language;
          controller.user = const AuthUser(
            id: 'test',
            name: 'Test',
            phone: '8801700000000',
          );
          final boundary = GlobalKey();
          Future<void> show(Widget screen, String name) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: PraniDoctorUserApp.themeFor(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(
                      language == AppLanguage.bengali ? 1.3 : 1,
                    ),
                  ),
                  child: RepaintBoundary(key: boundary, child: child!),
                ),
                home: screen,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
              await tester.runAsync(() async {
                final render =
                    boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary;
                final image = await render.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/phase1-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/$name-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          }

          await show(BrandStartupScreen(language: language), 'startup');
          await show(AuthScreen(controller: controller), 'auth');
          final switcher = find.text(
            language == AppLanguage.bengali
                ? 'নতুন অ্যাকাউন্ট তৈরি করুন'
                : 'Create a new account',
          );
          await tester.scrollUntilVisible(
            switcher,
            350,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(switcher);
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView), const Offset(0, 1800));
          await tester.pumpAndSettle();
          if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/phase1-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/register-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await show(
            CredentialEditScreen(controller: controller),
            'credentials',
          );
        });
      }
    }
  }
}
