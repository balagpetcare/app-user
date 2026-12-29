// Screenshot matrix for the dynamic customer onboarding screen (S7).
//
// Renders the production screen with the real app theme at every phone width,
// in light/dark, in Bengali at 1.3x text scale and English at 1.0x. Every
// variant is rendered and size-checked; PNG evidence is written when run with:
//
//   flutter test test/onboarding_screenshot_test.dart \
//     --dart-define=CAPTURE_VERIFICATION=true \
//     --dart-define=VERIFICATION_OUT=../docs/audits/screens-2026-12-28/app-user
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/onboarding/onboarding_screen.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

const _captureEnabled = bool.fromEnvironment('CAPTURE_VERIFICATION');
const _outDir = String.fromEnvironment(
  'VERIFICATION_OUT',
  defaultValue: '../docs/audits/screens-2026-12-28/app-user',
);

const _widths = <double>[320, 360, 393, 720];

const _green = Color(0xFF087F5B);
const _darkGreen = Color(0xFF064E3B);
const _gold = Color(0xFFEABF42);

/// Mirrors `PraniDoctorUserApp.themeFor` (main.dart) so this harness stays
/// independent of unrelated in-progress files in the app shell.
ThemeData _userTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: _green,
    brightness: brightness,
    primary: dark ? const Color(0xFF6BD6A7) : _green,
    primaryContainer: dark ? const Color(0xFF164D3C) : const Color(0xFFDDEFE6),
    onPrimaryContainer: dark ? const Color(0xFFB5E9D1) : _darkGreen,
    secondary: dark ? const Color(0xFFECCB69) : _gold,
    surface: dark ? const Color(0xFF17231F) : Colors.white,
    error: dark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? const Color(0xFF101A16)
        : const Color(0xFFF7FAF8),
    fontFamily: 'NotoSansBengali',
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    dividerColor: scheme.outlineVariant,
  );
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      bodySmall: text.bodySmall?.copyWith(height: 1.5, letterSpacing: 0),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.5, letterSpacing: 0),
      bodyLarge: text.bodyLarge?.copyWith(height: 1.5, letterSpacing: 0),
    ),
  );
}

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

Map<String, dynamic> _label(String bn, String en) => {'bn': bn, 'en': en};

Map<String, dynamic> _definition() => {
  'workflowKey': 'customer_context_v1',
  'version': 1,
  'app': 'USER',
  'steps': [
    {
      'id': 'context',
      'type': 'single_choice',
      'required': true,
      'label': _label(
        'আপনি কী ধরনের ব্যবহারকারী?',
        'Which type of user are you?',
      ),
      'help': _label(
        'পরে যেকোনো সময় বদলাতে পারবেন।',
        'You can change this later.',
      ),
      'options': ['PET', 'FARM', 'BOTH'],
      'optionLabels': {
        'PET': _label('পোষা প্রাণীর মালিক', 'Pet owner'),
        'FARM': _label('খামারি', 'Farmer'),
        'BOTH': _label('দুটোই', 'Both'),
      },
    },
    {
      'id': 'pet_kinds',
      'type': 'multi_choice',
      'required': true,
      'condition': {
        'field': 'context',
        'in': ['PET', 'BOTH'],
      },
      'label': _label(
        'আপনার কোন কোন পোষা প্রাণী আছে?',
        'Which pets do you have?',
      ),
      'options': ['DOG', 'CAT', 'BIRD', 'OTHER'],
      'optionLabels': {
        'DOG': _label('কুকুর', 'Dog'),
        'CAT': _label('বিড়াল', 'Cat'),
        'BIRD': _label('পাখি', 'Bird'),
        'OTHER': _label('অন্যান্য', 'Other'),
      },
    },
  ],
};

AuthApi _api() => AuthApi(
  baseUrl: '',
  storage: _Store(),
  transport: (method, path, body, token) async {
    if (method == 'GET') {
      return {
        'data': {'definition': _definition(), 'progress': null},
      };
    }
    if (method == 'PUT') {
      final match = RegExp(
        r'^/onboarding/customer_context_v1/answers/([A-Za-z0-9_]+)$',
      ).firstMatch(path);
      return {
        'data': {
          'status': 'IN_PROGRESS',
          'answers': [
            {'stepId': match?.group(1), 'value': body?['value']},
          ],
        },
      };
    }
    return {
      'data': {'status': 'COMPLETED', 'answers': const []},
    };
  },
);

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

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  if (!_captureEnabled) return;
  await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    await dir.create(recursive: true);
    await File('${dir.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

String _suffix(double width, Brightness brightness, bool bn) =>
    '${width.toInt()}_${brightness.name}_${bn ? 'bn' : 'en'}';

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

  for (final width in _widths) {
    for (final brightness in Brightness.values) {
      for (final bn in [true, false]) {
        testWidgets(
          'onboarding $width ${brightness.name} ${bn ? 'bn' : 'en'}',
          (tester) async {
            final textScale = bn ? 1.3 : 1.0;
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width, 800);
            tester.platformDispatcher.textScaleFactorTestValue = textScale;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            final boundary = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(
                key: boundary,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: _userTheme(brightness),
                  locale: Locale(bn ? 'bn' : 'en'),
                  home: MediaQuery(
                    data: MediaQueryData(
                      size: Size(width, 800),
                      textScaler: TextScaler.linear(textScale),
                    ),
                    child: DynamicOnboardingPage(
                      api: _api(),
                      bengali: bn,
                      onFinished: (context, {required completed}) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Select "Pet owner" so the single-choice card shows its selected state.
            await tester.tap(
              find.text(bn ? 'পোষা প্রাণীর মালিক' : 'Pet owner'),
            );
            await tester.pump();
            await _capture(
              tester,
              boundary,
              'onboarding_${_suffix(width, brightness, bn)}_context_selected',
            );

            // Advance to the multi-choice step and toggle one pet.
            await tester.tap(find.text(bn ? 'চালিয়ে যান' : 'Continue'));
            await tester.pumpAndSettle();
            await tester.tap(find.text(bn ? 'বিড়াল' : 'Cat'));
            await tester.pump();
            await _capture(
              tester,
              boundary,
              'onboarding_${_suffix(width, brightness, bn)}_pet_multi',
            );

            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
