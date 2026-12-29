import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/home_feed.dart';
import 'package:pranidoctor_user/features/community/widgets/community_widgets.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home feed renders posts, sections and Bengali content', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) => {
        'items': [
          {'type': 'post', 'post': communityPostJson()},
          {
            'type': 'section',
            'section': {'key': 'courses', 'title': 'কোর্স', 'source': 'পাঠশালা'},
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
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );

    expect(find.text('উঠান'), findsOneWidget);
    expect(find.text('গরুর খাদ্য নিয়ে আলোচনা'), findsOneWidget);
    expect(find.text('ডা. রহমান'), findsOneWidget);
    expect(find.text('কোর্স'), findsOneWidget);
    expect(find.text('হাঁসের ডিম'), findsOneWidget);
    // Bengali digits for counts (৪ লাইক) and the composer hint.
    expect(find.text('৪'), findsOneWidget);
    expect(find.text('কী নিয়ে কথা বলতে চান?'), findsOneWidget);
  });

  testWidgets('home feed shows the empty state when there are no items', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) => {
        'items': <Object>[],
        'nextCursor': '',
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );
    expect(
      find.text('এখনও কোনো পোস্ট নেই। প্রথম পোস্টটি আপনিই লিখুন।'),
      findsOneWidget,
    );
  });

  testWidgets('home feed shows offline error and recovers on retry', (
    tester,
  ) async {
    var failFeed = true;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/status') {
          return <String, dynamic>{'enabled': true};
        }
        if (failFeed) {
          throw const ApiException('No internet connection.');
        }
        return {
          'items': [{'type': 'post', 'post': communityPostJson()}],
          'nextCursor': '',
        };
      },
    );
    // Status is reachable (feature on) but the feed itself is unreachable,
    // so the error view appears instead of a blank screen.
    await pumpCommunity(tester, CommunityHomeScreen(api: CommunityApi(auth)));
    expect(find.textContaining('ইন্টারনেট সংযোগ নেই'), findsOneWidget);

    // Flip to online and press retry.
    failFeed = false;
    await tester.tap(find.text('আবার চেষ্টা করুন'));
    await tester.pumpAndSettle();
    expect(find.text('গরুর খাদ্য নিয়ে আলোচনা'), findsOneWidget);
  });

  testWidgets('tapping like optimistically updates count and calls the API', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: withStatus((method, path, body) {
        if (method == 'POST' && path == '/community/posts/p1/reactions') {
          return {};
        }
        return {
          'items': [{'type': 'post', 'post': communityPostJson(likeCount: 4)}],
          'nextCursor': '',
        };
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );
    expect(find.text('৪'), findsOneWidget);

    await tester.tap(find.byIcon(CommunityIcons.thumbsUp));
    await tester.pumpAndSettle();
    expect(find.text('৫'), findsOneWidget);
    expect(calls, contains('POST /community/posts/p1/reactions'));
  });

  testWidgets('composer box opens the create post screen', (tester) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) => {
        'items': <Object>[],
        'nextCursor': '',
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('কী নিয়ে কথা বলতে চান?'));
    await tester.pumpAndSettle();
    expect(find.text('পোস্ট তৈরি করুন'), findsOneWidget);
  });

  testWidgets('search and notification actions open their screens', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) => {
        'items': <Object>[],
        'nextCursor': '',
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );

    await tester.tap(find.byTooltip('খুঁজুন'));
    await tester.pumpAndSettle();
    expect(find.text('অনুসন্ধান শুরু করুন'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('নোটিফিকেশন'));
    await tester.pumpAndSettle();
    expect(find.text('নোটিফিকেশন'), findsOneWidget);
  });
}
