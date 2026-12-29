import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RegistryStore implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => 'test-refresh';
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class RegistryFixture extends AuthApi {
  RegistryFixture() : super(baseUrl: 'http://test', storage: RegistryStore());
  final writes = <(String, Map<String, dynamic>)>[];
  int uploads = 0;
  Map<String, dynamic>? profileChanges;
  @override
  Future<Map<String, dynamic>> planningRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (method == 'GET' && path == '/site')
      return {'site': null, 'sections': []};
    throw StateError('Unexpected planning request: $method $path');
  }

  @override
  Future<AuthUser> updateProfile(Map<String, dynamic> changes) async {
    profileChanges = changes;
    return AuthUser(
      id: 'customer-1',
      name: changes['name'] as String,
      phone: '01700000000',
      locale: changes['locale'] as String,
    );
  }

  @override
  Future<Map<String, dynamic>> registryGet(String path) async {
    if (path == '/farms') return {'farms': []};
    if (path == '/animals') return {'animals': []};
    if (path == '/farm-types') {
      return {
        'types': [
          {
            'code': 'CATTLE',
            'labelBn': 'গবাদি পশু',
            'labelEn': 'Cattle',
            'subTypes': [
              {'code': 'DAIRY', 'labelBn': 'দুগ্ধ খামার', 'labelEn': 'Dairy'},
            ],
          },
        ],
      };
    }
    if (path == '/animal-catalog') {
      return {
        'species': [
          {
            'code': 'COW',
            'labelBn': 'গরু',
            'labelEn': 'Cow',
            'requiredAngles': ['LEFT'],
            'minPhotos': 1,
            'breeds': [],
          },
        ],
      };
    }
    if (path.startsWith('/locations/search?')) {
      return {
        'items': [
          {'id': 'union-1', 'nameBn': 'সাভার', 'nameEn': 'Savar'},
        ],
      };
    }
    throw StateError(path);
  }

  @override
  Future<Map<String, dynamic>> createRegistryRecord(
    String collection,
    Map<String, dynamic> body,
  ) async {
    writes.add((collection, body));
    return {};
  }

  @override
  Future<String> uploadAnimalPhoto(List<int> bytes, String mime) async {
    uploads++;
    return 'file-1';
  }
}

Future<AppController> fixtureController(RegistryFixture fixture) async =>
    AppController(await SharedPreferences.getInstance(), authApi: fixture)
      ..language = AppLanguage.english
      ..user = const AuthUser(
        id: 'customer-1',
        name: 'Farmer',
        phone: '01700000000',
        email: 'farmer@example.test',
        area: 'Savar',
        locale: 'bn-BD',
        profileComplete: true,
        address: {'line1': 'Road 12', 'postalCode': '1200'},
      );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List photo;
  setUpAll(() async {
    for (final entry in {
      'NotoSansBengali': 'assets/fonts/NotoSansBengali.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(
        entry.key,
      )..addFont(rootBundle.load(entry.value))).load();
    }
    final data = await rootBundle.load('assets/images/home/hero_farm_vet.png');
    photo = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('profile saves name, locale and street address', (tester) async {
    final fixture = RegistryFixture();
    final controller = await fixtureController(fixture);
    await tester.pumpWidget(
      MaterialApp(home: ProfileDetailsScreen(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Updated Farmer');
    await tester.enterText(find.byType(TextField).at(2), 'Road 12');
    await tester.enterText(find.byType(TextField).at(3), '1200');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(fixture.profileChanges, containsPair('name', 'Updated Farmer'));
    expect(fixture.profileChanges!['fullAddress'], {
      'line1': 'Road 12',
      'postalCode': '1200',
    });
    expect(controller.user?.name, 'Updated Farmer');
  });

  testWidgets(
    'farm registration requires subtype and union and submits catalog codes',
    (tester) async {
      final fixture = RegistryFixture();
      final controller = await fixtureController(fixture);
      await tester.pumpWidget(
        MaterialApp(home: RegistryForm(controller: controller, farms: true)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cattle').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dairy').last);
      await tester.enterText(find.byType(TextField).first, 'North Farm');
      await tester.ensureVisible(find.text('Find union'));
      await tester.tap(find.text('Find union'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Savar');
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Savar').last);
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(fixture.writes.single.$1, 'farms');
      expect(fixture.writes.single.$2, containsPair('type', 'CATTLE'));
      expect(fixture.writes.single.$2, containsPair('subType', 'DAIRY'));
      expect(fixture.writes.single.$2, containsPair('unionId', 'union-1'));
    },
  );

  testWidgets(
    'animal registration uploads required angle before creating record',
    (tester) async {
      final fixture = RegistryFixture();
      final controller = await fixtureController(fixture);
      const channel = MethodChannel('pranidoctor/photo');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => {'bytes': photo, 'mime': 'image/png'},
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await tester.pumpWidget(
        MaterialApp(home: RegistryForm(controller: controller, farms: false)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cow').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Left'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Left'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(fixture.uploads, 1);
      expect(fixture.writes.single.$1, 'animals');
      expect(fixture.writes.single.$2['photos'], [
        {'angle': 'LEFT', 'mediaAssetId': 'file-1'},
      ]);
    },
  );

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in [AppLanguage.bengali, AppLanguage.english]) {
        testWidgets(
          'account and registry visuals $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final controller = await fixtureController(RegistryFixture())
              ..language = language;
            final boundary = GlobalKey();
            Future<void> capture(String name) async {
              if (Platform.environment['PD_CAPTURE_ACCOUNT'] == '1') {
                await tester.runAsync(() async {
                  final render =
                      boundary.currentContext!.findRenderObject()
                          as RenderRepaintBoundary;
                  final image = await render.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory('../reports/account-registry-visual')
                    ..createSync(recursive: true);
                  File(
                    '${dir.path}/$name-$width-${brightness.name}-${language.name}.png',
                  ).writeAsBytesSync(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }
            }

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
              await capture(name);
            }

            await show(AuthScreen(controller: controller), 'login');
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
            expect(tester.takeException(), isNull);
            await capture('register');
            await show(ProfileScreen(controller: controller), 'profile');
            await show(
              ProfileDetailsScreen(controller: controller),
              'edit-profile',
            );
            await show(
              RegistryScreen(controller: controller, farms: true),
              'farms',
            );
            await show(
              RegistryForm(controller: controller, farms: true),
              'farm-form',
            );
            await tester.tap(
              find.byType(DropdownButtonFormField<String>).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find
                  .text(
                    language == AppLanguage.bengali ? 'গবাদি পশু' : 'Cattle',
                  )
                  .last,
            );
            await tester.pumpAndSettle();
            await capture('farm-form-selected');
            await show(
              RegistryScreen(controller: controller, farms: false),
              'animals',
            );
            await show(
              RegistryForm(controller: controller, farms: false),
              'animal-form',
            );
            await tester.tap(
              find.byType(DropdownButtonFormField<String>).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.text(language == AppLanguage.bengali ? 'গরু' : 'Cow').last,
            );
            await tester.pumpAndSettle();
            await capture('animal-form-selected');
          },
        );
      }
    }
  }
}
