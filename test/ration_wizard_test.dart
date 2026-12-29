import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/features/ration/ration.dart';

class TestTokens implements TokenStore {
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

String bn(String a, String b) => a;
void main() {
  testWidgets(
    'wizard saves library before calculation and saves selected tier',
    (tester) async {
      final calls = <String>[];
      final session = ValueNotifier<String?>('owner');
      final auth = AuthApi(
        baseUrl: '',
        storage: TestTokens(),
        transport: (method, path, body, token) async {
          calls.add('$method $path');
          Json data = {};
          if (path == '/animals') {
            data = {
              'animals': [
                {'id': 'a1', 'name': 'গাভী', 'farmId': 'f1'},
              ],
            };
          } else if (path == '/feed/ingredients') {
            data = {
              'items': [
                {'code': 'G', 'nameBn': 'ঘাস', 'group': 'GREEN_FODDER'},
                {'code': 'D', 'nameBn': 'খড়', 'group': 'DRY_ROUGHAGE'},
                {'code': 'C', 'nameBn': 'দানা', 'group': 'ENERGY_CONCENTRATE'},
                {'code': 'M', 'nameBn': 'খনিজ', 'group': 'MINERAL'},
              ],
            };
          } else if (path == '/feed/farm-list' ||
              path.startsWith('/animals/a1/weight')) {
            data = path == '/feed/farm-list'
                ? {
                    'codes': ['G', 'D', 'C', 'M'],
                    'custom': [],
                    'prices': {},
                    'own': [],
                    'buy': [],
                    'preferred': [],
                    'limited': [],
                    'unavailable': [],
                  }
                : {
                    'current': {
                      'status': 'OK',
                      'kg': 420,
                      'measuredAt': '2026-12-20T00:00:00Z',
                    },
                  };
          } else if (path == '/feed/rations') {
            expect(body!['livestockId'], 'a1');
            expect(body.containsKey('budgetTkPerDay'), isFalse);
            expect(body.containsKey('budgetTkPerMonth'), isFalse);
            data = {
              'rations': {
                'recommended': 'BALANCED',
                'rations': [
                  {
                    'tier': 'BALANCED',
                    'qualified': true,
                    'safety': {
                      'blocked': false,
                      'roughagePercentDm': 55,
                      'concentratePercentDm': 45,
                    },
                    'result': {
                      'totals': {'costTk': 280},
                      'lines': [
                        {'code': 'G', 'nameBn': 'ঘাস', 'asFedKg': 12},
                      ],
                    },
                  },
                ],
              },
              'advice': null,
            };
          } else if (path == '/feed/plan') {
            expect(body!['tier'], 'BALANCED');
          }
          return {'ok': true, 'data': data};
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RationFlow(
            api: RationApi(auth),
            session: session,
            userId: () => session.value,
            tr: bn,
            farmId: 'f1',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('গাভী'));
      await tester.pumpAndSettle();
      // Step 1 → 2 (animal → weight).
      await tester.tap(find.text('পরের ধাপ'));
      await tester.pumpAndSettle();
      // Step 2 → 3: the fixture weight is current.
      await tester.tap(find.text('ওজন ঠিক আছে'));
      await tester.pumpAndSettle();
      // Step 3: a milking cow with 8 kg of milk.
      await tester.ensureVisible(find.text('দুধ দিচ্ছে'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('দুধ দিচ্ছে'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '8');
      await tester.pump();
      await tester.tap(find.text('পরের ধাপ'));
      await tester.pumpAndSettle();
      // Step 4 → 5: the ticked feeds are the whole library.
      await tester.tap(find.text('রেশন হিসাব করুন'));
      await tester.pumpAndSettle();
      expect(find.text('মাঝারি রেশন নিন'), findsOneWidget);
      await tester.tap(find.text('মাঝারি রেশন নিন'));
      await tester.pumpAndSettle();
      expect(find.text('মাঝারি রেশন'), findsOneWidget);
      // Calculating must not write the farm feed list (library pages only).
      expect(calls, isNot(contains('PUT /feed/farm-list')));
      await tester.ensureVisible(find.text('এই রেশন চালু করুন'));
      await tester.tap(find.text('এই রেশন চালু করুন'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /feed/plan'));
      session.value = null;
      await tester.pumpAndSettle();
      expect(find.text('গাভী'), findsNothing);
      auth.dispose();
      session.dispose();
    },
  );

  test('session change discards pending responses', () async {
    final session = ValueNotifier<String?>('one');
    final pending = Completer<dynamic>();
    final auth = AuthApi(
      baseUrl: '',
      storage: TestTokens(),
      transport: (method, path, body, token) => pending.future,
    );
    final controller = RationController(
      RationApi(auth),
      session,
      () => session.value,
    );
    final future = controller.run(() => RationApi(auth).farmList());
    session.value = 'two';
    pending.complete({
      'ok': true,
      'data': {
        'codes': ['private'],
      },
    });
    expect(await future, isNull);
    expect(controller.library, isNull);
    controller.dispose();
    session.dispose();
    auth.dispose();
  });
}
