import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

/// Token store used by every community fixture.
class CommunityTestStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> readAccessToken() async => 'test-access';

  @override
  Future<String?> readRefreshToken() async => 'test-refresh';

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

/// Wraps a handler so `GET /community/status` answers `{enabled: true}`.
///
/// Screens that gate themselves on the runtime status switch (home feed,
/// home section) call the status endpoint once at startup; the default
/// handler payload would otherwise disable the whole screen.
Object? Function(String method, String path, Map<String, dynamic>? body)
withStatus(
  Object? Function(String method, String path, Map<String, dynamic>? body)?
  inner,
) {
  return (method, path, body) {
    if (path == '/community/status') {
      return <String, dynamic>{'enabled': true};
    }
    return inner?.call(method, path, body) ?? const {};
  };
}

/// Returns an [AuthApi] wired to a scripted community transport.
///
/// [handler] receives every (method, path, body) and must return the `data`
/// payload of the `{ok, data}` envelope. When [offline] is true every call
/// fails like a lost connection; [failWith] makes every call throw.
AuthApi communityAuthApi({
  Object? Function(String method, String path, Map<String, dynamic>? body)?
  handler,
  bool offline = false,
  Object? failWith,
  List<String>? calls,
}) {
  assert(
    handler != null || offline || failWith != null,
    'a handler or failure mode is required',
  );
  return AuthApi(
    baseUrl: 'http://test',
    storage: CommunityTestStore(),
    transport: (method, path, body, token) async {
      // Complete on a later event-loop turn so FutureBuilder (which attaches
      // its listener on the next frame) is already listening when the future
      // settles — otherwise a rejecting future reports an unhandled error.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (calls != null) calls.add('$method $path');
      if (offline) throw const ApiException('No internet connection.');
      if (failWith != null) throw failWith;
      final data = handler!(method, path, body);
      return {'ok': true, 'data': data};
    },
  );
}

/// A post JSON as the backend returns it.
Map<String, dynamic> communityPostJson({
  String id = 'p1',
  String authorId = 'u1',
  String authorName = 'ডা. রহমান',
  bool authorIsDoctor = false,
  String bodyText = 'গরুর খাদ্য নিয়ে আলোচনা',
  String status = 'PUBLISHED',
  String? scheduledAt,
  int likeCount = 4,
  int commentCount = 2,
  int shareCount = 1,
  bool liked = false,
  String createdAt = '2026-12-28T10:00:00',
  List<Map<String, dynamic>> media = const [],
}) => {
  'id': id,
  'authorId': authorId,
  'authorName': authorName,
  'authorIsDoctor': authorIsDoctor,
  'bodyText': bodyText,
  'kind': media.isEmpty ? 'TEXT' : 'IMAGE',
  'status': status,
  'scheduledAt': scheduledAt,
  'audience': 'EVERYONE',
  'commentsEnabled': true,
  'sharingEnabled': true,
  'commentCount': commentCount,
  'likeCount': likeCount,
  'shareCount': shareCount,
  'createdAt': createdAt,
  'liked': liked,
  'media': media,
};

/// A course JSON as the backend returns it.
Map<String, dynamic> communityCourseJson({
  String id = 'c1',
  String title = 'গবাদি পশুর পুষ্টি',
  String description = 'দুধ ও মাংসের জন্য সঠিক খাদ্য তালিকা।',
  int priceBdt = 299,
  String status = 'PUBLISHED',
  int freeLessonCount = 1,
  List<Map<String, dynamic>>? lessons,
}) => {
  'id': id,
  'doctorId': 'doc1',
  'title': title,
  'description': description,
  'priceBdt': priceBdt,
  'status': status,
  'freeLessonCount': freeLessonCount,
  'lessons': lessons ?? const [
    {
      'id': 'l1',
      'courseId': 'c1',
      'title': 'ভূমিকা',
      'sortOrder': 1,
      'isFree': true,
    },
    {
      'id': 'l2',
      'courseId': 'c1',
      'title': 'খাদ্য তালিকা',
      'sortOrder': 2,
      'isFree': false,
    },
  ],
  'publishedAt': '2026-12-01T09:00:00',
};

/// A profile summary as the backend returns it.
Map<String, dynamic> communityProfileJson({
  String userId = 'u1',
  String name = 'ডা. রহমান',
  String role = 'DOCTOR',
  String area = 'ঢাকা',
  int followers = 12,
  int following = 3,
  bool isFollowing = false,
  bool acceptsMessages = true,
  bool canMessage = true,
  List<Map<String, dynamic>> posts = const [],
  List<Map<String, dynamic>> courses = const [],
}) => {
  'userId': userId,
  'name': name,
  'role': role,
  'area': area,
  'profile': {
    'acceptsMessages': acceptsMessages,
    'canMessage': canMessage,
  },
  'posts': posts,
  'courses': courses,
  'followers': followers,
  'following': following,
  'isFollowing': isFollowing,
};
