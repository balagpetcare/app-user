import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlanningTokenStore implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'fixture';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class PlanningFixture extends AuthApi {
  PlanningFixture({this.role = 'OWNER'})
    : super(baseUrl: 'http://test', storage: PlanningTokenStore());
  final String role;
  bool offline = false;
  bool schedulePaged = false;
  bool siteHasUnion = false;
  bool historyForCorrection = false;
  final calls = <(String, String, Map<String, dynamic>?)>[];
  final animal = <String, dynamic>{
    'id': 'animal-1',
    'name': 'গাভী ১',
    'sex': 'FEMALE',
    'status': 'ACTIVE',
    'stage': 'DAIRY_MILKING',
    'tagNumber': 'E-101',
    'farmId': 'section-1',
    'species': {'code': 'CATTLE', 'labelBn': 'গরু', 'labelEn': 'Cattle'},
    'farm': {'name': 'দুগ্ধ বিভাগ'},
    'shed': {'name': 'শেড ১'},
  };

  @override
  Future<Map<String, dynamic>> planningRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    calls.add((method, path, body));
    if (offline) throw StateError('offline');
    if (method != 'GET') return {};
    final p = Uri.parse(path).path;
    if (p == '/vaccination/animals/animal-1/setup' ||
        p == '/deworming/animals/animal-1/setup') {
      return {'historyDeclaration': null, 'groupCode': null};
    }
    if (p == '/vaccination/groups') {
      return {
        'groups': [
          {
            'code': 'CATTLE_DAIRY',
            'speciesCode': 'CATTLE',
            'nameBn': 'দুগ্ধ',
            'nameEn': 'Dairy',
          },
          {
            'code': 'GOAT',
            'speciesCode': 'GOAT',
            'nameBn': 'ছাগল',
            'nameEn': 'Goat',
          },
        ],
      };
    }
    if (p == '/vaccination/animals/animal-1/history-options') {
      return {
        'diseases': [
          {'code': 'D1', 'nameBn': 'টিকার তালিকা', 'nameEn': 'Test disease'},
        ],
      };
    }
    if (p == '/deworming/animals/animal-1/history') {
      return {
        'targets': [
          {'code': 'T1', 'nameBn': 'কৃমির তালিকা', 'nameEn': 'Test target'},
        ],
      };
    }
    if (p == '/site') {
      return {
        'site': {
          'id': 'site-1',
          'name': 'সবুজ খামার',
          'locationLabel': 'সাভার',
          if (siteHasUnion) 'address': {'unionId': 'old-union'},
        },
        'sections': [
          {'id': 'section-1', 'name': 'দুগ্ধ বিভাগ'},
        ],
      };
    }
    if (p == '/farm-ops/my-farms') return {'farms': []};
    if (p == '/animal-identifiers/search') {
      return {
        'animalIds': ['animal-1'],
      };
    }
    if (p.endsWith('/profile') && p.contains('/animals/')) {
      return {
        'role': role,
        'animal': animal,
        'ageMonths': 34,
        'allowedStages': ['DAIRY_MILKING', 'DRY'],
        'identifiers': [
          {'id': 'id-1', 'kind': 'EAR_TAG', 'value': 'E-101'},
        ],
        'weight': {
          'current': {'kg': 320, 'status': 'OK'},
          'gain': null,
        },
        'care': {'setup': [], 'buckets': []},
        'reproduction': {'pregnant': null, 'lactating': true},
        'milk': [],
        'health': [],
        'treatments': [],
        'history': [
          if (historyForCorrection) ...[
            for (var i = 0; i < 5; i++)
              {
                'id': 'wt:$i',
                'kind': 'WEIGHT',
                'title': 'Weight $i',
                'at': '2026-12-01',
                'summary': '',
              },
            {
              'id': 'vac:record-1',
              'kind': 'VACCINE',
              'title': 'Vaccine record',
              'at': '2026-11-01',
              'verified': null,
            },
          ],
        ],
        'reproductionEvents': [],
      };
    }
    switch (p.split('/').last) {
      case 'dashboard':
        return {
          'role': role,
          'farmName': 'দুগ্ধ বিভাগ',
          'animals': 1,
          'openTasks': 1,
          'overdueTasks': 0,
        };
      case 'alerts':
        return {'alerts': []};
      case 'ledger':
        return {'role': role, 'entries': [], 'summary': {}};
      case 'tasks':
        return {
          'todayKey': '2026-12-20',
          'tasks': [
            {
              'id': 'task-1',
              'title': 'Daily check',
              'status': 'OPEN',
              'dueOn': '2026-12-20',
            },
          ],
        };
      case 'profile':
        return {'profile': {}};
      case 'members':
        return {
          'members': [
            {
              'id': 'member-1',
              'displayName': 'Worker',
              'role': 'WORKER',
              'status': 'ACTIVE',
            },
          ],
        };
      case 'animals':
        return {
          'animals': [animal],
        };
      case 'care-schedule':
        if (schedulePaged) {
          final second = Uri.parse(path).queryParameters.containsKey('cursor');
          return {
            'tasks': [
              {
                'animalId': 'animal-1',
                'name': 'Cow',
                'titleBn': second ? 'Second schedule' : 'First schedule',
                'dueKey': '2026-12-20',
              },
            ],
            'unavailable': 0,
            'nextCursor': second ? null : 'next',
          };
        }
        return {
          'tasks': [
            {
              'animalId': 'animal-1',
              'name': 'গাভী ১',
              'titleBn': 'টিকা সূচি',
              'dueKey': '2026-12-20',
            },
          ],
          'unavailable': 1,
          'nextCursor': null,
        };
      default:
        throw StateError('Unexpected request $path');
    }
  }

  @override
  Future<Map<String, dynamic>> registryGet(String path) async {
    if (path.startsWith('/locations/search?')) {
      return {
        'items': [
          {'id': 'new-union', 'nameEn': 'New union'},
        ],
      };
    }
    if (path == '/animals') {
      return {
        'animals': [animal],
      };
    }
    throw StateError(path);
  }
}

Future<AppController> planningController(
  PlanningFixture api,
  AppLanguage language,
) async => AppController(await SharedPreferences.getInstance(), authApi: api)
  ..language = language
  ..user = const AuthUser(id: 'owner', name: 'Farmer', phone: '000');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('identifier creation submits the chosen type and value', (
    tester,
  ) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('Add identifier');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RFID').last);
    await tester.enterText(find.byType(TextFormField), 'RF-123');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final post = api.calls.firstWhere((c) => c.$1 == 'POST');
    expect(post.$2, '/animals/animal-1/identifiers');
    expect(post.$3, {'kind': 'RFID', 'value': 'RF-123'});
  });

  testWidgets('recorded vaccination uses a catalog code and confirmed date', (
    tester,
  ) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('Add care or milk record');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vaccination given').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test disease').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2026-12-01');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    final post = api.calls.firstWhere((c) => c.$1 == 'POST');
    expect(post.$2, '/vaccination/animals/animal-1/events');
    expect(post.$3, {
      'diseaseCode': 'D1',
      'administeredOnKey': '2026-12-01',
      'datePrecision': 'EXACT',
    });
  });

  testWidgets('care setup records unknown history without inventing a fact', (
    tester,
  ) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final setup = find.text('Care setup');
    await tester.ensureVisible(setup);
    await tester.tap(setup);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deworming').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unknown').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(
      api.calls.any(
        (c) =>
            c.$1 == 'PUT' &&
            c.$2 == '/deworming/animals/animal-1/setup' &&
            c.$3?['historyDeclaration'] == 'UNKNOWN',
      ),
      isTrue,
    );
  });

  testWidgets('profile opens the section ledger for an authorized owner', (
    tester,
  ) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ledger = find.text('Section ledger');
    await tester.ensureVisible(ledger);
    await tester.tap(ledger);
    await tester.pumpAndSettle();
    expect(
      api.calls.any(
        (c) => c.$1 == 'GET' && c.$2 == '/farm-ops/farms/section-1/ledger',
      ),
      isTrue,
    );
  });

  testWidgets('vaccine setup filters groups by species', (tester) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final setup = find.text('Care setup');
    await tester.ensureVisible(setup);
    await tester.tap(setup);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vaccination').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    expect(find.text('Goat'), findsNothing);
    await tester.tap(find.text('Dairy').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Some given').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(
      api.calls.any(
        (c) =>
            c.$1 == 'PUT' &&
            c.$2 == '/vaccination/animals/animal-1/setup' &&
            c.$3?['groupCode'] == 'CATTLE_DAIRY' &&
            c.$3?['historyDeclaration'] == 'SOME_GIVEN',
      ),
      isTrue,
    );
  });

  testWidgets('an older unverified care record can be hidden from history', (
    tester,
  ) async {
    final api = PlanningFixture()..historyForCorrection = true;
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final history = find.text('View full history');
    await tester.ensureVisible(history);
    await tester.tap(history);
    await tester.pumpAndSettle();
    final hide = find.text('Hide mistake');
    await tester.ensureVisible(hide);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(
      api.calls.any(
        (c) => c.$1 == 'DELETE' && c.$2 == '/vaccination/records/record-1',
      ),
      isTrue,
    );
    expect(find.text('View full history'), findsOneWidget);
  });

  testWidgets('vet can view a profile without mutation actions', (
    tester,
  ) async {
    final controller = await planningController(
      PlanningFixture(role: 'VET'),
      AppLanguage.english,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AnimalProfileScreen(
          controller: controller,
          animalId: 'animal-1',
          farmId: 'section-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add identifier'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Record weight'), findsNothing);
    expect(find.text('Copy ID'), findsOneWidget);
  });

  testWidgets('planning home retries after a network failure', (tester) async {
    final api = PlanningFixture()..offline = true;
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(home: FarmPlanningHome(controller: controller)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    api.offline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('সবুজ খামার'), findsOneWidget);
    expect(find.text('দুগ্ধ বিভাগ'), findsWidgets);
  });

  testWidgets('identifier search filters the animal list', (tester) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(home: RegistryScreen(controller: controller, farms: false)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find animal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'RF-123');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      api.calls.any((c) => c.$2 == '/animal-identifiers/search?value=RF-123'),
      isTrue,
    );
    expect(find.text('গাভী ১'), findsOneWidget);
  });

  testWidgets('farm-wide schedule pages through authorized sections', (
    tester,
  ) async {
    final api = PlanningFixture()..schedulePaged = true;
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FarmAllCareScheduleScreen(
          controller: controller,
          sections: [
            {'id': 'section-1', 'name': 'Dairy'},
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('First schedule'), findsOneWidget);
    await tester.ensureVisible(find.text('Next'));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Second schedule'), findsOneWidget);
    expect(
      api.calls.any((c) => c.$2.endsWith('care-schedule?cursor=next')),
      isTrue,
    );
  });

  testWidgets(
    'farm location can be changed without retaining old location IDs',
    (tester) async {
      final api = PlanningFixture()..siteHasUnion = true;
      final controller = await planningController(api, AppLanguage.english);
      await tester.pumpWidget(
        MaterialApp(home: FarmPlanningHome(controller: controller)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit farm'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change union').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'New');
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New union'));
      await tester.pumpAndSettle();
      final put = api.calls.firstWhere((c) => c.$1 == 'PUT');
      expect(put.$2, '/site');
      expect(put.$3?['unionId'], 'new-union');
      expect(put.$3?['divisionId'], isNull);
      expect(put.$3?['villageId'], isNull);
    },
  );

  testWidgets('vet cannot edit the section profile', (tester) async {
    final controller = await planningController(
      PlanningFixture(role: 'VET'),
      AppLanguage.english,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FarmOperationScreen(
          controller: controller,
          farmId: 'section-1',
          page: 'profile',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Section details'), findsOneWidget);
  });

  testWidgets('task creation links an animal and assignee', (tester) async {
    final api = PlanningFixture();
    final controller = await planningController(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FarmOperationScreen(
          controller: controller,
          farmId: 'section-1',
          page: 'tasks',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add record'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Check water');
    final save = find.text('Save');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final post = api.calls.firstWhere((c) => c.$1 == 'POST');
    expect(post.$2, '/farm-ops/farms/section-1/tasks');
    expect(post.$3?['title'], 'Check water');
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in [AppLanguage.bengali, AppLanguage.english]) {
        testWidgets('planning visuals $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = await planningController(
            PlanningFixture(),
            language,
          );
          final boundary = GlobalKey();
          final pages = <String, Widget>{
            'home': FarmPlanningHome(controller: controller),
            'section': FarmSectionScreen(
              controller: controller,
              farmId: 'section-1',
              name: 'দুগ্ধ বিভাগ',
            ),
            'profile': AnimalProfileScreen(
              controller: controller,
              animalId: 'animal-1',
              farmId: 'section-1',
            ),
            'tasks': FarmOperationScreen(
              controller: controller,
              farmId: 'section-1',
              page: 'tasks',
            ),
            'all-schedules': FarmAllCareScheduleScreen(
              controller: controller,
              sections: [
                {'id': 'section-1', 'name': 'দুগ্ধ বিভাগ'},
              ],
            ),
            'schedule': FarmCareScheduleScreen(
              controller: controller,
              farmId: 'section-1',
            ),
          };
          for (final page in pages.entries) {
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
                home: page.value,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: page.key);
            if (const bool.fromEnvironment('PD_CAPTURE_FARM')) {
              await expectLater(
                find.byKey(boundary),
                matchesGoldenFile(
                  '../../reports/farm-planning-visual/${page.key}-$width-${brightness.name}-${language.name}.png',
                ),
              );
            }
          }
          // Capture the record form as well as the read-only pages.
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
              home: AnimalProfileScreen(
                controller: controller,
                animalId: 'animal-1',
                farmId: 'section-1',
              ),
            ),
          );
          await tester.pumpAndSettle();
          final add = find.text(
            language == AppLanguage.bengali
                ? 'পরিচর্যার নথি যোগ'
                : 'Add care or milk record',
          );
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('PD_CAPTURE_FARM')) {
            await expectLater(
              find.byKey(boundary),
              matchesGoldenFile(
                '../../reports/farm-planning-visual/care-type-$width-${brightness.name}-${language.name}.png',
              ),
            );
          }
          await tester.tap(find.byType(DropdownButtonFormField<String>));
          await tester.pumpAndSettle();
          await tester.tap(
            find
                .text(
                  language == AppLanguage.bengali
                      ? 'দেওয়া টিকা'
                      : 'Vaccination given',
                )
                .last,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(language == AppLanguage.bengali ? 'সংরক্ষণ' : 'Save'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('PD_CAPTURE_FARM')) {
            await expectLater(
              find.byKey(boundary),
              matchesGoldenFile(
                '../../reports/farm-planning-visual/care-vaccine-$width-${brightness.name}-${language.name}.png',
              ),
            );
          }
          await tester.tap(
            find.text(language == AppLanguage.bengali ? 'বাতিল' : 'Cancel'),
          );
          await tester.pumpAndSettle();
          final setup = find.text(
            language == AppLanguage.bengali ? 'পরিচর্যা সেটআপ' : 'Care setup',
          );
          await tester.ensureVisible(setup);
          await tester.tap(setup);
          await tester.pumpAndSettle();
          await tester.tap(find.byType(DropdownButtonFormField<String>));
          await tester.pumpAndSettle();
          await tester.tap(
            find
                .text(language == AppLanguage.bengali ? 'টিকা' : 'Vaccination')
                .last,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(language == AppLanguage.bengali ? 'সংরক্ষণ' : 'Save'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('PD_CAPTURE_FARM')) {
            await expectLater(
              find.byKey(boundary),
              matchesGoldenFile(
                '../../reports/farm-planning-visual/care-setup-$width-${brightness.name}-${language.name}.png',
              ),
            );
          }
        });
      }
    }
  }
}
