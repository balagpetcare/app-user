import 'dart:io';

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
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(await _materialFont().readAsBytes()),
          ),
        ))
        .load();
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets('pet categories $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final boundary = GlobalKey();
          final animals = [
            for (final code in [
              'DOG',
              'CAT',
              'RABBIT',
              'PET_BIRD',
              'REPTILE',
              'OTHER_PET',
            ])
              {
                ...discoveryAnimals.firstWhere((a) => a['code'] == code),
                if (code == 'PET_BIRD')
                  'children': [
                    {
                      'code': 'bird_budgerigar',
                      'bookingSpecies': 'bird_budgerigar',
                      'imageKey': 'bird_budgerigar',
                      'labelBn': 'বাজরিগার',
                      'labelEn': 'Budgerigar',
                    },
                  ],
              },
          ];
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async {
              if (path == '/api/telemed/animal-catalog') {
                return {'species': const []};
              }
              expect(path, '/api/telemed/instant/species');
              return {'species': animals};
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
                api: api,
                language: language,
                pets: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await precacheDiscoveryArt(tester, boundary.currentContext!);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(boundary),
            matchesGoldenFile(
              '../../reports/animal-category-visual/pets-$width-${brightness.name}-${language.name}.png',
            ),
          );
          final bird = find.text(
            language == AppLanguage.bengali ? 'পোষা পাখি' : 'Pet bird',
          );
          await tester.ensureVisible(bird);
          await tester.tap(bird);
          await tester.pumpAndSettle();
          expect(
            find.text(
              language == AppLanguage.bengali
                  ? 'পাখির প্রজাতি'
                  : 'Bird species',
            ),
            findsOneWidget,
          );
        });
      }
    }
  }
}
