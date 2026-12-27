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
    path.startsWith('/api/telemed/') || path.startsWith('/discovery/')
        ? '$baseUrl$path'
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
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.contentType = ContentType.json;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 10),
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
  }) async {
    final path =
        '/api/telemed/doctors/${Uri.encodeComponent(id)}${slots ? '/slots' : ''}';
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
    final planRead = method == 'GET' &&
        RegExp(r'^/feed/plan/[A-Za-z0-9_-]+(?:/nutrition)?$').hasMatch(route);
    final productRead = method == 'GET' &&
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
  }) => _authenticatedObject(
    'GET',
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
  }) => _authenticatedObject(
    'GET',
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

  Future<Map<String, dynamic>> animalCatalog() =>
      _authenticatedObject('GET', '/api/telemed/animal-catalog');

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

  Future<Map<String, dynamic>> serviceBookingSlots(String offeringId) =>
      _authenticatedObject(
        'GET',
        Uri(
          path: '/bookings/slots',
          queryParameters: {'offeringId': offeringId},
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
        r'/farm-types',
        r'/farm-ops/my-farms',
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
        '$farm/(profile|sheds/$id|payroll/$id/salary)',
        '/care/animals/$id/checkin',
        '/(vaccination|deworming)/animals/$id/setup',
      ],
      'PATCH': [animal],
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
      throw ArgumentError('Unsupported planning route.');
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

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code, this.details});
  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? details;
  @override
  String toString() => message;
}
