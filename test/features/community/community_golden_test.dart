/// Golden screenshots for the community feature (design-png 01–15).
///
/// Each case renders one screen with the real Noto Sans Bengali font and
/// writes a PNG into `reports/agent-work/community-completion-2026-12-29/
/// goldens-user/`. Every captured screen is also rendered at the three
/// viewport widths the design handoff asks for (320/360/393 dp), in light and
/// dark, with Bengali text at 1.3× scale on the narrowest width. Nothing here
/// talks to a server: the fake transport answers exactly the contract's JSON
/// (API-CONTRACT.md), the same fixtures the widget tests use.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/chat.dart';
import 'package:pranidoctor_user/features/community/screens/course.dart';
import 'package:pranidoctor_user/features/community/screens/create_post.dart';
import 'package:pranidoctor_user/features/community/screens/home_feed.dart';
import 'package:pranidoctor_user/features/community/screens/inbox.dart';
import 'package:pranidoctor_user/features/community/screens/main_home.dart';
import 'package:pranidoctor_user/features/community/screens/messaging_settings.dart';
import 'package:pranidoctor_user/features/community/screens/notifications.dart';
import 'package:pranidoctor_user/features/community/screens/post_settings.dart';
import 'package:pranidoctor_user/features/community/screens/profile.dart';
import 'package:pranidoctor_user/features/community/screens/profile_details.dart';
import 'package:pranidoctor_user/features/community/screens/schedule_post.dart';
import 'package:pranidoctor_user/features/community/screens/scheduled_posts.dart';
import 'package:pranidoctor_user/features/community/screens/search.dart';
import 'package:pranidoctor_user/main.dart';

import 'community_test_fixtures.dart';

/// One community screen to photograph.
class _Case {
  const _Case(this.id, this.builder, {this.tapText, this.enterText});
  final String id;
  final Widget Function(CommunityApi api) builder;

  /// Tapped after the first settle (e.g. switching to the Farm tab).
  final String? tapText;

  /// Typed into the first TextField before settling (Search).
  final String? enterText;
}

Future<void> _paintAndCapture(
  WidgetTester tester,
  _Case entry,
  double width,
  double scale,
  Brightness brightness,
  String suffix,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final boundary = GlobalKey();
  final auth = communityAuthApi(handler: _handlerFor(entry.id));
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PraniDoctorUserApp.themeFor(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: entry.builder(CommunityApi(auth)),
      ),
    ),
  );
  await tester.pumpAndSettle(const Duration(milliseconds: 50));
  if (entry.enterText != null) {
    await tester.enterText(find.byType(TextField).first, entry.enterText!);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  }
  if (entry.tapText != null) {
    await tester.tap(find.text(entry.tapText!));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  }
  expect(tester.takeException(), isNull, reason: '${entry.id} threw at $suffix');
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('../reports/agent-work/community-completion-2026-12-29/goldens-user');
    await dir.create(recursive: true);
    await File('${dir.path}/${entry.id}-$suffix.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
  // Unmount so chat's 5s polling timer is cancelled before teardown.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

/// One handler per screen id (the fixture data the screen loads).
Object? Function(String method, String path, Map<String, dynamic>? body)
_handlerFor(String id) {
  switch (id) {
    case '01-Home':
    case '01-MainHome':
      return withStatus((method, path, body) {
        if (path.startsWith('/community/home')) {
          return {
            'items': [
              {
                'type': 'post',
                'post': communityPostJson(
                  id: 'p1',
                  bodyText: 'গরুর খাদ্য নিয়ে আলোচনা',
                  likeCount: 4,
                  commentCount: 2,
                  shareCount: 1,
                ),
              },
              {
                'type': 'section',
                'section': {
                  'key': 'courses',
                  'title': 'কোর্স',
                  'source': 'পাঠশালা',
                  'items': [
                    {
                      'id': 'card1',
                      'title': 'গবাদি পশুর পুষ্টি',
                      'subtitle': 'ডা. রহমান',
                      'badge': 'FREE',
                      'target': {'type': 'COURSE', 'id': 'c1'},
                    },
                    {
                      'id': 'card2',
                      'title': 'পোলট্রি পালন',
                      'subtitle': 'ডা. সামিরা',
                      'badge': 'LOCKED',
                      'target': {'type': 'COURSE', 'id': 'c2'},
                    },
                  ],
                },
              },
              {
                'type': 'post',
                'post': communityPostJson(
                  id: 'p2',
                  authorName: 'করিম',
                  authorIsDoctor: false,
                  bodyText: 'হাঁসের ডিম',
                  likeCount: 0,
                  commentCount: 0,
                  shareCount: 0,
                ),
              },
            ],
            'nextCursor': '',
          };
        }
        return <String, dynamic>{};
      });
    case '02-Notifications-General':
      return (method, path, body) {
        if (path == '/community/notifications?scope=GENERAL&limit=50') {
          return [
            {
              'id': 'n1',
              'type': 'LIKE',
              'scope': 'GENERAL',
              'title': 'করিম আপনার পোস্টে লাইক দিয়েছেন',
              'createdAt': '2026-12-28T10:00:00',
            },
            {
              'id': 'n2',
              'type': 'MESSAGE',
              'scope': 'GENERAL',
              'title': 'রহমান আপনাকে একটি বার্তা পাঠিয়েছেন',
              'createdAt': '2026-12-28T09:00:00',
              'payload': {'conversationId': 'c1'},
            },
            {
              'id': 'n3',
              'type': 'COURSE',
              'scope': 'GENERAL',
              'title': 'আপনার কোর্সটি অনুমোদিত হয়েছে',
              'readAt': '2026-12-28T11:00:00',
              'createdAt': '2026-12-28T08:00:00',
              'payload': {'courseId': 'c1'},
            },
          ];
        }
        return <Object>[];
      };
    case '03-Notifications-Farm':
      return (method, path, body) {
        if (path.contains('scope=FARM')) {
          return [
            {
              'id': 'nF1',
              'type': 'SYSTEM',
              'scope': 'FARM',
              'title': 'টিকা রিমাইন্ডার',
              'createdAt': '2026-12-28T10:00:00',
            },
            {
              'id': 'nF2',
              'type': 'SYSTEM',
              'scope': 'FARM',
              'title': 'খামার রিপোর্ট প্রস্তুত',
              'createdAt': '2026-12-28T07:00:00',
            },
          ];
        }
        return <Object>[];
      };
    case '04-Course':
      return (method, path, body) {
        if (path == '/community/courses/c1') {
          return communityCourseJson(
            lessons: const [
              {'id': 'l1', 'courseId': 'c1', 'title': 'ভূমিকা', 'sortOrder': 1, 'isFree': true},
              {'id': 'l2', 'courseId': 'c1', 'title': 'খাদ্য তালিকা', 'sortOrder': 2, 'isFree': false, 'locked': true},
              {'id': 'l3', 'courseId': 'c1', 'title': 'রোগ প্রতিরোধ', 'sortOrder': 3, 'isFree': false, 'locked': true},
            ],
          );
        }
        return <Object>[];
      };
    case '05-Chat':
      return (method, path, body) {
        if (path == '/community/messages/conversations/c1/messages') {
          return [
            {
              'id': 'm1',
              'conversationId': 'c1',
              'senderId': 'u2',
              'clientMessageId': 'x1',
              'bodyText': 'নমস্কার ডাক্তার, আমার গরুটির খাবার কমে গেছে।',
              'status': 'SENT',
              'createdAt': '2026-12-28T10:00:00',
              'mine': false,
            },
            {
              'id': 'm2',
              'conversationId': 'c1',
              'senderId': 'u1',
              'clientMessageId': 'x2',
              'bodyText': 'কতদিন ধরে? দুধের পরিমাণ কেমন?',
              'status': 'SENT',
              'createdAt': '2026-12-28T10:01:00',
              'mine': true,
            },
          ];
        }
        return <Object>[];
      };
    case '06-Profile':
      return (method, path, body) {
        if (path == '/community/profile/u1') {
          return communityProfileJson(
            posts: [
              communityPostJson(id: 'p1', bodyText: 'গরুর খাদ্য নিয়ে আলোচনা'),
              communityPostJson(id: 'p2', bodyText: 'ভ্যাকসিন তালিকা', likeCount: 3, commentCount: 1),
            ],
            courses: [communityCourseJson()],
          );
        }
        return <String, dynamic>{};
      };
    case '07-ProfileDetails':
      return (method, path, body) {
        if (path == '/community/profile/u1/details') {
          return communityProfileJson(courses: [communityCourseJson()]);
        }
        return <String, dynamic>{};
      };
    case '08-Inbox':
      return (method, path, body) {
        if (path == '/community/messages/conversations') {
          return [
            {
              'id': 'c1',
              'peerId': 'u2',
              'peerName': 'করিম',
              'peerIsDoctor': false,
              'lastMessageAt': '2026-12-28T10:00:00',
              'messages': [
                {'id': 'm1', 'bodyText': 'নমস্কার', 'mine': false, 'createdAt': '2026-12-28T10:00:00'},
              ],
              'unread': true,
              'unreadCount': 2,
              'muted': false,
            },
            {
              'id': 'c2',
              'peerId': 'u3',
              'peerName': 'সালমা',
              'peerIsDoctor': false,
              'lastMessageAt': '2026-12-28T09:00:00',
              'messages': [
                {'id': 'm2', 'bodyText': 'ধন্যবাদ!', 'mine': true, 'createdAt': '2026-12-28T09:00:00'},
              ],
              'unread': false,
              'unreadCount': 0,
              'muted': false,
            },
          ];
        }
        return <Object>[];
      };
    case '09-MessagingSettings':
      return (method, path, body) {
        if (path == '/community/doctor/messaging') {
          return {'isDoctor': true, 'acceptsMessages': true};
        }
        return <String, dynamic>{};
      };
    case '10-Search':
      return (method, path, body) {
        if (path.startsWith('/community/search?')) {
          return {
            'profiles': [
              {'userId': 'u9', 'name': 'ডা. করিম', 'role': 'DOCTOR'},
            ],
            'posts': [communityPostJson(id: 'p9', authorName: 'করিম')],
            'courses': [communityCourseJson(id: 'c9', title: 'পোলট্রি পালন')],
          };
        }
        return <String, dynamic>{};
      };
    case '12-CreatePost':
      return (method, path, body) => <String, dynamic>{};
    case '13-SchedulePost':
      return (method, path, body) => <String, dynamic>{};
    case '14-ScheduledPosts':
      return (method, path, body) {
        if (path == '/community/posts/mine?status=SCHEDULED') {
          return {
            'items': [
              communityPostJson(
                id: 'd1',
                status: 'SCHEDULED',
                scheduledAt: '2027-01-01T02:00:00',
                bodyText: 'আসছে পোস্ট',
              ),
              communityPostJson(
                id: 'd2',
                status: 'SCHEDULED',
                scheduledAt: '2027-01-02T06:30:00',
                bodyText: 'গবাদি পশুর টিকা',
              ),
            ],
          };
        }
        return {'items': <Object>[]};
      };
    case '15-PostSettings':
      return (method, path, body) => <String, dynamic>{};
    default:
      throw ArgumentError('no handler for $id');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  final cases = <_Case>[
    _Case(
      '01-MainHome',
      (api) => Scaffold(
        body: CommunityMainHome(
          api: api,
          userName: 'রহিম',
          onSearch: () {},
          shortcuts: [
            for (final (label, icon) in const [
              ('জরুরি ডাক্তার', Icons.emergency_outlined),
              ('ফ্রি জোন', Icons.volunteer_activism_outlined),
              ('ডাক্তার', Icons.medical_services_outlined),
              ('হাট', Icons.store_mall_directory_outlined),
              ('দোকান', Icons.storefront_outlined),
            ])
              CommunityShortcut(label: label, icon: icon, onTap: () {}),
          ],
        ),
      ),
    ),
    _Case('01-Home', (api) => CommunityHomeScreen(api: api)),
    _Case('02-Notifications-General', (api) => CommunityNotificationsScreen(api: api)),
    _Case('03-Notifications-Farm', (api) => CommunityNotificationsScreen(api: api), tapText: 'খামার'),
    _Case(
      '04-Course',
      (api) => CommunityCourseScreen(
        api: api,
        courseId: 'c1',
        playbackBuilder: (context, course, lesson) => Container(
          key: const ValueKey('fake-player'),
          height: 180,
          color: const Color(0xFF000000),
        ),
      ),
    ),
    _Case(
      '05-Chat',
      (api) => CommunityChatScreen(
        api: api,
        conversationId: 'c1',
        peerId: 'u2',
        peerName: 'করিম',
      ),
    ),
    _Case('06-Profile', (api) => CommunityProfileScreen(api: api, userId: 'u1')),
    _Case('07-ProfileDetails', (api) => CommunityProfileDetailsScreen(api: api, userId: 'u1')),
    _Case('08-Inbox', (api) => CommunityInboxScreen(api: api)),
    _Case('09-MessagingSettings', (api) => CommunityMessagingSettingsScreen(api: api)),
    _Case('10-Search', (api) => CommunitySearchScreen(api: api), enterText: 'করিম'),
    _Case('12-CreatePost', (api) => CommunityCreatePostScreen(api: api)),
    _Case('13-SchedulePost', (api) => CommunitySchedulePostScreen(api: api)),
    _Case('14-ScheduledPosts', (api) => CommunityScheduledPostsScreen(api: api)),
    _Case(
      '15-PostSettings',
      (api) => CommunityPostSettingsScreen(api: api, postId: 'p1'),
    ),
  ];

  for (final entry in cases) {
    testWidgets('golden ${entry.id}', (tester) async {
      for (final variant in [
        (width: 393.0, scale: 1.0, brightness: Brightness.light, suffix: '393-light'),
        (width: 393.0, scale: 1.0, brightness: Brightness.dark, suffix: '393-dark'),
        (width: 360.0, scale: 1.0, brightness: Brightness.light, suffix: '360-light'),
        (width: 320.0, scale: 1.3, brightness: Brightness.light, suffix: '320-light-bn13'),
      ]) {
        await _paintAndCapture(tester, entry, variant.width, variant.scale, variant.brightness, variant.suffix);
      }
    });
  }
}
