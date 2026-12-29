import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/models/community_models.dart';
import 'package:pranidoctor_user/features/community/screens/chat.dart';
import 'package:pranidoctor_user/features/community/screens/home_feed.dart';
import 'package:pranidoctor_user/features/community/widgets/community_widgets.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home topic chips switch the feed by tag', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: withStatus((method, path, body) {
        if (path.startsWith('/community/feed')) {
          return {'items': <Object>[], 'nextCursor': ''};
        }
        return {'items': <Object>[], 'nextCursor': ''};
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );

    // All six design-01 topic chips are present.
    for (final label in ['সব', 'গরু', 'ছাগল', 'মুরগি', 'হাঁস', 'খাবার']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('গরু'));
    await tester.pumpAndSettle();
    expect(calls, contains('GET /community/feed?limit=20&tag=CATTLE'));
  });

  testWidgets('share button is hidden when sharing is disabled', (tester) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    final post = CommunityPost(
      id: 'p1',
      authorId: 'u1',
      authorName: 'আমি',
      sharingEnabled: false,
      commentCount: 2,
    );
    await pumpCommunity(
      tester,
      Scaffold(body: CommunityPostCard(post: post, api: CommunityApi(auth))),
    );
    expect(find.byIcon(CommunityIcons.share), findsNothing);
    expect(find.text('২'), findsOneWidget); // comment count still shown
  });

  testWidgets('share button is hidden for followers-only posts', (tester) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    final post = CommunityPost(
      id: 'p1',
      authorId: 'u1',
      authorName: 'আমি',
      audience: 'FOLLOWERS',
      sharingEnabled: true,
    );
    await pumpCommunity(
      tester,
      Scaffold(body: CommunityPostCard(post: post, api: CommunityApi(auth))),
    );
    expect(find.byIcon(CommunityIcons.share), findsNothing);
  });

  testWidgets('share button shows for shareable posts and records system share', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/posts/p1/shares') {
          return {'shareCount': 1};
        }
        return {};
      },
    );
    final post = CommunityPost(
      id: 'p1',
      authorId: 'u1',
      authorName: 'আমি',
      sharingEnabled: true,
      audience: 'EVERYONE',
    );
    await pumpCommunity(
      tester,
      Scaffold(body: CommunityPostCard(post: post, api: CommunityApi(auth))),
    );
    expect(find.byIcon(CommunityIcons.share), findsOneWidget);
    await tester.tap(find.byIcon(CommunityIcons.share));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /community/posts/p1/shares'));
  });

  testWidgets('chat bubbles show delivery labels', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => [
        {
          'id': 'm1',
          'conversationId': 'c1',
          'senderId': 'u2',
          'clientMessageId': 'x1',
          'bodyText': 'বিদায়',
          'status': 'DELIVERED',
          'createdAt': '2026-12-28T10:00:00',
        },
        {
          'id': 'm2',
          'conversationId': 'c1',
          'senderId': 'u1',
          'clientMessageId': 'x2',
          'bodyText': 'আবার দেখা হবে',
          'status': 'SENT',
          'createdAt': '2026-12-28T10:01:00',
          'mine': true,
        },
      ],
    );
    await pumpCommunity(
      tester,
      CommunityChatScreen(
        api: CommunityApi(auth),
        conversationId: 'c1',
        peerId: 'u2',
        peerName: 'করিম',
      ),
    );
    expect(find.text('পৌঁছেছে'), findsOneWidget);
    expect(find.text('পাঠানো হয়েছে'), findsOneWidget);
    expect(find.textContaining('বার্তাটি আটকে যাবে'), findsOneWidget);
  });
}
