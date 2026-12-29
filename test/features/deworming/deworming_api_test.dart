import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/features/deworming/data/deworming_api.dart';
import 'package:pranidoctor_user/features/deworming/data/models/models.dart';
import 'package:pranidoctor_user/features/deworming/state/deworming_providers.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
  @override
  Future<void> clear() async {}
}

Map<String, dynamic> _fixture(String name) => Map<String, dynamic>.from(
  jsonDecode(File('test/fixtures/deworming/$name.json').readAsStringSync())
      as Map,
);

void main() {
  test(
    'typed calls use authenticated mobile routes and fixture responses',
    () async {
      final calls = <(String, Uri, Map<String, dynamic>?, String?)>[];
      final auth = AuthApi(
        baseUrl: '',
        storage: _Tokens(),
        transport: (method, path, body, token) async {
          final uri = Uri.parse(path);
          calls.add((method, uri, body, token));
          final endpoint = uri.path.split('/').last;
          final name = switch (endpoint) {
            'setup' => method == 'PUT' ? 'setup-put' : 'setup',
            'events' => method == 'POST' ? 'events-post' : 'events-get',
            'history' => method == 'POST' ? 'history-post' : 'history',
            'complete' => 'care-task',
            'animal-test-1' when uri.path.startsWith('/care/') => 'care-get',
            _ => endpoint,
          };
          return _fixture(name);
        },
      );
      final api = DewormingApi(auth);
      const id = 'animal-test-1';
      await api.getSetup(id);
      await api.putSetup(id, DewormDeclaration.noneGiven);
      await api.getPlan(id);
      final products = await api.getProducts(
        id,
        'item-test-1',
        excludeProductIds: ['product-old'],
        weightKg: 12,
      );
      expect(products.brands.first.priceAsOfKey, isNotNull);
      await api.getWithdrawal(
        id,
        DewormWithdrawalIntent.slaughter,
        onKey: '2026-12-20',
      );
      await api.getEvents(id);
      final event = DewormEventInput.fromJson(
        Map<String, dynamic>.from(_fixture('events-post')['data'] as Map),
      );
      await api.postEvent(id, event);
      await api.getHistory(id);
      await api.postHistory(
        id,
        DewormHistoryInput(targetCode: event.targetCode),
      );
      expect((await api.getCare(id)).tasks.single.id, 'DEWORM:item-test-1');
      final input = DewormCompletionInput.fromJson(
        Map<String, dynamic>.from(_fixture('care-task')['request'] as Map),
      );
      expect((await api.completeTask(id, input)).completed, isTrue);
      expect(calls.map((c) => c.$1), [
        'GET',
        'PUT',
        'GET',
        'GET',
        'GET',
        'GET',
        'POST',
        'GET',
        'POST',
        'GET',
        'POST',
      ]);
      expect(calls.every((c) => c.$4 == 'test-token'), isTrue);
      expect(calls[1].$3, {'historyDeclaration': 'NONE_GIVEN'});
      expect(calls[3].$2.queryParameters, {
        'itemId': 'item-test-1',
        'excludeProductIds': 'product-old',
        'weightKg': '12',
      });
      expect(calls[4].$2.queryParameters, {
        'intent': 'SLAUGHTER',
        'on': '2026-12-20',
      });
      expect(calls.last.$2.path, '/care/animals/animal-test-1/tasks/complete');
      expect(
        () => auth.dewormingRequest('GET', '/deworming/records/test'),
        throwsArgumentError,
      );
      await expectLater(api.getPlan('../other'), throwsArgumentError);
      auth.dispose();
    },
  );

  test('providers share the signed-in transport and use value keys', () async {
    var calls = 0;
    final auth = AuthApi(
      baseUrl: '',
      storage: _Tokens(),
      transport: (method, path, body, token) async {
        calls++;
        final endpoint = Uri.parse(path).path.split('/').last;
        return _fixture(endpoint);
      },
    );
    final container = ProviderContainer(
      overrides: [dewormAuthApiProvider.overrideWithValue(auth)],
    );
    final subscription = container.listen(
      dewormBrandsProvider(
        'item-test-1',
        ['old'],
        12,
        animalId: 'animal-test-1',
      ),
      (_, _) {},
    );
    final first = await container.read(
      dewormBrandsProvider(
        'item-test-1',
        ['old'],
        12,
        animalId: 'animal-test-1',
      ).future,
    );
    expect(first.brands, isNotEmpty);
    expect(calls, 1);
    await container.read(dewormPlanProvider('animal-test-1').future);
    await container.read(dewormHistoryProvider('animal-test-1').future);
    await container.read(
      dewormWithdrawalProvider(
        'animal-test-1',
        DewormWithdrawalIntent.slaughter,
      ).future,
    );
    subscription.close();
    container.dispose();
    auth.dispose();
  });
}
