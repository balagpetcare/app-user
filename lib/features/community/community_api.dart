import 'dart:async';
import 'dart:convert';
import 'dart:io';

// file_picker is a transitive dependency of this app (through the local
// `telemed_mobile` package, where it is also used). We do not add a new
// package; we reuse the one already in the dependency graph.
// ignore_for_file: depend_on_referenced_packages
import 'package:file_picker/file_picker.dart';

import '../auth/auth_api.dart';
import 'models/community_models.dart';

/// Thrown when the community backend is unreachable (no network / offline).
class CommunityOfflineError implements Exception {
  const CommunityOfflineError();
  @override
  String toString() => 'CommunityOfflineError';
}

/// Thrown when the community backend answers with an error payload.
class CommunityApiException implements Exception {
  const CommunityApiException(this.message, {this.code, this.statusCode});
  final String message;
  final String? code;
  final int? statusCode;
  @override
  String toString() => message;
}

/// Typed client for the community backend routes. Every JSON call goes through
/// [AuthApi.communityRequest], which prepends `/api/mobile` and attaches the
/// session token, so route allowlists and auth refresh stay in one place.
/// Media uploads use the app's own upload routes (`/api/mobile/upload` for
/// photos, `/api/media/uploads` for videos) with the same bearer token.
class CommunityApi {
  CommunityApi(this.auth);
  final AuthApi auth;

  static const _timeout = Duration(seconds: 12);

  /// Maps transport errors to friendly community exceptions.
  Future<dynamic> _guard(Future<dynamic> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on ApiException catch (error) {
      if (error.message == 'No internet connection.' ||
          error.message == 'Request timed out.') {
        throw const CommunityOfflineError();
      }
      throw CommunityApiException(
        error.message,
        code: error.code,
        statusCode: error.statusCode,
      );
    } on TimeoutException {
      throw const CommunityOfflineError();
    }
  }

  CommunityJson _map(dynamic value, String what) {
    if (value is! Map) {
      throw const CommunityApiException('Invalid server response.');
    }
    final data = value['data'];
    final payload = data is Map ? data : value;
    if (value['ok'] != true && value['success'] != true && data is! Map) {
      throw const CommunityApiException('Invalid server response.');
    }
    return CommunityJson.from(payload);
  }

  /// Parses the `data` list of the `{ok, data}` envelope into typed objects.
  /// Degrades to an empty list when the payload is missing or malformed.
  List<T> _parseList<T>(dynamic value, T Function(CommunityJson) fromJson) {
    final data = value is Map ? value['data'] : null;
    final payload = data is List ? data : (value is List ? value : const []);
    return payload
        .whereType<Map>()
        .map((e) => fromJson(CommunityJson.from(e)))
        .toList(growable: false);
  }

  /// Resolves a relative media URL (`/api/…`) to an absolute one using the
  /// app's API origin. Absolute http(s) URLs pass through unchanged.
  String resolveUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.startsWith('/api/')) return '${auth.baseUrl}$trimmed';
    return trimmed;
  }

  // --- Switch (runtime gate) -----------------------------------------------

  /// `GET /status` — the feature switch. Always answers when reachable.
  /// The payload may come bare or wrapped in the `{ok,data}` envelope.
  Future<CommunityStatus> status() async =>
      await statusOrNull() ?? const CommunityStatus();

  /// Like [status], but null when the server could not be asked, so a caller
  /// can tell "switched off" from "no connection".
  Future<CommunityStatus?> statusOrNull() async {
    try {
      final value = await _guard(
        () => auth.communityRequest('GET', '/community/status'),
      );
      if (value is Map && value['ok'] == true && value['data'] is Map) {
        return CommunityStatus.fromJson(
          CommunityJson.from(value['data'] as Map),
        );
      }
      if (value is Map) {
        return CommunityStatus.fromJson(CommunityJson.from(value));
      }
      return const CommunityStatus();
    } catch (_) {
      return null;
    }
  }

  // --- Feed & home ----------------------------------------------------------

  /// Interleaved home feed (posts and sections in one cursor list).
  Future<CommunityFeedPage> homeFeed({String? cursor, int limit = 20}) async {
    final query = <String, String>{'limit': '$limit', 'cursor': ?cursor};
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/home?${Uri(queryParameters: query).query}',
      ),
    );
    final page = value is Map && value['data'] is Map
        ? CommunityFeedPage.fromJson(CommunityJson.from(value['data'] as Map))
        : CommunityFeedPage.empty();
    return page;
  }

  /// Plain cursor-paginated post feed (optionally by tag).
  Future<CommunityFeedPage> feed({
    String? cursor,
    String? tag,
    int limit = 20,
  }) async {
    final query = <String, String>{
      'limit': '$limit',
      'cursor': ?cursor,
      'tag': ?tag,
    };
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/feed?${Uri(queryParameters: query).query}',
      ),
    );
    final page = value is Map && value['data'] is Map
        ? CommunityFeedPage.fromJson(CommunityJson.from(value['data'] as Map))
        : CommunityFeedPage.empty();
    return page;
  }

  Future<CommunityPost> createPost({
    required String bodyText,
    List<String> mediaAssetIds = const [],
    List<String> tags = const [],
    DateTime? scheduledAt,
    bool draft = false,
    String audience = 'EVERYONE',
    bool commentsEnabled = true,
    bool sharingEnabled = true,
    required String clientPostId,
  }) async {
    final body = <String, dynamic>{
      'bodyText': bodyText,
      if (mediaAssetIds.isNotEmpty) 'mediaAssetIds': mediaAssetIds,
      if (tags.isNotEmpty) 'tags': tags,
      if (scheduledAt != null)
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      'draft': draft,
      'audience': audience,
      'commentsEnabled': commentsEnabled,
      'sharingEnabled': sharingEnabled,
      'clientPostId': clientPostId,
    };
    final value = await _guard(
      () => auth.communityRequest('POST', '/community/posts', body: body),
    );
    return CommunityPost.fromJson(_map(value, 'post'));
  }

  Future<void> updatePost(
    String id, {
    String? bodyText,
    String? audience,
    bool? commentsEnabled,
    bool? sharingEnabled,
    DateTime? scheduledAt,
    List<String>? tags,
    List<String>? mediaAssetIds,
  }) async {
    final body = <String, dynamic>{
      'bodyText': ?bodyText,
      'audience': ?audience,
      'commentsEnabled': ?commentsEnabled,
      'sharingEnabled': ?sharingEnabled,
      'scheduledAt': ?(scheduledAt?.toUtc().toIso8601String()),
      'tags': ?tags,
      'mediaAssetIds': ?mediaAssetIds,
    };
    await _guard(
      () => auth.communityRequest('PATCH', '/community/posts/$id', body: body),
    );
  }

  Future<void> publishNow(String id) => _guard(
    () => auth.communityRequest('POST', '/community/posts/$id/publish'),
  );

  Future<void> cancelScheduled(String id) => _guard(
    () => auth.communityRequest('POST', '/community/posts/$id/cancel'),
  );

  Future<void> deletePost(String id) =>
      _guard(() => auth.communityRequest('DELETE', '/community/posts/$id'));

  Future<CommunityPost> post(String id) async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/posts/$id'),
    );
    return CommunityPost.fromJson(_map(value, 'post'));
  }

  Future<List<CommunityPost>> myPosts({String? status}) async {
    final query = status == null ? '' : '?status=$status';
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/posts/mine$query'),
    );
    final data = value is Map ? value['data'] : null;
    final items = data is Map ? data['items'] : null;
    return items is List
        ? items
              .whereType<Map>()
              .map((e) => CommunityPost.fromJson(CommunityJson.from(e)))
              .toList()
        : const [];
  }

  Future<void> toggleReaction(String postId) async {
    await _guard(
      () => auth.communityRequest('POST', '/community/posts/$postId/reactions'),
    );
  }

  Future<CommunityJson> reaction(String postId, {required bool active}) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/posts/$postId/reactions',
        body: {'active': active},
      ),
    );
    return _map(value, 'reaction');
  }

  Future<List<CommunityComment>> comments(String postId) async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/posts/$postId/comments'),
    );
    return _parseList(value, CommunityComment.fromJson);
  }

  Future<CommunityComment> addComment(
    String postId,
    String bodyText, {
    String? parentId,
    required String clientCommentId,
  }) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/posts/$postId/comments',
        body: {
          'bodyText': bodyText,
          'clientCommentId': clientCommentId,
          'parentId': ?parentId,
        },
      ),
    );
    return CommunityComment.fromJson(_map(value, 'comment'));
  }

  Future<void> deleteComment(String commentId) => _guard(
    () => auth.communityRequest('DELETE', '/community/comments/$commentId'),
  );

  Future<void> share(String postId, {String channel = 'inapp'}) async {
    await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/posts/$postId/shares',
        body: {'channel': channel},
      ),
    );
  }

  // --- Media ----------------------------------------------------------------

  /// Uploads one photo through the mobile upload route and returns the media
  /// asset id to put in `mediaAssetIds` (contract: `purpose=GENERAL_MEDIA`).
  Future<String> uploadPhoto(List<int> bytes, String mime) async {
    if (bytes.isEmpty ||
        bytes.length > 12 * 1024 * 1024 ||
        !['image/jpeg', 'image/png', 'image/webp'].contains(mime)) {
      throw const CommunityApiException('ছবিটি আপলোড করা যায়নি।');
    }
    final token = await auth.storage.readAccessToken();
    if (token == null) {
      throw const CommunityApiException('Session expired.', statusCode: 401);
    }
    final boundary = 'prani-${DateTime.now().microsecondsSinceEpoch}';
    final extension = mime == 'image/png'
        ? 'png'
        : mime == 'image/webp'
        ? 'webp'
        : 'jpg';
    final client = HttpClient();
    try {
      final request = await client
          .postUrl(Uri.parse('${auth.baseUrl}/api/mobile/upload'))
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      request.add(
        utf8.encode(
          '--$boundary\r\nContent-Disposition: form-data; name="purpose"\r\n\r\nGENERAL_MEDIA\r\n'
          '--$boundary\r\nContent-Disposition: form-data; name="file"; filename="photo.$extension"\r\n'
          'Content-Type: $mime\r\n\r\n',
        ),
      );
      request.add(bytes);
      request.add(utf8.encode('\r\n--$boundary--\r\n'));
      final response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const CommunityApiException('ছবিটি আপলোড করা যায়নি।');
      }
      final decoded = jsonDecode(body);
      final data = decoded is Map ? decoded['data'] : null;
      final map = data is Map ? data : (decoded is Map ? decoded : null);
      final id = map?['mediaId'] ?? map?['fileId'] ?? map?['id'];
      if (id is! String || id.isEmpty) {
        throw const CommunityApiException('ছবিটি আপলোড করা যায়নি।');
      }
      return id;
    } on CommunityApiException {
      rethrow;
    } catch (_) {
      throw const CommunityOfflineError();
    } finally {
      client.close(force: true);
    }
  }

  /// Uploads one picked video to `/api/media/uploads` (init → parts → complete)
  /// with the contract's `purpose=EDUCATIONAL_CONTENT` and returns the media id.
  Future<String> uploadVideo(PlatformFile selected) async {
    final path = selected.path;
    final ext = selected.extension?.toLowerCase();
    final mime = {
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
    }[ext];
    if (path == null ||
        mime == null ||
        selected.size <= 0 ||
        selected.size > 200 * 1024 * 1024) {
      throw const CommunityApiException('ভিডিওটি আপলোড করা যায়নি।');
    }
    final file = File(path);
    final init = await _guard(
      () => auth.communityRequest(
        'POST',
        '/api/media/uploads',
        body: {
          'fileName': selected.name,
          'mimeType': mime,
          'sizeBytes': selected.size,
          'purpose': 'EDUCATIONAL_CONTENT',
        },
      ),
    );
    final initPayload = (init['data'] is Map ? init['data'] : init) as Map;
    final id = initPayload['uploadId'] as String?;
    if (id == null || id.isEmpty) {
      throw const CommunityApiException('ভিডিওটি আপলোড করা যায়নি।');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    Future<String?> put(String url, int start, int end) async {
      final uri = Uri.parse(url);
      if (uri.scheme != 'https' && uri.scheme != 'http') {
        throw const FormatException('Invalid upload URL');
      }
      final request = await client.putUrl(uri);
      request.contentLength = end - start;
      await request.addStream(file.openRead(start, end));
      final response = await request.close();
      final etag = response.headers
          .value(HttpHeaders.etagHeader)
          ?.replaceAll('"', '');
      await response.drain<void>();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CommunityApiException('ভিডিওটি আপলোড করা যায়নি।');
      }
      return etag;
    }

    try {
      final parts = <Map<String, dynamic>>[];
      if (initPayload['mode'] == 'SINGLE') {
        await put(initPayload['uploadUrl'] as String, 0, selected.size);
      } else if (initPayload['mode'] == 'MULTIPART') {
        final size = initPayload['partSizeBytes'] as int;
        final count = initPayload['partCount'] as int;
        for (var first = 1; first <= count; first += 20) {
          final numbers = [
            for (var n = first; n <= count && n < first + 20; n++) n,
          ];
          final signed = await _guard(
            () => auth.communityRequest(
              'POST',
              '/api/media/uploads/$id/parts',
              body: {'partNumbers': numbers},
            ),
          );
          final payload =
              (signed['data'] is Map ? signed['data'] : signed) as Map;
          for (final part in (payload['parts'] as List).whereType<Map>()) {
            final n = part['partNumber'] as int;
            final start = (n - 1) * size;
            final end = (start + size).clamp(0, selected.size);
            final etag = await put(part['url'] as String, start, end);
            if (etag == null || etag.isEmpty) {
              throw const FormatException('Missing upload ETag');
            }
            parts.add({
              'partNumber': n,
              'etag': etag,
              'sizeBytes': end - start,
            });
          }
        }
      } else {
        throw const FormatException('Unknown upload mode');
      }
      final done = await _guard(
        () => auth.communityRequest(
          'POST',
          '/api/media/uploads/$id/complete',
          body: {if (parts.isNotEmpty) 'parts': parts},
        ),
      );
      final payload = (done['data'] is Map ? done['data'] : done) as Map;
      final mediaId = payload['mediaId'] as String?;
      if (mediaId == null || mediaId.isEmpty) {
        throw const CommunityApiException('ভিডিওটি আপলোড করা যায়নি।');
      }
      return mediaId;
    } catch (_) {
      try {
        await _guard(
          () => auth.communityRequest(
            'POST',
            '/api/media/uploads/$id/abort',
            body: {},
          ),
        );
      } catch (_) {}
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  // --- Search ---------------------------------------------------------------

  Future<CommunitySearchResults> search(String query) async {
    if (query.trim().isEmpty) return const CommunitySearchResults();
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/search?q=${Uri.encodeQueryComponent(query.trim())}',
      ),
    );
    return CommunitySearchResults.fromJson(_map(value, 'search'));
  }

  // --- Notifications --------------------------------------------------------

  Future<List<CommunityNotificationItem>> notifications(
    String scope, {
    int limit = 50,
  }) async {
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/notifications?scope=$scope&limit=$limit',
      ),
    );
    return _parseList(value, CommunityNotificationItem.fromJson);
  }

  Future<CommunityUnread> unreadCounts() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/notifications/unread'),
    );
    return CommunityUnread.fromJson(_map(value, 'unread'));
  }

  /// Marks notifications read. Pass `all: true` with `scope` to mark every
  /// notification of a scope read at once (contract `{all:true,scope}`).
  Future<void> markNotificationsRead(
    List<String> ids, {
    bool all = false,
    String? scope,
  }) async {
    if (ids.isEmpty && !all) return;
    await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/notifications/read',
        body: all
            ? {'all': true, 'scope': scope ?? 'GENERAL'}
            : {'notificationIds': ids},
      ),
    );
  }

  Future<List<CommunityJson>> notificationPrefs() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/notifications/prefs'),
    );
    return _parseList(value, CommunityJson.from);
  }

  Future<void> updateNotificationPref(
    String type, {
    required bool pushEnabled,
    required bool inAppEnabled,
  }) async {
    await _guard(
      () => auth.communityRequest(
        'PUT',
        '/community/notifications/prefs',
        body: {
          'type': type,
          'pushEnabled': pushEnabled,
          'inAppEnabled': inAppEnabled,
        },
      ),
    );
  }

  // --- Profile --------------------------------------------------------------

  /// `GET /profile/:id` — optionally pages the posts with `cursor`.
  Future<CommunityProfileSummary> profile(
    String userId, {
    String? cursor,
  }) async {
    final query = cursor == null
        ? ''
        : '?cursor=${Uri.encodeQueryComponent(cursor)}';
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/profile/$userId$query'),
    );
    return CommunityProfileSummary.fromJson(_map(value, 'profile'));
  }

  Future<CommunityProfileSummary> profileDetails(String userId) async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/profile/$userId/details'),
    );
    return CommunityProfileSummary.fromJson(_map(value, 'profile'));
  }

  Future<void> follow(String userId) => _guard(
    () => auth.communityRequest('POST', '/community/profile/$userId/follow'),
  );

  Future<void> unfollow(String userId) => _guard(
    () => auth.communityRequest('DELETE', '/community/profile/$userId/follow'),
  );

  Future<void> block(String userId) => _guard(
    () => auth.communityRequest('POST', '/community/profile/$userId/block'),
  );

  /// `GET /blocks` — the people this member has blocked.
  Future<List<CommunityJson>> blocks() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/blocks'),
    );
    return value is List
        ? value.whereType<Map>().map(CommunityJson.from).toList()
        : const [];
  }

  Future<void> unblock(String userId) => _guard(
    () => auth.communityRequest('DELETE', '/community/profile/$userId/block'),
  );

  Future<void> report(String targetType, String targetId, String reasonCode) =>
      _guard(
        () => auth.communityRequest(
          'POST',
          '/community/reports',
          body: {
            'targetType': targetType,
            'targetId': targetId,
            'reasonCode': reasonCode,
          },
        ),
      );

  Future<void> reportMessage(String messageId, String reasonCode) => _guard(
    () => auth.communityRequest(
      'POST',
      '/community/reports/message',
      body: {'messageId': messageId, 'reasonCode': reasonCode},
    ),
  );

  // --- Messaging ------------------------------------------------------------

  Future<List<CommunityConversation>> inbox() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/messages/conversations'),
    );
    return _parseList(value, CommunityConversation.fromJson);
  }

  Future<CommunityJson> startConversation(String userId) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/messages/conversations',
        body: {'userId': userId},
      ),
    );
    return _map(value, 'conversation');
  }

  Future<List<CommunityMessage>> messages(
    String conversationId, {
    String? before,
  }) async {
    final query = before == null
        ? ''
        : '?before=${Uri.encodeQueryComponent(before)}';
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/messages/conversations/$conversationId/messages$query',
      ),
    );
    return _parseList(value, CommunityMessage.fromJson);
  }

  Future<CommunityMessage> sendMessage(
    String conversationId,
    String text,
    String clientMessageId,
  ) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/messages/conversations/$conversationId/messages',
        body: {'bodyText': text, 'clientMessageId': clientMessageId},
      ),
    );
    return CommunityMessage.fromJson(_map(value, 'message'));
  }

  Future<void> markConversationRead(String conversationId, String messageId) =>
      _guard(
        () => auth.communityRequest(
          'POST',
          '/community/messages/conversations/$conversationId/read',
          body: {'messageId': messageId},
        ),
      );

  Future<void> hideConversation(String conversationId, String messageId) =>
      _guard(
        () => auth.communityRequest(
          'POST',
          '/community/messages/conversations/$conversationId/hide',
          body: {'messageId': messageId},
        ),
      );

  Future<void> muteConversation(String conversationId) => _guard(
    () => auth.communityRequest(
      'POST',
      '/community/messages/conversations/$conversationId/mute',
    ),
  );

  /// `GET /community/doctor/messaging` — returns both flags. Non-doctors get
  /// a 403; the screen shows the switch only when `isDoctor` is true.
  Future<CommunityJson> messagingSettingFull() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/doctor/messaging'),
    );
    return _map(value, 'setting');
  }

  Future<bool> messagingSetting() async {
    try {
      final map = await messagingSettingFull();
      return map['acceptsMessages'] is bool
          ? map['acceptsMessages'] as bool
          : true;
    } on CommunityApiException {
      return true;
    }
  }

  Future<void> setMessaging(bool accepts) => _guard(
    () => auth.communityRequest(
      'PATCH',
      '/community/doctor/messaging',
      body: {'acceptsMessages': accepts},
    ),
  );

  // --- Courses, learner -----------------------------------------------------

  Future<List<CommunityCourse>> courses() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/courses'),
    );
    return _parseList(value, CommunityCourse.fromJson);
  }

  Future<CommunityCourse> course(String id) async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/courses/$id'),
    );
    return CommunityCourse.fromJson(_map(value, 'course'));
  }

  /// `POST /courses/:id/purchase` → `{status:OWNED}` or `{status:PENDING,
  /// orderId, redirectUrl}`.
  Future<CommunityJson> purchaseCourse(String id) async {
    final value = await _guard(
      () => auth.communityRequest('POST', '/community/courses/$id/purchase'),
    );
    return _map(value, 'order');
  }

  /// `POST /courses/orders/:orderId/verify` → `{status:PAID|PENDING|FAILED,
  /// owned}`. Complete only when `owned` is true.
  Future<CommunityJson> verifyOrder(String orderId) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/courses/orders/$orderId/verify',
      ),
    );
    return _map(value, 'order');
  }

  Future<CommunityJson> lessonPlayback(String courseId, String lessonId) async {
    final value = await _guard(
      () => auth.communityRequest(
        'GET',
        '/community/courses/$courseId/lessons/$lessonId/playback',
      ),
    );
    return _map(value, 'playback');
  }

  Future<void> saveLessonProgress(
    String courseId,
    String lessonId,
    int seconds, {
    bool? completed,
  }) => _guard(
    () => auth.communityRequest(
      'POST',
      '/community/courses/$courseId/lessons/$lessonId/progress',
      body: {'seconds': seconds, 'completed': ?completed},
    ),
  );

  // --- Courses, doctor ------------------------------------------------------

  Future<List<CommunityCourse>> doctorCourses() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/doctor/courses'),
    );
    return _parseList(value, CommunityCourse.fromJson);
  }

  Future<CommunityEarnings> earnings() async {
    final value = await _guard(
      () => auth.communityRequest('GET', '/community/doctor/earnings'),
    );
    return CommunityEarnings.fromJson(_map(value, 'earnings'));
  }

  Future<CommunityCourse> createCourse({
    required String title,
    required String description,
    required int priceBdt,
    String? coverAssetId,
  }) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/courses',
        body: {
          'title': title,
          'description': description,
          'priceBdt': priceBdt,
          'coverAssetId': ?coverAssetId,
        },
      ),
    );
    return CommunityCourse.fromJson(_map(value, 'course'));
  }

  Future<CommunityCourse> updateCourse(
    String id, {
    String? title,
    String? description,
    int? priceBdt,
    String? coverAssetId,
  }) async {
    final value = await _guard(
      () => auth.communityRequest(
        'PUT',
        '/community/courses/$id',
        body: {
          'title': ?title,
          'description': ?description,
          'priceBdt': ?priceBdt,
          'coverAssetId': ?coverAssetId,
        },
      ),
    );
    return CommunityCourse.fromJson(_map(value, 'course'));
  }

  Future<void> submitCourse(String id) => _guard(
    () => auth.communityRequest('POST', '/community/courses/$id/submit'),
  );

  Future<void> archiveCourse(String id) => _guard(
    () => auth.communityRequest('POST', '/community/courses/$id/archive'),
  );

  Future<CommunityLesson> createLesson(
    String courseId, {
    required String title,
    required String mediaAssetId,
    required bool isFree,
    int previewSeconds = 0,
  }) async {
    final value = await _guard(
      () => auth.communityRequest(
        'POST',
        '/community/courses/$courseId/lessons',
        body: {
          'title': title,
          'mediaAssetId': mediaAssetId,
          'isFree': isFree,
          'previewSeconds': previewSeconds,
        },
      ),
    );
    final data = _map(value, 'lesson');
    return CommunityLesson.fromJson(data);
  }

  Future<void> updateLesson(
    String courseId,
    String lessonId, {
    String? title,
    String? mediaAssetId,
    bool? isFree,
    int? previewSeconds,
  }) => _guard(
    () => auth.communityRequest(
      'PUT',
      '/community/courses/$courseId/lessons/$lessonId',
      body: {
        'title': ?title,
        'mediaAssetId': ?mediaAssetId,
        'isFree': ?isFree,
        'previewSeconds': ?previewSeconds,
      },
    ),
  );

  Future<void> deleteLesson(String courseId, String lessonId) => _guard(
    () => auth.communityRequest(
      'DELETE',
      '/community/courses/$courseId/lessons/$lessonId',
    ),
  );

  Future<void> orderLessons(String courseId, List<String> lessonIds) => _guard(
    () => auth.communityRequest(
      'PUT',
      '/community/courses/$courseId/lesson-order',
      body: {'lessonIds': lessonIds},
    ),
  );
}
