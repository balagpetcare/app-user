import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

import 'support/discovery_animals.dart';
import 'support/precache_discovery_art.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

File _materialFont() {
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
        Future.value(ByteData.sublistView(await _materialFont().readAsBytes())),
      );
    await icons.load();
  });
  testWidgets('animal catalog retries and renders database labels', (
    tester,
  ) async {
    var attempts = 0;
    final api = AuthApi(
      baseUrl: '',
      storage: _Store(),
      transport: (method, path, body, token) async {
        expect(path, '/api/telemed/instant/species');
        if (attempts++ == 0) throw StateError('offline');
        return {
          'species': [
            {
              'code': 'CUSTOM',
              'bookingSpecies': 'cow',
              'group': 'FARM',
              'labelBn': 'নতুন প্রাণী',
              'labelEn': 'New animal',
              'imageKey': null,
            },
          ],
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DoctorDiscoveryScreen(
          language: AppLanguage.bengali,
          api: api,
          pets: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('অনলাইন পরামর্শ'));
    await tester.pumpAndSettle();
    expect(
      find.text('তথ্য আনা যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'),
      findsOneWidget,
    );
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text('নতুন প্রাণী'), findsOneWidget);
    expect(find.text('গরু'), findsNothing);
  });

  testWidgets('farm flow selects service before animal', (tester) async {
    final api = AuthApi(
      baseUrl: '',
      storage: _Store(),
      transport: (method, path, body, token) async {
        if (path == '/api/telemed/instant/species') {
          return {'species': discoveryAnimals};
        }
        expect(path, '/doctor-discovery');
        expect((body as Map)['species'], 'cow');
        expect(body!['mode'], 'EMERGENCY_CALL');
        return {
          'ok': true,
          'data': {'items': []},
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DoctorDiscoveryScreen(
          language: AppLanguage.bengali,
          api: api,
          pets: false,
        ),
      ),
    );
    expect(find.text('কোন প্রাণীর জন্য?'), findsNothing);
    await tester.tap(find.text('অনলাইন পরামর্শ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('গরু'));
    await tester.pumpAndSettle();
    expect(
      find.text('এই নির্বাচনে কোনো সেবা পাওয়া যায়নি। অন্য বিকল্প বাছুন।'),
      findsOneWidget,
    );
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets('home surgery $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final bn = language == AppLanguage.bengali;
          final boundary = GlobalKey();
          Map<String, dynamic>? submitted;
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async {
              if (path == '/api/telemed/instant/species') {
                return {'species': discoveryAnimals};
              }
              Map<String, dynamic> data;
              if (path.startsWith('/doctor-discovery/catalog?')) {
                data = {
                  'items': [
                    {'id': 's1', 'titleBn': 'গরুর অপারেশন'},
                  ],
                };
              } else if (path.startsWith('/doctor-discovery/areas?')) {
                data = {
                  'items': [
                    {'id': 'a1', 'nameBn': 'গোপালগঞ্জ', 'name': 'Gopalganj'},
                  ],
                };
              } else if (path == '/doctor-discovery') {
                expect(method, 'POST');
                expect((body as Map)['catalogId'], 's1');
                expect(body!['lat'], 23.1);
                expect(body['lng'], 89.8);
                data = {
                  'items': [
                    {
                      'doctorId': 'd1',
                      'offeringId': 'o1',
                      'name': 'Dr. Test',
                      'title': 'গরুর অপারেশন',
                      'priceBdt': '1000',
                    },
                  ],
                };
              } else if (path.startsWith('/bookings/quote?')) {
                data = {'totalBdt': 1000, 'prepayBdt': 0};
              } else if (path.startsWith('/bookings/slots?')) {
                data = {
                  'slots': [
                    {'start': '2027-01-01T10:00:00Z'},
                  ],
                };
              } else if (path == '/bookings' && method == 'POST') {
                submitted = Map<String, dynamic>.from(body as Map);
                data = {
                  'booking': {'id': 'b1'},
                  'payment': {},
                };
              } else {
                throw StateError('Unexpected request: $path');
              }
              return {'ok': true, 'data': data};
            },
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(bn ? 1.3 : 1)),
                child: RepaintBoundary(key: boundary, child: child!),
              ),
              home: DoctorDiscoveryScreen(
                language: language,
                api: api,
                pets: false,
              ),
            ),
          );
          Future<void> tap(String label) async {
            final target = find.text(label).last;
            await tester.ensureVisible(target);
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          await precacheDiscoveryArt(tester, boundary.currentContext!);
          await tap(bn ? 'খামারে ডাক্তার ডাকুন' : 'Farm visit');
          await tap(bn ? 'গরু' : 'Cow');
          await tap(
            bn
                ? 'অপারেশন বা নির্দিষ্ট সেবা বাছুন'
                : 'Choose surgery or a specific service',
          );
          await tap('গরুর অপারেশন');
          await tap(bn ? 'সেবার এলাকা বাছুন' : 'Choose service area');
          await tester.enterText(find.byType(TextField), 'Gopalganj');
          await tap(bn ? 'খুঁজুন' : 'Search');
          await tap(bn ? 'গোপালগঞ্জ' : 'Gopalganj');
          await tap(bn ? 'সেবার অবস্থান চিহ্নিত করুন' : 'Set service location');
          await tap(
            bn
                ? 'স্থানাঙ্ক লিখুন বা যাচাই করুন'
                : 'Enter or review coordinates',
          );
          await tester.enterText(find.byType(TextField).at(0), '23.1');
          await tester.enterText(find.byType(TextField).at(1), '89.8');
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/animal-discovery-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/customer-location-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tap(bn ? 'অবস্থান নিশ্চিত করুন' : 'Confirm location');
          await tap(bn ? 'ডাক্তার খুঁজুন' : 'Find doctors');
          await tester.ensureVisible(find.text('Dr. Test'));
          await tester.pumpAndSettle();
          if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/animal-discovery-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/customer-results-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tap('Dr. Test');
          await tap(bn ? 'বুকিং করুন' : 'Book service');
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/animal-discovery-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/home-surgery-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.tap(find.byType(ListTile).first);
          await tester.pumpAndSettle();
          final fields = find.byType(TextField);
          await tester.ensureVisible(fields.at(0));
          await tester.enterText(fields.at(0), 'Animal concern');
          await tester.ensureVisible(fields.at(1));
          await tester.enterText(fields.at(1), 'Farm address');
          final checkbox = find.byType(CheckboxListTile);
          await tester.ensureVisible(checkbox);
          await tester.tap(checkbox);
          await tester.pumpAndSettle();
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          expect(
            tester.widget<ListTile>(find.byType(ListTile).first).selected,
            isTrue,
          );
          expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
          final confirm = find.byType(FilledButton).last;
          await tester.ensureVisible(confirm);
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          expect(
            submitted,
            isNotNull,
            reason: tester
                .widgetList<Text>(find.byType(Text))
                .map((t) => t.data ?? '')
                .join(' | '),
          );
          expect(submitted?['areaId'], 'a1');
          expect(submitted?['serviceLat'], 23.1);
          expect(submitted?['serviceLng'], 89.8);
          expect(submitted?['offeringId'], 'o1');
        });
      }
    }
  }
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        for (final species in ['cat', 'reptile']) {
          testWidgets(
            'pet discovery $species $width ${brightness.name} ${language.name}',
            (tester) async {
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = Size(width.toDouble(), 800);
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final boundary = GlobalKey();
              Future<void> capture(String stage) async {
                if (!const bool.fromEnvironment('PD_CAPTURE_VISUALS')) return;
                await tester.runAsync(() async {
                  final render =
                      boundary.currentContext!.findRenderObject()
                          as RenderRepaintBoundary;
                  final image = await render.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory('../reports/animal-discovery-visual')
                    ..createSync(recursive: true);
                  final prefix = stage == 'results'
                      ? 'pet-$species'
                      : 'pet-$species-$stage';
                  File(
                    '${dir.path}/$prefix-$width-${brightness.name}-${language.name}.png',
                  ).writeAsBytesSync(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }

              final api = AuthApi(
                baseUrl: '',
                storage: _Store(),
                transport: (method, path, body, token) async {
                  if (path == '/api/telemed/instant/species') {
                    return {'species': discoveryAnimals};
                  }
                  if (path == '/doctor-discovery') {
                    expect((body as Map)['species'], species);
                  } else {
                    expect(path, contains('species=$species'));
                  }
                  if (path.startsWith('/doctor-discovery/catalog?')) {
                    return {
                      'ok': true,
                      'data': {
                        'items': [
                          {
                            'id': 'c1',
                            'titleBn': species == 'cat'
                                ? 'বিড়ালের অনলাইন পরামর্শ'
                                : 'সরীসৃপের অনলাইন পরামর্শ',
                          },
                        ],
                      },
                    };
                  }
                  return {
                    'ok': true,
                    'data': {
                      'items': [
                        {
                          'doctorId': 'd1',
                          'offeringId': 'o1',
                          'name': 'ডা. রহমান',
                          'title': species == 'cat'
                              ? 'বিড়ালের অনলাইন পরামর্শ'
                              : 'সরীসৃপের অনলাইন পরামর্শ',
                          'priceBdt': '550.00',
                        },
                      ],
                    },
                  };
                },
              );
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
                  home: DoctorDiscoveryScreen(
                    language: language,
                    api: api,
                    pets: true,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              await precacheDiscoveryArt(tester, boundary.currentContext!);
              await capture('selection');
              await tester.tap(
                find.text(
                  species == 'cat'
                      ? (language == AppLanguage.bengali ? 'বিড়াল' : 'Cat')
                      : (language == AppLanguage.bengali
                            ? 'সরীসৃপ'
                            : 'Reptile'),
                ),
              );
              await tester.pumpAndSettle();
              await tester.tap(
                find.text(
                  language == AppLanguage.bengali
                      ? 'অনলাইন পরামর্শ'
                      : 'Online consultation',
                ),
              );
              await tester.pumpAndSettle();
              expect(find.text('ডা. রহমান'), findsOneWidget);
              expect(tester.takeException(), isNull);
              await Scrollable.ensureVisible(
                tester.element(find.text('ডা. রহমান')),
                alignment: 0,
              );
              await tester.pumpAndSettle();
              await capture('results');
            },
          );
        }
      }
    }
  }
}
