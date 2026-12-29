import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

class _Store implements TokenStore {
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

/// Answers the directory search the way the server does, 45 providers over three pages.
class _Directory {
  final queries = <Map<String, String>>[];
  bool fail = false;
  int total = 45;

  Map<String, String> get last => queries.last;

  Future<dynamic> request(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? token,
  ) async {
    final uri = Uri.parse(path);
    if (uri.path == '/service-categories') {
      return {
        'ok': true,
        'data': {
          'categories': [
            {'id': 'category-1', 'name': 'Surgery'},
          ],
        },
      };
    }
    if (uri.path != '/discovery/providers/search') {
      throw StateError('Unexpected $method $path');
    }
    if (fail) throw const ApiException('No internet connection.');
    final query = uri.queryParameters;
    queries.add(query);
    final page = int.parse(query['page']!);
    final limit = int.parse(query['limit']!);
    final start = (page - 1) * limit;
    return {
      'success': true,
      'data': [
        for (var i = start; i < start + limit && i < total; i++)
          {
            'kind': 'DOCTOR',
            'id': 'doctor-$i',
            'name': 'Provider $i',
            'subtitle': 'DVM',
            'specialization': 'Dairy',
            'verified': true,
            'experienceYears': 6,
            'rating': {'avg': 4.6, 'count': 12},
            'fees': {'visit': 800, 'online': 300},
            'isOnline': i.isEven,
            'acceptsHomeVisit': true,
            'acceptsOnline': true,
            'acceptsEmergency': false,
            'distanceKm': i == 0 ? 2.4 : null,
            'withinKm': i == 0 ? 5 : 10,
            'areas': [
              {'name': 'Savar', 'nameBn': 'সাভার'},
            ],
            'areaCount': 3,
          },
      ],
      'meta': {
        'page': page,
        'limit': limit,
        'total': total,
        'hasMore': limit > 0 && page * limit < total,
        'counts': {'DOCTOR': total},
      },
    };
  }

  AuthApi api() =>
      AuthApi(baseUrl: 'http://test', storage: _Store(), transport: request);
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 852);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: PraniDoctorUserApp.themeFor(Brightness.light),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pranidoctor/service-location');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  void phoneIsAt(double lat, double lng) => messenger.setMockMethodCallHandler(
    channel,
    (call) async => {'lat': lat, 'lng': lng},
  );

  setUp(() => phoneIsAt(23.8103, 90.4125));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('nearby is a list, nearest first, without a map', (tester) async {
    final server = _Directory();
    final opened = <Map<String, dynamic>>[];
    await _pump(
      tester,
      NearbyProviderScreen(
        language: AppLanguage.english,
        api: server.api(),
        animalId: 'animal-1',
        onOpenProvider: opened.add,
      ),
    );
    expect(server.queries, hasLength(1));
    expect(server.last['kinds'], 'DOCTOR,AI_TECHNICIAN,HEALTH_WORKER');
    expect(server.last['sort'], 'distance');
    expect(server.last['lat'], '23.81030');
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.text('45 providers'), findsOneWidget);
    expect(find.textContaining('2.4 km away'), findsOneWidget);
    expect(find.textContaining('Within 10 km'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Provider 0'));
    expect(opened.single, {
      'kind': 'DOCTOR',
      'id': 'doctor-0',
      'animalId': 'animal-1',
    });
  });

  testWidgets('without a usable position the list still loads and says why', (
    tester,
  ) async {
    phoneIsAt(37.42, -122.08);
    final server = _Directory();
    await _pump(
      tester,
      NearbyProviderScreen(language: AppLanguage.english, api: server.api()),
    );
    expect(server.last.containsKey('lat'), isFalse);
    expect(server.last['sort'], 'recommended');
    expect(find.textContaining('outside Bangladesh'), findsOneWidget);
    expect(find.text('Provider 0'), findsOneWidget);
  });

  testWidgets('scrolling loads the next pages once each', (tester) async {
    final server = _Directory();
    await _pump(
      tester,
      DoctorDirectory(language: AppLanguage.english, api: server.api()),
    );
    expect(server.last['kinds'], 'DOCTOR');
    await tester.scrollUntilVisible(
      find.text('End of the list'),
      600,
      scrollable: find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    expect(server.queries.map((q) => q['page']), ['1', '2', '3']);
  });

  testWidgets('search waits for the typing to stop', (tester) async {
    final server = _Directory();
    await _pump(
      tester,
      DoctorDirectory(language: AppLanguage.english, api: server.api()),
    );
    await tester.enterText(find.byType(TextField), 'rah');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(find.byType(TextField), 'rahman');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(server.queries, hasLength(2));
    expect(server.last['q'], 'rahman');
  });

  testWidgets('the filter page counts first and applies on the button', (
    tester,
  ) async {
    final server = _Directory();
    await _pump(
      tester,
      DoctorDirectory(language: AppLanguage.english, api: server.api()),
    );
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(server.last['limit'], '0');
    expect(find.text('Show 45 results'), findsOneWidget);

    server.total = 7;
    await tester.tap(find.text('Pets'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(server.last['species'], 'pet');
    await tester.tap(find.text('Show 7 results'));
    await tester.pumpAndSettle();
    expect(server.last['species'], 'pet');
    expect(server.last['limit'], '20');
    expect(find.text('7 doctors'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(server.last.containsKey('species'), isFalse);
  });

  testWidgets('a failed load offers a retry that works', (tester) async {
    final server = _Directory()..fail = true;
    await _pump(
      tester,
      DoctorDirectory(language: AppLanguage.english, api: server.api()),
    );
    expect(find.text('The list could not be loaded'), findsOneWidget);
    server.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Provider 0'), findsOneWidget);
  });
}
