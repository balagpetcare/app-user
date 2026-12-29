import 'dart:convert';
import 'dart:io';

import '../auth/auth_api.dart';
import '../auth/auth_models.dart';

typedef FzJson = Map<String, dynamic>;

/// Free Zone (direct free treatment) routes under `/api/mobile/free-zone-live`.
/// Uses the session token the app already holds; no new HTTP stack or package.
class FreeZoneLiveApi {
  const FreeZoneLiveApi(this.api);

  final AuthApi api;

  String get baseUrl => api.baseUrl;

  /// Absolute URL for a server path such as `/api/mobile/uploads/<id>`.
  String absolute(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '${api.baseUrl}$path';
  }

  Future<FzJson> _call(String method, String path, [FzJson? body]) async {
    final token = await api.storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final client = HttpClient()..idleTimeout = Duration.zero;
    try {
      final request = await client
          .openUrl(
            method,
            Uri.parse('${api.baseUrl}/api/mobile/free-zone-live$path'),
          )
          .timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      final decoded = raw.isEmpty ? null : jsonDecode(raw);
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded is Map) {
        return authObject(decoded);
      }
      String? message;
      String? code;
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map) {
          message = err['message']?.toString();
          code = err['code']?.toString();
        }
        message ??= decoded['message']?.toString();
      }
      throw ApiException(
        message ?? 'ফ্রি জোনের তথ্য আনা যায়নি।',
        statusCode: response.statusCode,
        code: code,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Doctors whose Free Zone is open now.
  Future<FzJson> doctors() => _call('GET', '/doctors');

  /// One open session (id = session id), with the customer's credits.
  Future<FzJson> doctor(String sessionId) =>
      _call('GET', '/doctors/${Uri.encodeComponent(sessionId)}');

  /// Credits, the customer's open place in a queue and history.
  Future<FzJson> me() => _call('GET', '/me');

  Future<FzJson> join({
    required String sessionId,
    String? text,
    List<String> photoIds = const [],
  }) => _call('POST', '/queue', {
    'sessionId': sessionId,
    if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
    if (photoIds.isNotEmpty) 'photoIds': photoIds,
  });

  Future<FzJson> updateIntake(
    String entryId, {
    String? text,
    List<String>? photoIds,
  }) => _call('PATCH', '/queue/${Uri.encodeComponent(entryId)}', {
    if (text != null) 'text': text,
    if (photoIds != null) 'photoIds': photoIds,
  });

  Future<FzJson> leave(String entryId) =>
      _call('DELETE', '/queue/${Uri.encodeComponent(entryId)}');

  Future<FzJson> rate(String entryId, int rating, {String? comment}) =>
      _call('POST', '/queue/${Uri.encodeComponent(entryId)}/rate', {
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      });
}
