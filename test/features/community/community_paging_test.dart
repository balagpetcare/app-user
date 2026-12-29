import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/models/community_models.dart';
import 'package:pranidoctor_user/features/community/screens/home_feed.dart';
import 'package:pranidoctor_user/features/community/screens/notifications.dart';
import 'package:pranidoctor_user/features/community/screens/profile.dart';
import 'package:pranidoctor_user/features/community/widgets/community_widgets.dart';
import 'package:pranidoctor_user/main.dart';

import 'community_test_fixtures.dart';

Future<void> _pump(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: PraniDoctorUserApp.themeFor(Brightness.light),
      home: home,
    ),
  );
  await tester.pumpAndSettle(const Duration(milliseconds: 50));
}

/// These cover mistakes the server's real answers brought to light.
void main() {
  testWidgets('home keeps the second page after it is loaded', (tester) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) {
        final second = path.contains('cursor=c2');
        return {
          'items': [
            for (var i = 0; i < 6; i++)
              {
                'type': 'post',
                'post': communityPostJson(
                  id: second ? 'b$i' : 'a$i',
                  bodyText: second ? 'দ্বিতীয় পাতা $i' : 'প্রথম পাতা $i',
                ),
              },
          ],
          'nextCursor': second ? null : 'c2',
        };
      }),
    );
    await _pump(tester, CommunityHomeScreen(api: CommunityApi(auth)));
    await tester.scrollUntilVisible(
      find.text('দ্বিতীয় পাতা 5'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('দ্বিতীয় পাতা 5'), findsOneWidget);
  });

  testWidgets('profile adds the next page of posts', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => {
        ...communityProfileJson(
          posts: [
            path.contains('cursor=')
                ? communityPostJson(id: 'p2', bodyText: 'পুরনো পোস্ট')
                : communityPostJson(id: 'p1', bodyText: 'নতুন পোস্ট'),
          ],
        ),
        'nextCursor': path.contains('cursor=') ? null : 'c2',
      },
    );
    await _pump(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    await tester.scrollUntilVisible(
      find.text('আরও পোস্ট'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('আরও পোস্ট'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('পুরনো পোস্ট', skipOffstage: false), findsOneWidget);
    expect(find.text('আরও পোস্ট', skipOffstage: false), findsNothing);
  });

  testWidgets('a POST_LIKE notification opens the post', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path.startsWith('/community/notifications?')) {
          return [
            {
              'id': 'n1',
              'type': 'POST_LIKE',
              'scope': 'GENERAL',
              'title': 'করিম লাইক দিয়েছেন',
              'payload': {'postId': 'p1', 'actorName': 'করিম'},
              'createdAt': '2026-12-28T10:00:00',
            },
          ];
        }
        if (path == '/community/posts/p1') return communityPostJson();
        if (path == '/community/posts/p1/comments') return <Object>[];
        return <String, dynamic>{};
      },
    );
    await _pump(tester, CommunityNotificationsScreen(api: CommunityApi(auth)));
    await tester.tap(find.text('করিম লাইক দিয়েছেন'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('গরুর খাদ্য নিয়ে আলোচনা'), findsOneWidget);
  });

  testWidgets('a home card hides server keys and keeps its title', (
    tester,
  ) async {
    CommunityCard? opened;
    final section = CommunitySection.fromJson(const {
      'key': 'categories',
      'title': 'পণ্যের ক্যাটাগরি',
      'source': 'SHOP_CATEGORIES',
      'items': [
        {
          'id': 'feed',
          'title': 'পশুখাদ্য',
          'badge': 'drawing-feed',
          'target': {'type': 'SHOP_CATEGORY', 'id': 'feed'},
        },
      ],
    });
    await _pump(
      tester,
      Scaffold(
        body: CommunitySectionCard(
          section: section,
          onCard: (card) => opened = card,
        ),
      ),
    );
    expect(find.text('SHOP_CATEGORIES'), findsNothing);
    expect(find.text('drawing-feed'), findsNothing);
    await tester.tap(find.text('পশুখাদ্য'));
    expect(opened?.title, 'পশুখাদ্য');
  });

  test('a course in a list keeps its lesson count', () {
    final course = CommunityCourse.fromJson(const {'id': 'c1', 'lessonCount': 7});
    expect(course.lessonCount, 7);
  });
}
