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
    final fonts = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(ByteData.sublistView(await materialFont().readAsBytes())),
      );
    await icons.load();
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        for (final online in [false, true]) {
          testWidgets('doctor profile $width ${brightness.name} $english $online', (
            tester,
          ) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final key = GlobalKey();
            var instant = false;
            var scheduled = false;
            var reviews = false;
            await tester.pumpWidget(
              MaterialApp(
                theme: PraniDoctorUserApp.themeFor(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(english ? 1 : 1.3)),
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
                      'name': english
                          ? 'Dr. Samira Rahman'
                          : 'ডা. সামিরা রহমান',
                      'degree': 'DVM',
                      'specialization': english
                          ? 'Pet and livestock care'
                          : 'পোষা প্রাণী ও গবাদিপশু',
                      'experienceYears': 8,
                      'rating': 4.8,
                      'ratingCount': 42,
                      'online': online,
                      'instantAvailable': online,
                      'scheduledEnabled': true,
                      'onlineFeeBdt': '500.00',
                      'hasHours': true,
                      'bio': english
                          ? 'Veterinary consultations for pets and livestock.'
                          : 'পোষা প্রাণী ও গবাদিপশুর স্বাস্থ্য পরামর্শ প্রদান করেন।',
                      'services': [
                        {
                          'title': english
                              ? 'Online consultation'
                              : 'অনলাইন পরামর্শ',
                          'priceBdt': '500.00',
                          'mode': 'ONLINE_CONSULTATION',
                          'bookingModes': ['SCHEDULED', 'INSTANT'],
                          'description': english
                              ? 'Consultation and follow-up.'
                              : 'পরামর্শ ও ফলোআপ।',
                        },
                      ],
                    },
                    onInstant: () => instant = true,
                    onSchedule: () => scheduled = true,
                    onService: (_, _) {},
                    onComplaint: () {},
                    onReviews: () => reviews = true,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
              await tester.runAsync(() async {
                final boundary =
                    key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary;
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/doctor-profile-ui')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/profile-$width-${brightness.name}-${english ? 'en' : 'bn'}-${online ? 'online' : 'offline'}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            if (Platform.environment['PD_VERIFY_VISUALS'] == '1') {
              await expectLater(
                find.byKey(key),
                matchesGoldenFile(
                  '../../reports/doctor-profile-ui/profile-$width-${brightness.name}-${english ? 'en' : 'bn'}-${online ? 'online' : 'offline'}.png',
                ),
              );
            }
            final instantButton = find.widgetWithText(
              FilledButton,
              english ? 'Book urgent call' : 'জরুরি কল বুক করুন',
            );
            final scheduleButton = find.text(
              english ? 'Schedule a consultation' : 'সময় নিয়ে বুক করুন',
            );
            if (online) {
              await tester.ensureVisible(instantButton);
              await tester.pumpAndSettle();
              await tester.tap(instantButton);
              expect(instant, isTrue);
            }
            if (scheduleButton.evaluate().isNotEmpty) {
              await tester.ensureVisible(scheduleButton);
              await tester.pumpAndSettle();
              await tester.tap(scheduleButton);
              expect(scheduled, isTrue);
            }
            final reviewsButton = find.text(
              english ? 'View reviews' : 'রিভিউ দেখুন',
            );
            if (reviewsButton.evaluate().isNotEmpty) {
              await tester.ensureVisible(reviewsButton);
              await tester.pumpAndSettle();
              await tester.tap(reviewsButton);
              expect(reviews, isTrue);
            }
            final serviceTitle = find
                .text(english ? 'Online consultation' : 'অনলাইন পরামর্শ')
                .last;
            await tester.scrollUntilVisible(
              serviceTitle,
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(serviceTitle);
            await tester.pumpAndSettle();
            expect(instant, online);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }
}
