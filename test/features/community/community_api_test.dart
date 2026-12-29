import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';

import 'community_test_fixtures.dart';

void main() {
  test('homeFeed unwraps the ok/data envelope with posts and sections', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) => {
        'items': [
          {'type': 'post', 'post': communityPostJson()},
          {'type': 'section', 'section': {'key': 'courses', 'title': 'কোর্স'}},
        ],
        'nextCursor': 'c2',
      },
    );
    final page = await CommunityApi(auth).homeFeed();
    expect(calls.single, 'GET /community/home?limit=20');
    expect(page.items, hasLength(2));
    expect(page.items.first.type, 'post');
    expect(page.items.first.post?.bodyText, 'গরুর খাদ্য নিয়ে আলোচনা');
    expect(page.items.last.section?.title, 'কোর্স');
    expect(page.nextCursor, 'c2');
    expect(page.hasMore, isTrue);
  });

  test('feed passes a cursor and returns an empty page on missing data', () async {
    final auth = communityAuthApi(
      handler: (method, path, body) => {'items': <Object>[], 'nextCursor': ''},
    );
    final page = await CommunityApi(auth).feed(cursor: 'c1');
    expect(page.items, isEmpty);
    expect(page.hasMore, isFalse);
  });

  test('createPost sends text, draft flag and audience', () async {
    Map<String, dynamic>? sent;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/posts') {
          sent = body;
          return communityPostJson();
        }
        return {};
      },
    );
    final post = await CommunityApi(auth).createPost(
      bodyText: 'হ্যালো',
      draft: true,
      audience: 'FOLLOWERS',
      clientPostId: 'cp1',
    );
    expect(sent!['bodyText'], 'হ্যালো');
    expect(sent!['draft'], isTrue);
    expect(sent!['audience'], 'FOLLOWERS');
    expect(sent!['clientPostId'], 'cp1');
    expect(sent!['commentsEnabled'], isTrue);
    expect(sent!['sharingEnabled'], isTrue);
    expect(post.id, 'p1');
  });

  test('createPost serialises scheduledAt as UTC ISO', () async {
    Map<String, dynamic>? sent;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/posts') {
          sent = body;
          return communityPostJson(status: 'SCHEDULED');
        }
        return {};
      },
    );
    final when = DateTime.utc(2027, 1, 1, 2, 0);
    await CommunityApi(auth).createPost(
      bodyText: 'x',
      scheduledAt: when,
      clientPostId: 'cp2',
    );
    expect(sent!['scheduledAt'], '2027-01-01T02:00:00.000Z');
  });

  test('updatePost only includes set fields', () async {
    Map<String, dynamic>? sent;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (method == 'PATCH' && path == '/community/posts/p1') {
          sent = body;
        }
        return {};
      },
    );
    await CommunityApi(auth)
        .updatePost('p1', commentsEnabled: false, sharingEnabled: false);
    expect(sent!.keys, containsAll(['commentsEnabled', 'sharingEnabled']));
    expect(sent!.containsKey('bodyText'), isFalse);
    expect(sent!.containsKey('audience'), isFalse);
  });

  test('myPosts passes the status query and parses the items list', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) => {
        'items': [
          communityPostJson(id: 'd1', status: 'SCHEDULED'),
        ],
      },
    );
    final posts = await CommunityApi(auth).myPosts(status: 'SCHEDULED');
    expect(calls.single, 'GET /community/posts/mine?status=SCHEDULED');
    expect(posts.single.id, 'd1');
    expect(posts.single.status, 'SCHEDULED');
  });

  test('toggleReaction hits the reactions endpoint', () async {
    final calls = <String>[];
    final auth = communityAuthApi(calls: calls, handler: (_, _, _) => {});
    await CommunityApi(auth).toggleReaction('p1');
    expect(calls.single, 'POST /community/posts/p1/reactions');
  });

  test('search encodes the query and returns typed sections', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) => {
        'profiles': [
          {'userId': 'u9', 'name': 'ডা. করিম', 'role': 'DOCTOR'},
        ],
        'posts': [communityPostJson(id: 'p9', authorName: 'করিম')],
        'courses': [communityCourseJson(id: 'c9', title: 'পোলট্রি')],
      },
    );
    final results = await CommunityApi(auth).search('ডাক্তার');
    expect(calls.single, 'GET /community/search?q=%E0%A6%A1%E0%A6%BE%E0%A6%95%E0%A7%8D%E0%A6%A4%E0%A6%BE%E0%A6%B0');
    expect(results.profiles.single['userId'], 'u9');
    expect(results.posts.single.id, 'p9');
    expect(results.courses.single.title, 'পোলট্রি');
    expect(results.isEmpty, isFalse);
  });

  test('notifications fetch per scope and unread counts parse', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/notifications/unread') {
          return {'GENERAL': 2, 'FARM': 0};
        }
        return [
          {
            'id': 'n1',
            'type': 'LIKE',
            'scope': 'GENERAL',
            'createdAt': '2026-12-28T10:00:00',
            'payload': {'actorName': 'করিম'},
          },
        ];
      },
    );
    final api = CommunityApi(auth);
    final items = await api.notifications('GENERAL');
    expect(calls.single, 'GET /community/notifications?scope=GENERAL&limit=50');
    expect(items.single.type, 'LIKE');
    expect(items.single.scope, 'GENERAL');
    final unread = await api.unreadCounts();
    expect(unread.general, 2);
    expect(unread.farm, 0);
    expect(unread.total, 2);
  });

  test('markNotificationsRead posts the ids', () async {
    final calls = <String>[];
    final auth = communityAuthApi(calls: calls, handler: (_, _, _) => {});
    await CommunityApi(auth).markNotificationsRead(['n1', 'n2']);
    expect(calls.single, 'POST /community/notifications/read');
  });

  test('profile and profileDetails parse the nested profile payload', () async {
    final auth = communityAuthApi(
      handler: (method, path, body) =>
          communityProfileJson(posts: [communityPostJson(id: 'p2')]),
    );
    final api = CommunityApi(auth);
    final summary = await api.profile('u1');
    expect(summary.userId, 'u1');
    expect(summary.name, 'ডা. রহমান');
    expect(summary.canMessage, isTrue);
    expect(summary.posts.single.id, 'p2');
    final details = await api.profileDetails('u1');
    expect(details.followers, 12);
    expect(details.role, 'DOCTOR');
  });

  test('messagingSetting defaults to true when the route is unavailable', () async {
    final auth = communityAuthApi(
      handler: (method, path, body) => throw const ApiException('Not found'),
    );
    expect(await CommunityApi(auth).messagingSetting(), isTrue);
  });

  test('setMessaging sends the boolean', () async {
    final calls = <String>[];
    final auth = communityAuthApi(calls: calls, handler: (_, _, _) => {});
    await CommunityApi(auth).setMessaging(false);
    expect(calls.single, 'PATCH /community/doctor/messaging');
  });

  test('conversation and message endpoints hit the right routes', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/messages/conversations' && method == 'GET') {
          return [
            {
              'id': 'c1',
              'userAId': 'u1',
              'userBId': 'u2',
              'unread': true,
              'payload': {'peerName': 'করিম'},
              'messages': [
                {
                  'id': 'm1',
                  'conversationId': 'c1',
                  'senderId': 'u2',
                  'clientMessageId': 'x1',
                  'bodyText': 'নমস্কার',
                  'status': 'DELIVERED',
                  'createdAt': '2026-12-28T10:00:00',
                },
              ],
            },
          ];
        }
        if (path == '/community/messages/conversations' && method == 'POST') {
          return {'id': 'c1'};
        }
        if (path == '/community/messages/conversations/c1/messages' &&
            method == 'POST') {
          return {
            'id': 'm2',
            'conversationId': 'c1',
            'senderId': 'u1',
            'clientMessageId': body!['clientMessageId'],
            'bodyText': body['bodyText'],
            'status': 'SENT',
            'createdAt': '2026-12-28T10:01:00',
          };
        }
        return [
          {
            'id': 'm1',
            'conversationId': 'c1',
            'senderId': 'u2',
            'clientMessageId': 'x1',
            'bodyText': 'নমস্কার',
            'status': 'DELIVERED',
            'createdAt': '2026-12-28T10:00:00',
          },
        ];
      },
    );
    final api = CommunityApi(auth);
    final inbox = await api.inbox();
    expect(inbox.single.id, 'c1');
    expect(inbox.single.unread, isTrue);
    expect(inbox.single.lastMessage?.bodyText, 'নমস্কার');

    final conversation = await api.startConversation('u2');
    expect(conversation['id'], 'c1');

    final messages = await api.messages('c1');
    expect(messages.single.senderId, 'u2');

    final sent = await api.sendMessage('c1', 'আসসালামু', 'client-42');
    expect(sent.clientMessageId, 'client-42');
    expect(sent.bodyText, 'আসসালামু');
    expect(calls, contains('POST /community/messages/conversations/c1/messages'));
  });

  test('course and purchase endpoints', () async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/courses/c1' && method == 'GET') {
          return communityCourseJson();
        }
        if (path == '/community/courses' && method == 'GET') {
          return [communityCourseJson()];
        }
        if (path == '/community/courses/c1/purchase') {
          return {'id': 'o1', 'status': 'PAID'};
        }
        return {};
      },
    );
    final api = CommunityApi(auth);
    final course = await api.course('c1');
    expect(course.title, 'গবাদি পশুর পুষ্টি');
    expect(course.lessons, hasLength(2));
    expect(course.isFree, isFalse);
    final list = await api.courses();
    expect(list.single.id, 'c1');
    final order = await api.purchaseCourse('c1');
    expect(order['status'], 'PAID');
    expect(calls, contains('POST /community/courses/c1/purchase'));
  });

  test('offline transport maps to CommunityOfflineError', () async {
    final auth = communityAuthApi(offline: true);
    expect(
      CommunityApi(auth).homeFeed(),
      throwsA(isA<CommunityOfflineError>()),
    );
  });

  test('server errors map to CommunityApiException', () async {
    final auth = communityAuthApi(
      failWith: const ApiException('Over quota', statusCode: 429),
    );
    expect(
      CommunityApi(auth).homeFeed(),
      throwsA(
        isA<CommunityApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          429,
        ),
      ),
    );
  });
}
