import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class WalletFixtureApi extends AuthApi {
  WalletFixtureApi()
    : super(baseUrl: 'https://example.invalid', storage: SecureTokenStorage());
  @override
  Future<Map<String, dynamic>> telemedRequest(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path.contains('cursor=')) {
      return {'balanceBdt': '1500.00', 'transactions': [], 'nextCursor': null};
    }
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
        {
          'id': 'topup1',
          'kind': 'CREDIT',
          'reason': 'TOPUP',
          'amountBdt': '1500.00',
          'balanceAfterBdt': '1500.00',
          'createdAt': '2026-12-18T08:00:00Z',
        },
      ],
    };
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await font.load();
    try {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    } catch (_) {}
  });
  for (final width in [320.0, 360.0, 393.0, 720.0]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final english in [false, true]) {
        final scale = english ? 1.0 : 1.3;
        final name =
            'wallet_${width.toInt()}_${brightness.name}_${english ? 'en' : 'bn13'}';
        testWidgets(name, (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final api = WalletFixtureApi();
          addTearDown(api.dispose);
          final boundary = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 800),
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: boundary,
                  child: UserWalletScreen(
                    api: api,
                    language: english
                        ? AppLanguage.english
                        : AppLanguage.bengali,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('৳1500.00'), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('CAPTURE_WALLET')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('test/evidence/wallet');
              await dir.create(recursive: true);
              await File('${dir.path}/$name.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.tap(find.text(english ? 'Refund' : 'টাকা ফেরত'));
          await tester.pumpAndSettle();
          expect(
            find.text(english ? 'Transaction details' : 'লেনদেনের বিস্তারিত'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
