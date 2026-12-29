import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

class _Tokens extends TokenStore {
  _Tokens(this.token);
  final String? token;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<String?> readAccessToken() async => token;
}

void main() {
  final calls = <(String, String, Map<String, dynamic>?)>[];

  AuthApi api(String? token) => AuthApi(
    baseUrl: 'https://example.invalid',
    storage: _Tokens(token),
    transport: (method, path, body, _) async {
      calls.add((method, path, body));
      if (path == '/discovery/events') {
        return {
          'success': true,
          'data': {'recorded': 1},
        };
      }
      return {
        'success': true,
        'data': [
          for (var i = 0; i < 12; i++)
            {'id': 'doc$i', 'kind': 'DOCTOR', 'name': 'ডাক্তার $i'},
        ],
        'meta': {'total': 12, 'page': 1, 'hasMore': false},
      };
    },
  );

  setUp(calls.clear);

  test('the directory reads the discovery route and its list shape', () async {
    final data = await api(null).searchProviders({'kinds': 'DOCTOR'});
    expect(calls.single.$2, '/discovery/providers/search?kinds=DOCTOR');
    expect(data['items'], hasLength(12));
    expect((data['meta'] as Map)['total'], 12);
  });

  testWidgets('only cards on the screen are counted, once, in one request', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: DoctorDirectory(api: api('token'), language: AppLanguage.bengali),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
    List<Map> sent() => [
      for (final call in calls)
        if (call.$2 == '/discovery/events')
          ...(call.$3!['events'] as List).cast<Map>(),
    ];
    final first = sent();
    expect(first, isNotEmpty);
    expect(first.length, lessThan(12));
    expect(first.first, {'kind': 'DOCTOR', 'id': 'doc0', 'type': 'SEEN'});

    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
    await tester.pump(const Duration(seconds: 5));
    final ids = [for (final event in sent()) event['id']];
    expect(ids, contains('doc11'));
    expect(ids.toSet().length, ids.length);
  });

  test('a guest is never counted', () async {
    await api(null).recordProviderEvents([
      {'kind': 'DOCTOR', 'id': 'doc0', 'type': 'OPENED'},
    ]);
    expect(calls, isEmpty);
  });
}
