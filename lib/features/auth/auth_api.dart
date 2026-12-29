import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'auth_models.dart';
import 'secure_token_storage.dart';

typedef AuthTransport = Future<dynamic> Function(
  String method,
  String path,
  Map<String, dynamic>? body,
  String? token,
);

class AuthApi {
  AuthApi({
    required this.baseUrl,
    required this.storage,
    HttpClient? client,
    AuthTransport? transport,
  }) : _client = client ?? HttpClient(),
       // ignore: prefer_initializing_formals
       _transport = transport {
    _client.idleTimeout = Duration.zero;
  }
  final String baseUrl;
  final TokenStore storage;
  final HttpClient _client;
  final AuthTransport? _transport;
  Future<void>? _refreshing;
  final _catalogCache = <String, (DateTime, Map<String, dynamic>)>{};
  final _catalogRequests = <String, Future<Map<String, dynamic>>>{};
  String? _catalogSession;

  void dispose() => _client.close(force: true);

  void _clearCatalogCache() {
    _catalogSession = null;
    _catalogCache.clear();
    _catalogRequests.clear();
  }

  Uri _uri(String path) => Uri.parse(
    path.startsWith('/api/telemed/') || path.startsWith('/api/media/')
        ? '$baseUrl$path'
        // Discovery is mounted at `/api/discovery` and answers `{ success, data, meta }`.
        : path.startsWith('/discovery/')
        ? '$baseUrl/api$path'
        : '$baseUrl/api/mobile$path',
  );

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
    bool retry = true,
  }) async {
    if (_transport != null) {
      return _transport(method, path, body, token);
    }
    if (baseUrl.isEmpty) {
      throw const ApiException('API_BASE_URL is not configured.');
    }
    try {
      final request = await _client
          .openUrl(method, _uri(path))
          .timeout(
            path.startsWith('/api/media/')
                ? const Duration(seconds: 60)
                : const Duration(seconds: 10),
          );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.contentType = ContentType.json;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        path.startsWith('/api/media/')
            ? const Duration(seconds: 60)
            : const Duration(seconds: 10),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      dynamic decoded;
      try {
        decoded = text.isEmpty ? null : jsonDecode(text);
      } on FormatException {
        throw const ApiException('Invalid server response.');
      }
      if (response.statusCode == 401 &&
          retry &&
          token != null &&
          path != '/auth/refresh') {
        final refreshed = await _refresh();
        if (refreshed) {
          return await _request(
            method,
            path,
            body: body,
            token: await storage.readAccessToken(),
            retry: false,
          );
        }
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        // Two error shapes exist in this backend: most routes nest { error: { code, message } },
        // but the telemed module (calls, appointments, chat, instant consultations) replies flat:
        // { error: 'CODE', message: '...' }. Handle both so telemed error codes (e.g. DOCTOR_BUSY)
        // actually reach the UI instead of always falling back to a generic message.
        final errorField = decoded is Map ? decoded['error'] : null;
        final nestedMessage = errorField is Map ? errorField['message'] : null;
        final flatMessage = decoded is Map ? decoded['message'] : null;
        final message = nestedMessage is String
            ? nestedMessage
            : flatMessage is String
            ? flatMessage
            : null;
        final code = errorField is Map && errorField['code'] is String
            ? errorField['code'] as String
            : errorField is String
            ? errorField
            : null;
        final rawDetails = errorField is Map ? errorField['details'] : null;
        final details = rawDetails is Map
            ? Map<String, dynamic>.from(rawDetails)
            : decoded is Map && decoded['details'] is Map
            ? Map<String, dynamic>.from(decoded['details'] as Map)
            : null;
        throw ApiException(
          message ?? 'Request failed (${response.statusCode}).',
          statusCode: response.statusCode,
          code: code,
          details: details,
        );
      }
      return decoded;
    } on TimeoutException {
      throw const ApiException('Request timed out.');
    } on SocketException {
      throw const ApiException('No internet connection.');
    } on HandshakeException {
      throw const ApiException('Secure connection failed.');
    } on HttpException {
      throw const ApiException('Network request failed.');
    }
  }

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async => _request(
    method,
    path,
    body: body,
    token: await storage.readAccessToken(),
  );

  // COMMUNITY BEGIN
  Future<dynamic> communityRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async => _request(
    method,
    path,
    body: body,
    token: await storage.readAccessToken(),
  );
  // COMMUNITY END

  Future<AuthTokens> _tokens(String path, Map<String, dynamic> body) async =>
      AuthTokens.fromJson(
        authObject(await _request('POST', path, body: body, retry: false)),
      );

  Future<void> requestOtp(String phone) async =>
      _tokensOnly('/auth/otp/request', {'phone': phone});
  Future<void> _tokensOnly(String path, Map<String, dynamic> body) async {
    await _request('POST', path, body: body, retry: false);
  }

  Future<AuthTokens> verifyOtp(
    String phone,
    String code, {
    String? deviceKey,
  }) async {
    final tokens = await _tokens('/auth/otp/verify', {
      'phone': phone,
      'code': code,
      'platform': 'android',
      ...?deviceKey == null ? null : {'deviceKey': deviceKey},
    });
    await storage.write(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens;
  }

  Future<AuthTokens> login(
    String identifier,
    String password, {
    String? deviceKey,
  }) async {
    final tokens = AuthTokens.fromJson(
      authObject(
        await _request(
          'POST',
          '/auth/login',
          body: {
            'identifier': identifier,
            'password': password,
            'platform': 'android',
            ...?deviceKey == null ? null : {'deviceKey': deviceKey},
          },
          retry: false,
        ),
      ),
    );
    await storage.write(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens;
  }

  Future<AuthTokens> register(
    String name,
    String? mobile,
    String password, {
    String? email,
  }) async {
    final tokens = AuthTokens.fromJson(
      authObject(
        await _request(
          'POST',
          '/auth/register',
          body: {
            'name': name,
            if (mobile != null && mobile.isNotEmpty) 'mobile': mobile,
            'password': password,
            if (email != null && email.isNotEmpty) 'email': email,
          },
          retry: false,
        ),
      ),
    );
    await storage.write(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens;
  }

  Future<void> requestPasswordReset(
    String identifier, {
    required bool email,
  }) async {
    final data = authObject(
      await _request(
        'POST',
        '/auth/password/forgot',
        body: {'identifier': identifier, 'channel': email ? 'email' : 'sms'},
        retry: false,
      ),
    );
    if (data['sent'] != true) {
      throw const FormatException('Invalid recovery response.');
    }
  }

  Future<void> resetPassword(
    String identifier,
    String code,
    String password,
  ) async {
    final data = authObject(
      await _request(
        'POST',
        '/auth/password/reset',
        body: {'identifier': identifier, 'code': code, 'newPassword': password},
        retry: false,
      ),
    );
    if (data['reset'] != true) {
      throw const FormatException('Invalid recovery response.');
    }
  }

  Future<bool> _refresh() async {
    final future = _refreshing ??= _doRefresh();
    try {
      await future;
      return true;
    } catch (error) {
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        await storage.clear();
        return false;
      }
      rethrow;
    } finally {
      if (identical(_refreshing, future)) _refreshing = null;
    }
  }

  Future<void> refreshSession() async {
    if (!await _refresh()) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
  }

  Future<void> _doRefresh() async {
    final refresh = await storage.readRefreshToken();
    if (refresh == null || refresh.isEmpty) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final tokens = await _tokens('/auth/refresh', {'refreshToken': refresh});
    await storage.write(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
  }

  Future<AuthUser> me() async {
    final token = await storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Session expired.');
    }
    return AuthUser.fromJson(
      authObject(await _request('GET', '/me', token: token)),
    );
  }

  Future<Map<String, dynamic>> _authenticatedObject(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    return authObject(await _request(method, path, token: token, body: body));
  }

  Future<Map<String, dynamic>> telemedRequest(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (!path.startsWith('/api/telemed/')) {
      throw ArgumentError('Invalid telemedicine path');
    }
    final token = await storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final result = await _request(method, path, token: token, body: body);
    if (result == null) return {};
    if (result is! Map) {
      throw const FormatException('Invalid telemedicine response.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> publicDoctorProfile(
    String id, {
    bool slots = false,
    String? species,
  }) async {
    final base =
        '/api/telemed/doctors/${Uri.encodeComponent(id)}${slots ? '/slots' : ''}';
    final params = <String, String>{
      if (species != null && species.isNotEmpty) 'species': species,
    };
    final path = params.isEmpty
        ? base
        : '$base?${Uri(queryParameters: params).query}';
    final result = await _request('GET', path, retry: false);
    if (result is! Map) throw const FormatException('Invalid doctor profile.');
    return Map<String, dynamic>.from(result);
  }

  Future<void> createDoctorComplaint(String doctorId, String message) async {
    await _authenticatedObject(
      'POST',
      '/support/tickets',
      body: {
        'category': 'OTHER',
        'subject': 'Doctor profile complaint',
        'description': 'Doctor profile: $doctorId\n$message',
        'priority': 'MEDIUM',
      },
    );
  }

  Future<Map<String, dynamic>> doctorReviews(String id, int offset) async {
    final result = await _request(
      'GET',
      '/api/telemed/doctors/${Uri.encodeComponent(id)}/reviews?offset=$offset',
      retry: false,
    );
    if (result is! Map) throw const FormatException('Invalid reviews.');
    return Map<String, dynamic>.from(result);
  }

  Future<Uint8List> telemedDownload(String path) async {
    if (!path.startsWith('/api/telemed/chat/attachments/')) {
      throw ArgumentError('Invalid attachment path');
    }
    final token = await storage.readAccessToken();
    if (token == null) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final req = await _client
        .getUrl(_uri(path))
        .timeout(const Duration(seconds: 15));
    req.followRedirects = false;
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await req.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw ApiException('Download failed.', statusCode: response.statusCode);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      if (bytes.length + chunk.length > 7 * 1024 * 1024) {
        throw const FormatException('File too large');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<Map<String, dynamic>> dashboardContext() =>
      _authenticatedObject('GET', '/profile/dashboard-context');

  Future<Map<String, dynamic>> feedRequest(
    String method,
    String route, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) {
    const allowed = {
      'GET': {
        '/feed/farm-list',
        '/feed/ingredients',
        '/feed/today',
        '/feed/section-formula',
        '/feed/store',
        '/feed/pd-products',
      },
      'PUT': {'/feed/farm-list', '/feed/store/item'},
      'POST': {
        '/feed/analyze',
        '/feed/rations',
        '/feed/farm-list/add',
        '/feed/draft',
        '/feed/section-formula',
        '/feed/today',
        '/feed/store/ledger',
        '/feed/plan',
      },
    };
    final planRead =
        method == 'GET' &&
        RegExp(r'^/feed/plan/[A-Za-z0-9_-]+(?:/nutrition)?$').hasMatch(route);
    final productRead =
        method == 'GET' &&
        RegExp(r'^/feed/pd-products/[A-Za-z0-9_-]+$').hasMatch(route);
    if (allowed[method]?.contains(route) != true && !planRead && !productRead) {
      throw ArgumentError('Unsupported feed route.');
    }
    final path = Uri(
      path: route,
      queryParameters: query.isEmpty ? null : query,
    ).toString();
    return _authenticatedObject(method, path, body: body);
  }

  Future<Map<String, dynamic>> animalWeight(
    String id, {
    double? knownKg,
    bool fattening = false,
  }) {
    if (id.isEmpty) throw ArgumentError('Animal ID required.');
    final path = '/animals/${Uri.encodeComponent(id)}/weight';
    return knownKg == null
        ? _authenticatedObject(
            'GET',
            '$path?purpose=${fattening ? 'FATTENING' : 'FEED'}',
          )
        : _authenticatedObject(
            'POST',
            path,
            body: {'method': 'KNOWN', 'weightKg': knownKg},
          );
  }

  Future<Map<String, dynamic>> confirmAnimalWeight(String id, double kg) =>
      _authenticatedObject(
        'POST',
        '/animals/${Uri.encodeComponent(id)}/weight',
        body: {'method': 'KNOWN', 'weightKg': kg, 'acknowledgeJump': true},
      );

  Future<Map<String, dynamic>> notifications({
    int offset = 0,
    int limit = 20,
  }) =>
      _authenticatedObject('GET', '/notifications?limit=$limit&offset=$offset');

  Future<Map<String, dynamic>> bookingLocation(String id) =>
      _authenticatedObject(
        'GET',
        '/bookings/${Uri.encodeComponent(id)}/location',
      );

  Future<Map<String, dynamic>> nearbyProviders({
    required double lat,
    required double lng,
    required String kind,
    double radiusKm = 30,
    double? north,
    double? south,
    double? east,
    double? west,
    String? category,
    String? areaId,
    int page = 1,
  }) => _discoveryObject(
    Uri(
      path: '/discovery/providers/nearby',
      queryParameters: {
        'lat': '$lat',
        'lng': '$lng',
        'kind': kind,
        'radiusKm': '$radiusKm',
        'page': '$page',
        'limit': '30',
        'north': ?north?.toString(),
        'south': ?south?.toString(),
        'east': ?east?.toString(),
        'west': ?west?.toString(),
        'category': ?category,
        'areaId': ?areaId,
      },
    ).toString(),
  );

  Future<Map<String, dynamic>> discoveryProvider({
    required String kind,
    required String id,
    String? areaId,
  }) => _discoveryObject(
    Uri(
      path: '/discovery/providers/$kind/${Uri.encodeComponent(id)}',
      queryParameters: {'areaId': ?areaId},
    ).toString(),
  );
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
    final path = Uri(
      path: '/providers/doctors',
      queryParameters: {
        'limit': '$limit',
        'offset': '$offset',
        'areaId': ?areaId,
        'animalType': ?animalType,
        'serviceCategoryId': ?serviceCategoryId,
        'homeVisit': ?homeVisit?.toString(),
        'emergency': ?emergency?.toString(),
        'onlineConsultation': ?onlineConsultation?.toString(),
      },
    ).toString();
    return authObject(await _request('GET', path, retry: false));
  }

  Future<Map<String, dynamic>> serviceCategories() async =>
      authObject(await _request('GET', '/service-categories', retry: false));

  Future<Map<String, dynamic>> animalCatalog() async {
    final result = await _request(
      'GET',
      '/api/telemed/animal-catalog',
      retry: false,
    );
    if (result is! Map) throw const FormatException('Invalid animal catalog.');
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> discoverDoctorServices({
    required String species,
    required String mode,
    String? areaId,
    String? catalogId,
    double? lat,
    double? lng,
  }) => _authenticatedObject(
    'POST',
    '/doctor-discovery',
    body: {
      'species': species,
      'mode': mode,
      'areaId': ?areaId,
      'catalogId': ?catalogId,
      'lat': ?lat,
      'lng': ?lng,
    },
  );

  /// Public doctor discovery — no session needed. The legacy mobile routes serve
  /// this to guests and signed-in users alike (view=PROVIDERS stays separate).
  Future<Map<String, dynamic>> publicDoctorDiscovery({
    required String species,
    required String mode,
    String? areaId,
    String? catalogId,
    double? lat,
    double? lng,
  }) async => authObject(
    await _request(
      'POST',
      '/doctor-discovery',
      body: {
        'species': species,
        'mode': mode,
        'areaId': ?areaId,
        'catalogId': ?catalogId,
        'lat': ?lat,
        'lng': ?lng,
      },
      retry: false,
    ),
  );

  /// Public instant-consultation animal catalogue for the emergency flow.
  /// The telemed routes answer flat (no {ok,data} envelope).
  Future<Map<String, dynamic>> publicInstantSpecies() async {
    final result = await _request(
      'GET',
      '/api/telemed/instant/species',
      retry: false,
    );
    if (result is! Map) throw const FormatException('Invalid instant species.');
    return Map<String, dynamic>.from(result);
  }

  /// Public per-doctor offering rows used by the choose-animal screen.
  /// The telemed route answers flat (no {ok,data} envelope).
  Future<Map<String, dynamic>> publicAnimalServices(String doctorId) async {
    final result = await _request(
      'GET',
      '/api/telemed/doctors/$doctorId/animal-services',
      retry: false,
    );
    if (result is! Map) throw const FormatException('Invalid animal services.');
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> discoveryAreas(String query) =>
      _authenticatedObject(
        'GET',
        Uri(
          path: '/doctor-discovery/areas',
          queryParameters: {'q': query},
        ).toString(),
      );

  Future<Map<String, dynamic>> farmDiscoveryLocations(
    String level, {
    String? parentId,
  }) => _authenticatedObject(
    'GET',
    Uri(
      path: '/doctor-discovery/locations',
      queryParameters: {'level': level, 'parentId': ?parentId},
    ).toString(),
  );

  Future<Map<String, dynamic>> farmAreaPreview(String species, String areaId) =>
      _authenticatedObject(
        'POST',
        '/doctor-discovery/area-preview',
        body: {'species': species, 'areaId': areaId},
      );

  Future<Map<String, dynamic>> discoverDoctorProviders({
    required String species,
    String? areaId,
    double? lat,
    double? lng,
  }) => _authenticatedObject(
    'POST',
    '/doctor-discovery',
    body: {
      'view': 'PROVIDERS',
      'species': species,
      'areaId': ?areaId,
      'lat': ?lat,
      'lng': ?lng,
    },
  );

  Future<Map<String, dynamic>> discoveryCatalog(
    String species,
    String mode,
  ) async {
    final token = await storage.readAccessToken();
    if (token == null || token.isEmpty) {
      _clearCatalogCache();
      throw const ApiException('Session expired.', statusCode: 401);
    }
    if (_catalogSession != token) {
      _clearCatalogCache();
      _catalogSession = token;
    }
    final path = Uri(
      path: '/doctor-discovery/catalog',
      queryParameters: {'species': species, 'mode': mode},
    ).toString();
    final hit = _catalogCache[path];
    if (hit != null && DateTime.now().isBefore(hit.$1)) {
      return Map<String, dynamic>.from(jsonDecode(jsonEncode(hit.$2)) as Map);
    }
    final request = _catalogRequests.putIfAbsent(path, () async {
      final result = authObject(await _request('GET', path, token: token));
      if (_catalogSession == token) {
        if (_catalogCache.length >= 32) {
          _catalogCache.remove(_catalogCache.keys.first);
        }
        _catalogCache[path] = (
          DateTime.now().add(const Duration(seconds: 60)),
          result,
        );
      }
      return result;
    });
    try {
      final result = await request;
      return Map<String, dynamic>.from(jsonDecode(jsonEncode(result)) as Map);
    } finally {
      if (identical(_catalogRequests[path], request)) {
        _catalogRequests.remove(path);
      }
    }
  }

  /// [areaId] keeps only the days a planned home visit covers that area.
  Future<Map<String, dynamic>> serviceBookingSlots(
    String offeringId, {
    String? areaId,
  }) => _authenticatedObject(
    'GET',
    Uri(
      path: '/bookings/slots',
      queryParameters: {'offeringId': offeringId, 'areaId': ?areaId},
    ).toString(),
  );

  Future<Map<String, dynamic>> serviceBookingQuote(
    String offeringId,
    String species,
  ) => _authenticatedObject(
    'GET',
    Uri(
      path: '/bookings/quote',
      queryParameters: {'offeringId': offeringId, 'species': species},
    ).toString(),
  );

  Future<Map<String, dynamic>> createServiceBooking(
    Map<String, dynamic> body,
  ) => _authenticatedObject('POST', '/bookings', body: body);

  Future<void> markNotificationsRead() async {
    await _authenticatedObject('PATCH', '/notifications/read-all');
  }

  Future<void> markNotificationRead(String id) async {
    await _authenticatedObject(
      'PATCH',
      '/notifications/${Uri.encodeComponent(id)}/read',
    );
  }

  Future<Map<String, dynamic>> notificationDetail(String id) =>
      _authenticatedObject('GET', '/notifications/${Uri.encodeComponent(id)}');

  Future<AuthUser> updateProfile(Map<String, dynamic> changes) async =>
      AuthUser.fromJson(
        await _authenticatedObject('PATCH', '/me', body: changes),
      );

  Future<Map<String, dynamic>> registryGet(String path) {
    if (!RegExp(r'^/(farms|farm-types|animals|animal-catalog)(\?|$)')
            .hasMatch(path) &&
        !RegExp(
          r'^/locations/(divisions|districts|upazilas|unions|villages|search)(\?|$)',
        ).hasMatch(path)) {
      throw ArgumentError('Unsupported registry route.');
    }
    return _authenticatedObject('GET', path);
  }

  Future<Map<String, dynamic>> createRegistryRecord(
    String collection,
    Map<String, dynamic> body,
  ) {
    if (collection != 'farms' && collection != 'animals') {
      throw ArgumentError('Unsupported registry collection.');
    }
    return _authenticatedObject('POST', '/$collection', body: body);
  }

  Future<Map<String, dynamic>> planningRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) {
    final uri = Uri.parse(path);
    final p = uri.path;
    const id = r'[A-Za-z0-9_-]+';
    final farm = '/farm-ops/farms/$id';
    final animal = '/animals/$id';
    final allowed = <String, List<String>>{
      'GET': [
        r'/site',
        r'/site/overview',
        r'/farm-types',
        r'/farm-ops/my-farms',
        r'/feed/(section-formula|section-formula/check|milk-calves|farm-plan|today|store|mix)',
        r'/finance/reports',
        '$farm/herd-status',
        r'/animals',
        r'/animal-identifiers/search',
        '/vaccination/animals/$id/history-options',
        '/(vaccination|deworming)/animals/$id/setup',
        r'/vaccination/groups',
        '/deworming/animals/$id/history',
        '$animal/profile',
        '$farm/(dashboard|alerts|animals|tasks|daily|requests|ledger|day-close|sheds|rations|payroll|members|profile|care-schedule)',
        '$farm/animals/$id/(profile|stage-history|reproduction)',
      ],
      'POST': [
        r'/site/sections',
        r'/feed/(section-formula|mix|today|analyze|quick-check|plan|farm-list/add|store/ledger)',
        '$farm/animals/$id/(sex|stage|reproduction)',
        '$farm/(stages/bulk|sheds/assign|payroll/$id/attendance)',
        '$animal/(weight|weight/preview|photos)',
        r'/health/history',
        r'/treatments',
        r'/milk',
        '/(vaccination|deworming)/animals/$id/events',
        '$animal/(identifiers|photos)',
        '$farm/(tasks|daily|requests|ledger|day-close|sheds|sheds/assign|members)',
        '$farm/tasks/$id/done',
        '$farm/requests/$id/decide',
        '$farm/animals/$id/(stage|reproduction)',
        '$farm/payroll/$id/(attendance|pay)',
      ],
      'PUT': [
        r'/site',
        r'/feed/farm-list',
        '$farm/(profile|sheds/$id|payroll/$id/salary)',
        '/care/animals/$id/checkin',
        '/(vaccination|deworming)/animals/$id/setup',
      ],
      'PATCH': [animal, '$animal/deactivate'],
      'DELETE': [
        '/(vaccination|deworming)/records/$id',
        '$animal/identifiers/$id',
        '$farm/(daily|ledger|requests|members)/$id',
        '$farm/animals/$id/stage-history/$id',
        '$farm/tasks/$id',
      ],
    };
    if (uri.hasScheme ||
        uri.hasAuthority ||
        uri.hasFragment ||
        allowed[method]?.any((pattern) => RegExp('^$pattern\$').hasMatch(p)) !=
            true) {
      // ignore: avoid_print
      print('[planningRequest] rejected $method $path (parsed path: "$p")');
      throw ArgumentError('Unsupported planning route: $method $path');
    }
    return _authenticatedObject(method, path, body: body);
  }

  Future<String> uploadAnimalPhoto(List<int> bytes, String mime) async =>
      await _uploadImage(bytes, mime, purpose: 'ANIMAL_PHOTO') as String;

  Future<Uint8List?> animalPhoto(String path) async {
    if (!RegExp(r'^/api/mobile/uploads/[A-Za-z0-9_-]+$').hasMatch(path) ||
        baseUrl.isEmpty ||
        _transport != null) {
      return null;
    }
    final token = await storage.readAccessToken();
    if (token == null) return null;
    final request = await _client
        .getUrl(Uri.parse(baseUrl + path))
        .timeout(const Duration(seconds: 10));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return null;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 15))) {
      if (bytes.length + chunk.length > 7 * 1024 * 1024) return null;
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<AuthUser> updateProfilePhoto(List<int> bytes, String mime) async =>
      AuthUser.fromJson(await _uploadImage(bytes, mime));

  Future<dynamic> _uploadImage(
    List<int> bytes,
    String mime, {
    String? purpose,
  }) async {
    if (bytes.isEmpty ||
        bytes.length > 12 * 1024 * 1024 ||
        !['image/jpeg', 'image/png', 'image/webp'].contains(mime)) {
      throw const ApiException('Unsupported image or file too large.');
    }
    Future<dynamic> send(String token) async {
      final boundary = 'prani-${DateTime.now().microsecondsSinceEpoch}';
      final extension = mime == 'image/png'
          ? 'png'
          : mime == 'image/webp'
          ? 'webp'
          : 'jpg';
      final request = await _client
          .openUrl(
            purpose == null ? 'PATCH' : 'POST',
            _uri(purpose == null ? '/me' : '/upload'),
          )
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      request.add(
        utf8.encode(
          '${purpose == null ? '' : '--$boundary\r\nContent-Disposition: form-data; name="purpose"\r\n\r\n$purpose\r\n'}'
          '--$boundary\r\nContent-Disposition: form-data; name="${purpose == null ? 'avatar' : 'file'}"; filename="photo.$extension"\r\n'
          'Content-Type: $mime\r\n\r\n',
        ),
      );
      request.add(bytes);
      request.add(utf8.encode('\r\n--$boundary--\r\n'));
      final response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Photo upload failed.',
          statusCode: response.statusCode,
        );
      }
      return jsonDecode(text);
    }

    var token = await storage.readAccessToken();
    if (token == null) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    dynamic response;
    try {
      response = await send(token);
    } on ApiException catch (error) {
      if (error.statusCode != 401 || !await _refresh()) rethrow;
      token = await storage.readAccessToken();
      if (token == null) rethrow;
      response = await send(token);
    }
    final data = authObject(response);
    if (purpose == null) return data;
    final id = data['fileId'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid upload response.');
    }
    return id;
  }

  Future<Map<String, dynamic>> notificationSettings() =>
      _authenticatedObject('GET', '/notifications/settings');

  Future<Map<String, dynamic>> updateNotificationSetting(
    String key,
    bool value,
  ) => _authenticatedObject(
    'PUT',
    '/notifications/settings',
    body: {key: value},
  );

  Future<void> changeCredentials({
    String? mobile,
    String? email,
    required String currentPassword,
  }) async {
    final token = await storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final result = authObject(
      await _request(
        'PATCH',
        '/me',
        token: token,
        retry: false,
        body: {
          'mobile': ?mobile,
          'email': ?email,
          'currentPassword': currentPassword,
        },
      ),
    );
    if (result['reauthenticationRequired'] == true) {
      await storage.clear();
    } else {
      throw const FormatException('Missing reauthentication confirmation.');
    }
  }

  /// Dynamic onboarding routes (`customer_context_v1`, `partner_context_v1`).
  /// Only used when the corresponding feature flag is on; anything else is
  /// refused before a socket is opened.
  static final RegExp _onboardingRoutePattern = RegExp(
    r'^/(customer_context_v1|partner_context_v1)(/answers/[A-Za-z0-9_-]{1,64}|/complete)?$',
  );

  Future<Map<String, dynamic>> onboarding(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final clean = path.startsWith('/') ? path : '/$path';
    if (!_onboardingRoutePattern.hasMatch(clean)) {
      throw ArgumentError('Invalid onboarding path');
    }
    final result = await _request(
      method,
      '/onboarding$clean',
      body: body,
      token: await storage.readAccessToken(),
    );
    if (result == null) return {};
    if (result is! Map) {
      throw const FormatException('Invalid onboarding response.');
    }
    return Map<String, dynamic>.from(result);
  }

  static final RegExp _haatRoutePattern = RegExp(
    r'^/(categories|areas|listings|listings/[A-Za-z0-9_-]+(/(submit|close|sold|report|contact|messages))?|listings/[A-Za-z0-9_-]+/photos/[A-Za-z0-9_-]+|listings/mine|contacts|contacts/[A-Za-z0-9_-]+/(accept|decline|reveal|messages)|contacts/[A-Za-z0-9_-]+/messages|messages|blocks|blocks/[A-Za-z0-9_-]+|price-help)$',
  );
  Future<Map<String, dynamic>> haatRequest(
    String method,
    String route, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) async {
    final path = route.startsWith('/') ? route : '/$route';
    if (!_haatRoutePattern.hasMatch(path))
      throw ArgumentError('Invalid haat path');
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    final result = await _request(
      method,
      '/haat$path$suffix',
      body: body,
      token: await storage.readAccessToken(),
    );
    if (result is Map && result['ok'] == true && result['data'] is List) {
      return {'items': result['data']};
    }
    if (result is Map && result['ok'] == true && result['data'] == null) {
      return const {};
    }
    return result is Map ? authObject(result) : const {};
  }

  Future<Uint8List?> haatPhoto(String listingId, String assetId) async {
    final data = await haatRequest(
      'GET',
      '/listings/${Uri.encodeComponent(listingId)}/photos/${Uri.encodeComponent(assetId)}',
    );
    final url = data['url'];
    return url is String ? animalPhoto(url) : null;
  }

  Future<Map<String, dynamic>> booksRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> query = const {},
  }) async {
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    final value = await _request(
      method,
      '/books$path$suffix',
      body: body,
      token: await storage.readAccessToken(),
    );
    return authObject(value);
  }

  Future<Uint8List> booksBytes(String path) async {
    final token = await storage.readAccessToken();
    final response = await _client.getUrl(_uri('/books$path'))
      ..headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final result = await (await response.close()).fold<BytesBuilder>(
      BytesBuilder(copy: false),
      (b, c) {
        b.add(c);
        return b;
      },
    );
    return result.takeBytes();
  }

  /// A book package, streamed to [sink].
  ///
  /// The reply's status is read before a single byte is kept: an expired session is refreshed once
  /// and the request repeated, and any other error is raised with the server's own message. (It used
  /// to stream whatever came back, so an error page was written into the book file, the integrity
  /// check then failed, and the part file left behind broke every later attempt.)
  ///
  /// With [range] set the server must answer 206. A 200 means it ignored the range and is sending the
  /// whole file, so [BooksRangeIgnored] is raised and the caller starts again from zero.
  Future<int> booksDownload(
    String path,
    IOSink sink, {
    String? range,
    void Function(int received)? onReceived,
    bool Function()? stopped,
    bool retry = true,
  }) async {
    if (baseUrl.isEmpty) {
      throw const ApiException('API_BASE_URL is not configured.');
    }
    final token = await storage.readAccessToken();
    final request = await _client
        .getUrl(_uri('/books$path'))
        .timeout(const Duration(seconds: 20));
    if (token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode == HttpStatus.unauthorized &&
        retry &&
        token != null) {
      await response.drain<void>().catchError((_) {});
      if (await _refresh()) {
        return booksDownload(
          path,
          sink,
          range: range,
          onReceived: onReceived,
          stopped: stopped,
          retry: false,
        );
      }
      throw const ApiException(
        'Your session has ended. Sign in again.',
        statusCode: 401,
      );
    }
    if (response.statusCode != HttpStatus.ok &&
        response.statusCode != HttpStatus.partialContent) {
      throw ApiException(
        await _downloadError(response),
        statusCode: response.statusCode,
      );
    }
    if (range != null && response.statusCode != HttpStatus.partialContent) {
      await response.drain<void>().catchError((_) {});
      throw const BooksRangeIgnored();
    }
    var received = 0;
    await for (final chunk in response) {
      if (stopped?.call() == true) break;
      sink.add(chunk);
      received += chunk.length;
      onReceived?.call(received);
    }
    return received;
  }

  /// The server's own sentence for a refused package, when it sent one.
  Future<String> _downloadError(HttpClientResponse response) async {
    String text;
    try {
      text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      text = '';
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        final error = decoded['error'];
        final message = error is Map ? error['message'] : decoded['message'];
        if (message is String && message.isNotEmpty) return message;
      }
    } catch (_) {
      // not JSON: fall through to the plain sentence below
    }
    return 'Request failed (${response.statusCode}).';
  }

  Future<String> uploadDoseProof(List<int> bytes, String mime) async =>
      await _uploadImage(bytes, mime, purpose: 'DOSE_PROOF') as String;

  Future<Map<String, dynamic>> shopRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> query = const {},
  }) async {
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    final value = await _request(
      method,
      '/shop$path$suffix',
      body: body,
      token: await storage.readAccessToken(),
    );
    return value is Map ? authObject(value) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> searchProviders(Map<String, String> query) =>
      _discoveryObject(
        '/discovery/providers/search?${Uri(queryParameters: query).query}',
      );

  /// A list reply becomes `{ items, meta, hasMore }` so the screens read one shape; a single object is returned as
  /// it came. Works without a session, because the directory is public.
  Future<Map<String, dynamic>> _discoveryObject(String path) async {
    final decoded = await _request(
      'GET',
      path,
      token: await storage.readAccessToken(),
    );
    if (decoded is! Map || decoded['success'] != true) {
      throw const FormatException('Invalid server response.');
    }
    final data = decoded['data'];
    final meta = decoded['meta'];
    final out = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{'items': data is List ? data : const <dynamic>[]};
    if (meta is Map) {
      out['meta'] = Map<String, dynamic>.from(meta);
      if (meta['hasMore'] != null) out['hasMore'] = meta['hasMore'];
    }
    return out;
  }

  /// Which providers this customer saw, opened or tried to contact. Guests are not counted.
  Future<void> recordProviderEvents(List<Map<String, String>> events) async {
    final token = await storage.readAccessToken();
    if (token == null || events.isEmpty) return;
    await _request(
      'POST',
      '/discovery/events',
      body: {'events': events},
      token: token,
    );
  }

  Future<void> createOrderHelpTicket({
    required String orderNo,
    required String message,
  }) async {
    await _request(
      'POST',
      '/shop/orders/$orderNo/help',
      body: {'body': message},
      token: await storage.readAccessToken(),
    );
  }

  Future<Map<String, dynamic>> dewormingRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async => authObject(
    await _request(
      method,
      path,
      body: body,
      token: await storage.readAccessToken(),
    ) as Map,
  );

  Future<void> logout() async {
    _clearCatalogCache();
    final token = await storage.readAccessToken();
    try {
      if (token != null) {
        await _request('POST', '/auth/logout', token: token, retry: false);
      }
    } finally {
      await storage.clear();
    }
  }
}

/// The server sent the whole file although a range was asked for: whatever is already on disk
/// cannot be appended to, so the caller throws away the part file and downloads again from zero.
class BooksRangeIgnored implements Exception {
  const BooksRangeIgnored();

  @override
  String toString() => 'The server ignored the range request.';
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code, this.details});
  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? details;
  @override
  String toString() => message;
}
