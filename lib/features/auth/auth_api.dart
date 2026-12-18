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

  void _clearCatalogCache() {
    _catalogSession = null;
    _catalogCache.clear();
    _catalogRequests.clear();
  }

  Uri _uri(String path) => Uri.parse(
    path.startsWith('/api/telemed/')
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
        final error = decoded is Map && decoded['error'] is Map
            ? decoded['error']['message']
            : null;
        throw ApiException(
          error is String ? error : 'Request failed (${response.statusCode}).',
          statusCode: response.statusCode,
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
      },
      'PUT': {'/feed/farm-list', '/feed/store/item'},
      'POST': {
        '/feed/analyze',
        '/feed/section-formula',
        '/feed/today',
        '/feed/store/ledger',
        '/feed/plan',
      },
    };
    if (allowed[method]?.contains(route) != true) {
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

  Future<Map<String, dynamic>> notifications({
    int offset = 0,
    int limit = 20,
  }) =>
      _authenticatedObject('GET', '/notifications?limit=$limit&offset=$offset');

  Future<Map<String, dynamic>> doctorDirectory({int offset = 0}) async =>
      authObject(
        await _request(
          'GET',
          '/providers/doctors?limit=20&offset=$offset',
          retry: false,
        ),
      );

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

  Future<String> uploadAnimalPhoto(List<int> bytes, String mime) async =>
      await _uploadImage(bytes, mime, purpose: 'ANIMAL_PHOTO') as String;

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
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}
