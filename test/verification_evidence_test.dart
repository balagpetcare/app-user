// Visual + layout verification harness for the end-user app.
//
// Every variant renders a real screen through the production theme and asserts
// that no Flutter exception (including RenderFlex overflow) was thrown. When run
// with --dart-define=CAPTURE_VERIFICATION=true the same runs write PNG evidence.
//
//   flutter test test/verification_evidence_test.dart \
//     --dart-define=CAPTURE_VERIFICATION=true \
//     --dart-define=VERIFICATION_OUT=../reports/agent-work/flutter-verification/screenshots/app-user
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';
import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureEnabled = bool.fromEnvironment('CAPTURE_VERIFICATION');
const _outDir = String.fromEnvironment(
  'VERIFICATION_OUT',
  defaultValue:
      '../reports/agent-work/flutter-verification/screenshots/app-user',
);

const _widths = <double>[320, 360, 393, 720];
const _narrowWidths = <double>[320, 393];

class _MemoryStore implements TokenStore {
  String? access = 'access-token';
  String? refresh = 'refresh-token';
  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }

  @override
  Future<String?> readAccessToken() async => access;
  @override
  Future<String?> readRefreshToken() async => refresh;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }
}

/// Fixture API. Shaped exactly like the verified mobile contracts so the
/// production parsers run unchanged.
class _FixtureApi extends AuthApi {
  _FixtureApi({this.emptyDoctors = false, this.failDoctors = false})
    : super(baseUrl: 'http://test.invalid', storage: _MemoryStore());

  final bool emptyDoctors;
  final bool failDoctors;

  @override
  Future<Map<String, dynamic>> dashboardContext() async => {
    'farmSummary': {'animalCount': 12, 'activeAnimalCount': 10},
  };

  @override
  Future<Map<String, dynamic>> unreadNotifications() async => {'count': 2};

  @override
  Future<Map<String, dynamic>> notifications({
    int offset = 0,
    int limit = 20,
  }) async => {
    'items': [
      {
        'id': 'n1',
        'title': 'ভিজিটের সময় নির্ধারিত হয়েছে',
        'body': 'আগামীকাল সকাল ১০টায় খামার ভিজিট।',
        'readAt': null,
      },
      {
        'id': 'n2',
        'title': 'পরামর্শের টাকা ওয়ালেটে ফেরত এসেছে',
        'body': '৳৫০০ আপনার ওয়ালেটে যোগ হয়েছে।',
        'readAt': '2026-12-18T08:00:00Z',
      },
    ],
    'total': 2,
  };

  @override
  Future<Map<String, dynamic>> telemedRequest(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path.contains('/wallet/transactions')) {
      return {
        'balanceBdt': '1500.00',
        'nextCursor': null,
        'transactions': [
          {
            'id': 'refund1',
            'kind': 'CREDIT',
            'reason': 'REFUND',
            'amountBdt': '500.00',
            'balanceAfterBdt': '1500.00',
            'createdAt': '2026-12-20T08:00:00Z',
          },
          {
            'id': 'payment1',
            'kind': 'DEBIT',
            'reason': 'PAYMENT',
            'amountBdt': '500.00',
            'balanceAfterBdt': '1000.00',
            'createdAt': '2026-12-19T08:00:00Z',
          },
        ],
      };
    }
    return const {};
  }

  @override
  Future<Map<String, dynamic>> doctorReviews(String id, int offset) async => {
    'reviews': [
      {
        'rating': 5,
        'comment': 'খুব ভালো পরামর্শ দিয়েছেন।',
        'createdAt': '2026-12-10T08:00:00Z',
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> publicDoctorProfile(
    String id, {
    bool slots = false,
    String? species,
  }) async {
    if (slots) {
      return {
        'slots': ['2026-12-22T10:00:00Z', '2026-12-22T15:00:00Z'],
      };
    }
    return {
      'name': 'ডা. মাহমুদুল হাসান',
      'specialization': 'গবাদি পশু ও পোষা প্রাণীর মেডিসিন',
      'rating': 4.8,
      'ratingCount': 126,
      'online': true,
      'scheduledEnabled': true,
      'hasHours': true,
      'instantAvailable': true,
      'areas': [
        {'nameBn': 'মিরপুর, ঢাকা', 'nameEn': 'Mirpur, Dhaka'},
      ],
      'services': [
        {
          'id': 'svc-1',
          'title': 'অনলাইন পরামর্শ',
          'description': 'ভিডিও বা চ্যাটে পরামর্শ নিন।',
          'priceBdt': 500,
          'durationMinutes': 20,
          'mode': 'ONLINE_CONSULTATION',
          'species': {'code': 'cattle', 'labelBn': 'গবাদি পশু'},
          'bookingModes': ['ONLINE_CONSULTATION'],
          'includes': ['রোগ নির্ণয়', 'চিকিৎসা পরিকল্পনা'],
          'images': <String>[],
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> serviceCategories() async => {
    'categories': <Map<String, dynamic>>[],
  };

  /// The directory screen reads the search route; the rows are the fixture doctors below.
  @override
  Future<Map<String, dynamic>> searchProviders(
    Map<String, String> query,
  ) async {
    final data = await doctorDirectory();
    final rows = (data['doctors'] as List).cast<Map<String, dynamic>>();
    return {
      'items': [
        for (final row in rows)
          {
            'kind': 'DOCTOR',
            'id': row['id'],
            'name': row['name'],
            'subtitle': row['degreeOrQualification'],
            'specialization': row['serviceType'],
            'verified': true,
            'experienceYears': 8,
            'rating': {'avg': 4.8, 'count': 126},
            'fees': {'visit': num.parse(row['fee'] as String)},
            'isOnline': true,
            'acceptsHomeVisit': row['homeVisit'] == true,
            'acceptsOnline': row['onlineConsultation'] == true,
            'acceptsEmergency': row['emergency'] == true,
            'areas': [
              {'name': row['areaText'], 'nameBn': row['areaText']},
            ],
            'areaCount': 1,
          },
      ],
      'meta': {
        'total': rows.length,
        'hasMore': false,
        'counts': {'DOCTOR': rows.length},
      },
    };
  }

  @override
  Future<Map<String, dynamic>> doctorDirectory({
    int offset = 0,
    int limit = 20,
    String? areaId,
    String? animalType,
    String? serviceCategoryId,
    bool? homeVisit,
    bool? emergency,
    bool? onlineConsultation,
  }) async {
    if (failDoctors) throw const ApiException('No internet connection.');
    final doctors = <Map<String, dynamic>>[
      {
        'id': 'doctor-1',
        'name': 'ডা. মাহমুদুল হাসান',
        'degreeOrQualification': 'DVM, Bangladesh Agricultural University',
        'serviceType': 'গবাদি পশু ও পোষা প্রাণী',
        'areaText': 'মিরপুর, ঢাকা',
        'fee': '500',
        'homeVisit': true,
        'emergency': true,
        'onlineConsultation': true,
      },
      {
        'id': 'doctor-2',
        'name': 'ডা. নুসরাত জাহান',
        'degreeOrQualification': 'DVM, Chattogram Veterinary College',
        'serviceType': 'পোল্ট্রি ও ডেইরি',
        'areaText': 'সাভার, ঢাকা',
        'fee': '400',
        'onlineConsultation': true,
      },
    ];
    return {
      'doctors': emptyDoctors ? <Map<String, dynamic>>[] : doctors,
      'pagination': {
        'total': emptyDoctors ? 0 : doctors.length,
        'hasMore': false,
      },
    };
  }
}

class _GuestApi extends AuthApi {
  _GuestApi() : super(baseUrl: 'http://test.invalid', storage: _MemoryStore());
}

const _member = AuthUser(
  id: 'customer-1',
  name: 'রহিম উদ্দিন',
  phone: '01700000000',
  email: 'rahim@example.com',
  area: 'সাভার, ঢাকা',
  locale: 'bn-BD',
  profileComplete: true,
  address: {'line1': 'বাড়ি ১২, রোড ৪', 'postalCode': '1340'},
);

Future<AppController> _controller({
  required AppLanguage language,
  required AppAppearance appearance,
  AuthUser? user,
  AuthApi? api,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final controller = AppController(prefs, authApi: api ?? _GuestApi());
  controller.language = language;
  controller.appearance = appearance;
  controller.user = user;
  return controller;
}

class _Variant {
  const _Variant(this.width, this.brightness, this.language);
  final double width;
  final Brightness brightness;
  final AppLanguage language;

  bool get english => language == AppLanguage.english;
  double get textScale => english ? 1.0 : 1.3;
  String get suffix =>
      '${width.toInt()}_${brightness.name}_${english ? 'en' : 'bn13'}';
}

final List<_Variant> _fullMatrix = [
  for (final width in _widths)
    for (final brightness in Brightness.values)
      for (final language in AppLanguage.values)
        _Variant(width, brightness, language),
];

final List<_Variant> _narrowMatrix = [
  for (final width in _narrowWidths)
    for (final brightness in Brightness.values)
      for (final language in AppLanguage.values)
        _Variant(width, brightness, language),
];

Future<void> _loadFonts() async {
  final bengali = FontLoader('NotoSansBengali')
    ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
  await bengali.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
  _Variant variant,
) async {
  if (!_captureEnabled) return;
  await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    await dir.create(recursive: true);
    await File('${dir.path}/${name}_${variant.suffix}.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// Pumps the real app shell (own theme, locale, routing) at the variant size.
Future<GlobalKey> _pumpShell(
  WidgetTester tester,
  _Variant variant,
  AppController controller,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(variant.width, 800);
  tester.platformDispatcher.textScaleFactorTestValue = variant.textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: PraniDoctorUserApp(controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

/// Pumps a single screen through the production theme and locale.
Future<GlobalKey> _pumpScreen(
  WidgetTester tester,
  _Variant variant,
  Widget screen, {
  double keyboardInset = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(variant.width, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PraniDoctorUserApp.themeFor(variant.brightness),
        locale: Locale(variant.english ? 'en' : 'bn'),
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(variant.width, 800),
            textScaler: TextScaler.linear(variant.textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
          ),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  group('shell navigation', () {
    for (final variant in _fullMatrix) {
      final english = variant.english;
      testWidgets('shell tabs ${variant.suffix}', (tester) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
          api: _FixtureApi(),
        );
        final boundary = await _pumpShell(tester, variant, controller);
        expect(
          MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first))
              .scale(10),
          closeTo(10 * variant.textScale, 0.01),
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'home_guest', variant);

        Future<void> tab(int index, String name) async {
          // The services destination renders a painted control instead of an
          // Icon, so navigate by the shared destination label every item has.
          await tester.tap(
            find.descendant(
              of: find.byType(BottomAppNavigation),
              matching: find.text(
                T.of(variant.language, BottomAppNavigation.labels[index]),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$name overflow');
          await _capture(tester, boundary, name, variant);
        }

        await tab(1, 'farm_guest');
        await tab(2, 'services_guest');
        await tab(3, 'inbox_guest');
        await tab(4, 'shop_guest');
        await tab(0, 'home_guest_return');

        await tester.tap(find.byTooltip(english ? 'Menu' : 'মেনু'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'drawer overflow');
        await _capture(tester, boundary, 'drawer_guest', variant);
      });
    }
  });

  group('account signed in', () {
    for (final variant in _narrowMatrix) {
      testWidgets('signed in home and inbox ${variant.suffix}', (tester) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
          user: _member,
          api: _FixtureApi(),
        );
        final boundary = await _pumpShell(tester, variant, controller);
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'home_member', variant);
        await tester.tap(
          find.descendant(
            of: find.byType(BottomAppNavigation),
            matching: find.text(
              T.of(variant.language, BottomAppNavigation.labels[3]),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'inbox overflow');
        await _capture(tester, boundary, 'inbox_member', variant);
      });
    }
  });

  group('account screens', () {
    for (final variant in _narrowMatrix) {
      testWidgets('profile and settings ${variant.suffix}', (tester) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
        );
        var boundary = await _pumpScreen(
          tester,
          variant,
          ProfileScreen(controller: controller),
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'profile_guest', variant);

        boundary = await _pumpScreen(
          tester,
          variant,
          SettingsScreen(controller: controller),
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'settings', variant);
      });

      testWidgets('authentication ${variant.suffix}', (tester) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
        );
        var boundary = await _pumpScreen(
          tester,
          variant,
          AuthScreen(controller: controller),
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'auth_signin', variant);

        boundary = await _pumpScreen(
          tester,
          variant,
          AuthScreen(controller: controller, initialRegister: true),
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'auth_register', variant);
      });

      testWidgets('authentication validation ${variant.suffix}', (
        tester,
      ) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
        );
        final boundary = await _pumpScreen(
          tester,
          variant,
          AuthScreen(controller: controller),
        );
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'validation overflow');
        await _capture(tester, boundary, 'auth_validation', variant);
      });
    }
  });

  group('service surfaces', () {
    for (final variant in _narrowMatrix) {
      testWidgets('doctor directory ${variant.suffix}', (tester) async {
        var boundary = await _pumpScreen(
          tester,
          variant,
          DoctorDirectory(language: variant.language, api: _FixtureApi()),
        );
        expect(tester.takeException(), isNull, reason: 'directory overflow');
        await _capture(tester, boundary, 'doctor_directory', variant);

        boundary = await _pumpScreen(
          tester,
          variant,
          DoctorDirectory(
            language: variant.language,
            api: _FixtureApi(emptyDoctors: true),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'empty overflow');
        await _capture(tester, boundary, 'doctor_directory_empty', variant);

        boundary = await _pumpScreen(
          tester,
          variant,
          DoctorDirectory(
            language: variant.language,
            api: _FixtureApi(failDoctors: true),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'error overflow');
        await _capture(tester, boundary, 'doctor_directory_error', variant);
      });

      testWidgets('doctor profile ${variant.suffix}', (tester) async {
        final boundary = await _pumpScreen(
          tester,
          variant,
          DoctorProfileScreen(
            api: _FixtureApi(),
            language: variant.language,
            doctorId: 'doctor-1',
          ),
        );
        expect(tester.takeException(), isNull, reason: 'profile overflow');
        await _capture(tester, boundary, 'doctor_profile', variant);
      });

      testWidgets('wallet ${variant.suffix}', (tester) async {
        final boundary = await _pumpScreen(
          tester,
          variant,
          UserWalletScreen(api: _FixtureApi(), language: variant.language),
        );
        expect(tester.takeException(), isNull, reason: 'wallet overflow');
        await _capture(tester, boundary, 'wallet', variant);
      });

      testWidgets('telemedicine hub ${variant.suffix}', (tester) async {
        final boundary = await _pumpScreen(
          tester,
          variant,
          TelemedicineHub(
            language: variant.language,
            onDoctors: () {},
            onAppointments: () {},
            onMessages: () {},
            onScan: () {},
          ),
        );
        expect(tester.takeException(), isNull, reason: 'hub overflow');
        await _capture(tester, boundary, 'telemedicine_hub', variant);
      });
    }
  });

  group('keyboard overlap', () {
    for (final variant in _narrowMatrix) {
      testWidgets('sign in with keyboard open ${variant.suffix}', (
        tester,
      ) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
        );
        final boundary = await _pumpScreen(
          tester,
          variant,
          AuthScreen(controller: controller),
          keyboardInset: variant.width * 0.42,
        );
        expect(tester.takeException(), isNull, reason: 'keyboard overflow');
        // The primary action must stay on screen and reachable.
        final submit = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(FilledButton),
        );
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        final rect = tester.getRect(submit);
        expect(rect.bottom, lessThanOrEqualTo(800 - variant.width * 0.42));
        await _capture(tester, boundary, 'auth_keyboard', variant);
      });
    }
  });

  group('navigation accessibility', () {
    for (final variant in [
      const _Variant(320, Brightness.light, AppLanguage.bengali),
      const _Variant(393, Brightness.dark, AppLanguage.english),
    ]) {
      testWidgets('destination semantics ${variant.suffix}', (tester) async {
        final handle = tester.ensureSemantics();
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
        );
        await _pumpShell(tester, variant, controller);
        // A tab label can also appear in the page body (the home has a "Shop" shortcut), so the
        // finder is scoped to the bar itself.
        Finder destination(String label) => find
            .descendant(
              of: find.byType(BottomAppNavigation),
              matching: find.bySemanticsLabel(label),
            )
            .first;
        for (
          var index = 0;
          index < BottomAppNavigation.labels.length;
          index++
        ) {
          final label = T.of(
            variant.language,
            BottomAppNavigation.labels[index],
          );
          final node = tester.getSemantics(destination(label));
          expect(
            node.flagsCollection.isButton,
            isTrue,
            reason: '$label is not exposed as a button',
          );
          expect(
            node.flagsCollection.isSelected,
            index == 0 ? ui.Tristate.isTrue : ui.Tristate.isFalse,
            reason: '$label selection state is wrong',
          );
        }
        // Touch targets: every app-bar icon button and destination is >= 48dp
        // on at least one axis.
        for (final element in find.byType(IconButton).evaluate()) {
          final size = tester.getSize(
            find.byElementPredicate((e) => e == element),
          );
          expect(
            size.height >= 48 || size.width >= 48,
            isTrue,
            reason: 'icon button below 48dp: $size',
          );
          final button = element.widget as IconButton;
          expect(
            (button.tooltip ?? '').isNotEmpty,
            isTrue,
            reason: 'icon button without an accessible label',
          );
        }
        for (
          var index = 0;
          index < BottomAppNavigation.labels.length;
          index++
        ) {
          final label = T.of(
            variant.language,
            BottomAppNavigation.labels[index],
          );
          final size = tester.getSize(destination(label));
          expect(
            size.height,
            greaterThanOrEqualTo(48),
            reason: '$label target',
          );
        }
        handle.dispose();
      });
    }
  });

  group('farm ration picker', () {
    for (final variant in _fullMatrix) {
      testWidgets('ration picker ${variant.suffix}', (tester) async {
        final controller = await _controller(
          language: variant.language,
          appearance: variant.brightness == Brightness.dark
              ? AppAppearance.dark
              : AppAppearance.light,
          api: _FixtureApi(),
        );
        final api = FixtureFarmDataSource('default');
        final resolved = await FarmTab.resolve(api);
        final scope = FarmScope(
          controller: controller,
          api: api,
          site: resolved.site,
          section: resolved.section,
        );
        final boundary = await _pumpScreen(
          tester,
          variant,
          FarmAnimalRationPage(scope: scope, animalId: ''),
        );
        expect(tester.takeException(), isNull, reason: 'picker overflow');
        expect(find.byType(PdSectionTitle), findsOneWidget);
        // Search and the group chips are the picker's two controls.
        expect(find.byType(PdSearchField), findsOneWidget);
        expect(find.byType(PdChoiceChip), findsWidgets);
        // A row is a full 48dp touch target.
        final row = tester.getSize(find.byType(PdAnimalTile).first);
        expect(row.height, greaterThanOrEqualTo(48), reason: 'row target');
        await _capture(tester, boundary, 'farm_ration_picker', variant);
      });
    }
  });
}
