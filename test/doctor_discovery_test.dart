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
        if (path == '/api/telemed/animal-catalog') {
          return {'species': const []};
        }
        if (path == '/api/telemed/instant/species') {
          expect(attempts, 0);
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
        }
        throw StateError('unexpected path $path');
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
    expect(
      find.text('তথ্য আনা যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'),
      findsOneWidget,
    );
    expect(find.text('No animal types are available.'), findsNothing);
    expect(find.text('নতুন প্রাণী'), findsNothing);
  });

  testWidgets('farm flow selects service before animal', (tester) async {
    final api = AuthApi(
      baseUrl: '',
      storage: _Store(),
      transport: (method, path, body, token) async {
        if (path == '/api/telemed/instant/species') {
          return {'species': discoveryAnimals};
        }
        if (path == '/api/telemed/animal-catalog') {
          return {'species': const []};
        }
        expect(path, '/doctor-discovery');
        expect((body as Map)['species'], 'cow');
        expect(body!['mode'], 'ONLINE_CONSULTATION');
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
    await tester.pumpAndSettle();
    await tester.tap(find.text('গরু'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('অনলাইন কনসালটেশন'));
    await tester.pumpAndSettle();
    expect(find.text('মিল থাকা ডাক্তার'), findsOneWidget);
  });
  testWidgets(
    'farm online results group available doctors and hide offline doctors',
    (tester) async {
      final api = AuthApi(
        baseUrl: '',
        storage: _Store(),
        transport: (method, path, body, token) async {
          if (path == '/api/telemed/instant/species') {
            return {'species': discoveryAnimals};
          }
          if (path == '/api/telemed/animal-catalog') {
            return {'species': const []};
          }
          expect(path, '/doctor-discovery');
          expect(body, {'species': 'cow', 'mode': 'ONLINE_CONSULTATION'});
          return {
            'ok': true,
            'data': {
              'items': [
                {
                  'doctorId': 'd1',
                  'name': 'Available doctor',
                  'offeringId': 'o1',
                  'title': 'Care A',
                  'onlineAvailable': true,
                },
                {
                  'doctorId': 'd1',
                  'name': 'Available doctor',
                  'offeringId': 'o2',
                  'title': 'Care B',
                  'onlineAvailable': true,
                },
                {
                  'doctorId': 'd2',
                  'name': 'Offline doctor',
                  'offeringId': 'o3',
                  'title': 'Care C',
                  'onlineAvailable': false,
                  'bookingModes': ['INSTANT'],
                },
              ],
            },
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: DoctorDiscoveryScreen(
            language: AppLanguage.english,
            api: api,
            pets: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Online consultation'));
      await tester.pumpAndSettle();
      expect(find.text('Available doctor'), findsOneWidget);
      expect(find.text('Offline doctor'), findsNothing);
      await tester.tap(find.text('Available doctor'));
      await tester.pumpAndSettle();
      expect(find.text('Care A'), findsOneWidget);
      expect(find.text('Care B'), findsOneWidget);
    },
  );
  testWidgets('farm area selection retries and clears dependent selections', (
    tester,
  ) async {
    var attempts = 0;
    final api = AuthApi(
      baseUrl: '',
      storage: _Store(),
      transport: (method, path, body, token) async {
        if (path == '/api/telemed/instant/species') {
          return {'species': discoveryAnimals};
        }
        if (path == '/api/telemed/animal-catalog') return {'species': const []};
        final query = Uri.parse(path).queryParameters;
        if (query['level'] == 'UPAZILA' && attempts++ == 0) {
          throw StateError('offline');
        }
        final rows = switch (query['level']) {
          'DISTRICT' => [
            {'id': 'd1', 'name': 'Dhaka'},
            {'id': 'd2', 'name': 'Khulna'},
          ],
          'UPAZILA' => [
            {'id': 'u1', 'name': 'Savar'},
          ],
          'UNION' => [
            {'id': 'un1', 'name': 'Ashulia'},
          ],
          _ => throw StateError('Unexpected path'),
        };
        return {
          'ok': true,
          'data': {'items': rows},
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DoctorDiscoveryScreen(
          language: AppLanguage.english,
          api: api,
          pets: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home visit'));
    await tester.pumpAndSettle();
    Future<void> select(int index, String text) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(index));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    await select(0, 'Dhaka');
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await select(1, 'Savar');
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(3));
    await select(0, 'Khulna');
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    expect(find.text('Savar'), findsNothing);
    expect(find.text('Union'), findsNothing);
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets('farm discovery $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final bn = language == AppLanguage.bengali;
          final boundary = GlobalKey();
          Map<String, dynamic>? submitted;
          var bookingAttempts = 0;
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async {
              if (path == '/api/telemed/instant/species') {
                return {'species': discoveryAnimals};
              }
              if (path == '/api/telemed/animal-catalog') {
                return {'species': const []};
              }
              Map<String, dynamic> data;
              if (path.startsWith('/doctor-discovery/locations?')) {
                final query = Uri.parse(path).queryParameters;
                final level = query['level'];
                final id = switch (level) {
                  'DISTRICT' => 'district1',
                  'UPAZILA' => 'upazila1',
                  'UNION' => 'union1',
                  _ => throw StateError('Unknown level'),
                };
                if (level == 'UPAZILA') expect(query['parentId'], 'district1');
                if (level == 'UNION') expect(query['parentId'], 'upazila1');
                final names = switch (level) {
                  'DISTRICT' => ('Dhaka', 'ঢাকা'),
                  'UPAZILA' => ('Savar', 'সাভার'),
                  _ => ('Ashulia', 'আশুলিয়া'),
                };
                data = {
                  'items': [
                    {'id': id, 'name': names.$1, 'nameBn': names.$2},
                  ],
                };
              } else if (path == '/doctor-discovery/area-preview') {
                expect(body, {'species': 'cow', 'areaId': 'union1'});
                data = {
                  'locationPrecision': 'AREA',
                  'items': [
                    {
                      'doctorId': 'd1',
                      'offeringId': 'o1',
                      'name': 'ডা. রহমান',
                      'title': 'গরুর সাধারণ চিকিৎসা',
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
                if (width == 320 &&
                    brightness == Brightness.light &&
                    bn &&
                    bookingAttempts++ == 0) {
                  throw const ApiException(
                    'Outside service range',
                    code: 'OUT_OF_RADIUS',
                  );
                }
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
          Future<void> capture(String stage) async {
            final golden =
                (stage == 'selected' && bn) ||
                (width == 393 &&
                    brightness == Brightness.light &&
                    bn &&
                    (stage == 'care' || stage == 'area')) ||
                (width == 393 &&
                    brightness == Brightness.dark &&
                    !bn &&
                    stage == 'results');
            if (golden) {
              await expectLater(
                find.byKey(boundary),
                matchesGoldenFile(
                  'goldens/farm-discovery/$stage-$width-${brightness.name}-${language.name}.png',
                ),
              );
            }
            if (!const bool.fromEnvironment('PD_CAPTURE_VISUALS')) return;
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/farm-discovery-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/$stage-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }

          Future<void> tap(String label) async {
            final target = find.text(label).last;
            await tester.ensureVisible(target);
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          Future<void> select(int index, String label) async {
            final field = find
                .byType(DropdownButtonFormField<String>)
                .at(index);
            await tester.ensureVisible(field);
            await tester.tap(field);
            await tester.pumpAndSettle();
            await tester.tap(find.text(label).last);
            await tester.pumpAndSettle();
          }

          await precacheDiscoveryArt(tester, boundary.currentContext!);
          await capture('animals');
          await tap(bn ? 'গরু' : 'Cow');
          await capture('care');
          await tester.pageBack();
          await tester.pumpAndSettle();
          await capture('selected');
          expect(find.byIcon(Icons.check_circle), findsNothing);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Card &&
                  w.shape is RoundedRectangleBorder &&
                  (w.shape as RoundedRectangleBorder).side.width == 2,
            ),
            findsOneWidget,
          );
          await tap(bn ? 'গরু' : 'Cow');
          await tap(bn ? 'হোম ভিজিট' : 'Home visit');
          expect(find.text(bn ? 'সেবা বাছুন' : 'Choose service'), findsNothing);
          await select(0, bn ? 'ঢাকা' : 'Dhaka');
          await select(1, bn ? 'সাভার' : 'Savar');
          await capture('area');
          await select(2, bn ? 'আশুলিয়া' : 'Ashulia');
          expect(find.text('ডা. রহমান'), findsOneWidget);
          await capture('results');
          await tap('ডা. রহমান');
          await tap(bn ? 'বুকিং করুন' : 'Book service');
          await tap(bn ? 'সঠিক অবস্থান দিন' : 'Set exact location');
          await tap(
            bn
                ? 'স্থানাঙ্ক লিখুন বা যাচাই করুন'
                : 'Enter or review coordinates',
          );
          await tester.enterText(find.byType(TextField).at(0), '23.1');
          await tester.enterText(find.byType(TextField).at(1), '89.8');
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          await tap(bn ? 'অবস্থান নিশ্চিত করুন' : 'Confirm location');
          final slot = find.text(bn ? 'বিকাল ৪:০০' : '4:00 PM');
          await tester.ensureVisible(slot);
          await tester.tap(slot);
          await tester.pumpAndSettle();
          final fields = find.byType(TextField);
          await tester.ensureVisible(fields.at(0));
          await tester.enterText(fields.at(0), 'Animal concern');
          await tester.ensureVisible(fields.at(1));
          await tester.enterText(fields.at(1), 'Farm address');
          final checkbox = find.byType(CheckboxListTile);
          await tester.ensureVisible(checkbox);
          await tester.tap(checkbox);
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          final confirm = find.widgetWithText(
            FilledButton,
            bn ? 'বুকিং নিশ্চিত করুন' : 'Confirm booking',
          );
          await tester.ensureVisible(confirm);
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          if (width == 320 && brightness == Brightness.light && bn) {
            expect(
              find.text(
                'এই অবস্থান ডাক্তারের সেবা-সীমার বাইরে। অন্য ডাক্তার বা অবস্থান বাছুন।',
              ),
              findsOneWidget,
            );
            await tester.ensureVisible(confirm);
            await tester.tap(confirm);
            await tester.pumpAndSettle();
          }
          expect(submitted?['areaId'], 'union1');
          expect(submitted?['serviceLat'], 23.1);
          expect(submitted?['serviceLng'], 89.8);
          expect(submitted?['offeringId'], 'o1');
          expect(tester.takeException(), isNull);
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
                    if ((body as Map)['view'] == 'PROVIDERS') {
                      return {
                        'ok': true,
                        'data': {
                          'doctors': [
                            {
                              'doctorId': 'd1',
                              'name': 'ডা. রহমান',
                              'modes': [
                                {
                                  'mode': 'ONLINE_CONSULTATION',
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
                              ],
                            },
                          ],
                        },
                      };
                    }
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
              // Pet species open the provider list directly; each care mode is
              // a button on the doctor card instead of a separate care screen.
              expect(find.text('ডা. রহমান'), findsOneWidget);
              await tester.tap(
                find.text(
                  language == AppLanguage.bengali
                      ? 'অনলাইন কনসালটেশন'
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
