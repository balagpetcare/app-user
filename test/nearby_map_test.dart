import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

class NearbyTestStore implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class NearbyFixture {
  final calls = <String>[];
  final delays = <String, Completer<dynamic>>{};
  int page = 1;

  Future<dynamic> request(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? token,
  ) async {
    calls.add('$method $path');
    final wait = delays[path];
    if (wait != null) await wait.future;
    if (path.startsWith('/discovery/providers/nearby')) {
      final uri = Uri.parse(path);
      final kind = uri.queryParameters['kind']!;
      final page = int.parse(uri.queryParameters['page']!);
      return {
        'ok': true,
        'data': {
          'items': [
            {
              'id': '$kind-$page',
              'kind': kind,
              'name': '$kind provider $page',
              'mapLat': 23.8103,
              'mapLng': 90.4125,
              'distanceKm': page == 1 ? 5 : 30,
              'isOnline': true,
            },
          ],
          'page': page,
          'limit': 30,
          'total': 6,
          'hasMore': page == 1,
        },
      };
    }
    if (path.startsWith('/discovery/providers/DOCTOR/')) {
      return {
        'ok': true,
        'data': {'id': 'DOCTOR-1', 'name': 'Doctor details', 'services': []},
      };
    }
    throw StateError('Unexpected $method $path');
  }
}

Future<void> pumpNearby(
  WidgetTester tester,
  NearbyFixture fixture, {
  ValueChanged<Map<String, dynamic>>? onOpen,
}) async {
  final api = AuthApi(
    baseUrl: 'http://test',
    storage: NearbyTestStore(),
    transport: fixture.request,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: NearbyProviderScreen(
        language: AppLanguage.english,
        api: api,
        onOpenProvider: onOpen,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final channel = const MethodChannel('pranidoctor/service-location');
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => {'lat': 23.8103, 'lng': 90.4125},
        ),
  );
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  testWidgets(
    'nearby map requests all provider kinds at 30 km and renders markers',
    (tester) async {
      final fixture = NearbyFixture();
      await pumpNearby(tester, fixture);
      debugPrint(fixture.calls.join('\\n'));
      expect(
        fixture.calls
            .where((call) => call.contains('/discovery/providers/nearby'))
            .length,
        3,
      );
      expect(
        fixture.calls.every((call) => call.contains('radiusKm=30.0')),
        isTrue,
      );
      expect(find.text('3 ফলাফল'), findsNothing);
      expect(find.byIcon(Icons.location_on), findsWidgets);
    },
  );

  testWidgets('map widget supports recenter and marker rendering', (
    tester,
  ) async {
    final opened = <Map<String, dynamic>>[];
    final fixture = NearbyFixture();
    await pumpNearby(tester, fixture, onOpen: opened.add);
    expect(find.byIcon(Icons.location_on), findsWidgets);
    expect(
      fixture.calls
          .where((call) => call.contains('/discovery/providers/nearby'))
          .length,
      3,
    );
    await tester.tap(find.byTooltip('Recenter'));
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.calls.length, greaterThan(3));
  });

  testWidgets('map gesture sends bounded viewport refresh request', (
    tester,
  ) async {
    final fixture = NearbyFixture();
    await pumpNearby(tester, fixture);
    final map = find.byType(InteractiveViewer);
    await tester.drag(map, const Offset(-40, 20));
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      fixture.calls.any(
        (call) =>
            call.contains('north=') &&
            call.contains('south=') &&
            call.contains('east=') &&
            call.contains('west='),
      ),
      isTrue,
    );
  });
}
