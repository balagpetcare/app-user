import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';

File materialFont() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    for (final suffix in [
      'material_fonts/materialicons-regular.otf',
      'artifacts/material_fonts/materialicons-regular.otf',
    ]) {
      final file = File('${dir.path}/$suffix');
      if (file.existsSync()) return file;
    }
    if (dir.parent.path == dir.path) throw StateError('Material font missing');
    dir = dir.parent;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(await materialFont().readAsBytes()),
          ),
        ))
        .load();
  });
  const capture = bool.fromEnvironment('PD_CAPTURE_CONCEPTS');
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        testWidgets('profile $width ${brightness.name} $english', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 850);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          var homeOpened = false;
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(english ? 1 : 1.3)),
                child: RepaintBoundary(key: key, child: child!),
              ),
              home: Scaffold(
                appBar: AppBar(
                  title: Text(
                    english ? 'Doctor profile' : 'ডাক্তারের প্রোফাইল',
                  ),
                ),
                body: DoctorProfileContent(
                  english: english,
                  profile: {
                    'id': 'cm5r8n2vx0001qz4h7k3p9abc',
                    'name': english ? 'Dr. Samira Rahman' : 'ডা. সামিরা রহমান',
                    'degree': 'DVM',
                    'specialization': english
                        ? 'Pets and livestock'
                        : 'পোষা প্রাণী ও গবাদিপশু',
                    'online': true,
                    'instantAvailable': false,
                    'scheduledEnabled': true,
                    'hasHours': true,
                    'onlineFeeBdt': '550.00',
                    'rating': 4.8,
                    'ratingCount': 42,
                    'experienceYears': 6,
                    'bio': english
                        ? 'Consultations for pets and livestock.'
                        : 'পোষা প্রাণী ও গবাদিপশুর স্বাস্থ্য পরামর্শ দেন।',
                    'services': [
                      {
                        'id': 'cm5r8n2vx0002qz4h7k3p9abc',
                        'title': english
                            ? 'Online consultation'
                            : 'অনলাইন পরামর্শ',
                        'mode': 'ONLINE_CONSULTATION',
                        'priceBdt': '550.00',
                        'bookingModes': ['SCHEDULED'],
                      },
                      {
                        'id': 'cm5r8n2vx0003qz4h7k3p9abc',
                        'title': english ? 'Home visit' : 'হোম ভিজিট',
                        'mode': 'HOME_VISIT',
                        'priceBdt': '1000.00',
                      },
                    ],
                  },
                  onInstant: () {},
                  onSchedule: () {},
                  onService: (_, _) {},
                  onComplaint: () {},
                  onHomeService: (_) => homeOpened = true,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (capture) {
            await tester.runAsync(() async {
              final render =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/doctor-profile-a')
                ..createSync(recursive: true);
              File(
                '${dir.path}/profile-$width-${brightness.name}-${english ? 'en' : 'bn-1.3'}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          final home = find
              .text(english ? 'Home visit' : 'হোম ভিজিট')
              .last;
          await tester.ensureVisible(home);
          await tester.pumpAndSettle();
          await tester.tap(home);
          await tester.pumpAndSettle();
          expect(find.text('cm5r8n2vx0003qz4h7k3p9abc'), findsOneWidget);
          final check = find.text(english ? 'Check area' : 'এলাকা যাচাই করুন');
          await tester.ensureVisible(check);
          await tester.pumpAndSettle();
          await tester.tap(check);
          expect(homeOpened, isTrue);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
