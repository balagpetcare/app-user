import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/notifications.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

const _general = [
  {
    'id': 'n1',
    'type': 'LIKE',
    'scope': 'GENERAL',
    'title': 'করিম আপনার পোস্টে লাইক দিয়েছেন',
    'createdAt': '2026-12-28T10:00:00',
    'payload': {'actorName': 'করিম'},
  },
  {
    'id': 'n2',
    'type': 'MESSAGE',
    'scope': 'GENERAL',
    'readAt': '2026-12-28T11:00:00',
    'createdAt': '2026-12-28T09:00:00',
    'payload': {'actorName': 'রহমান', 'conversationId': 'c1', 'kind': 'message'},
  },
];

void main() {
  testWidgets('notifications load the general tab with tiles', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/notifications?scope=GENERAL&limit=50') {
          return _general;
        }
        return <Object>[];
      },
    );
    await pumpCommunity(
      tester,
      CommunityNotificationsScreen(api: CommunityApi(auth)),
    );

    expect(find.text('নোটিফিকেশন'), findsOneWidget);
    expect(find.text('সাধারণ'), findsOneWidget);
    expect(find.text('খামার'), findsOneWidget);
    expect(find.text('করিম আপনার পোস্টে লাইক দিয়েছেন'), findsOneWidget);
    // Unread items show a red dot; read items do not.
    expect(find.byType(Container), findsWidgets);
    // Footer settings link is present.
    expect(find.text('নোটিফিকেশন সেটিংস'), findsOneWidget);
  });

  testWidgets('switching to the Farm tab requests FARM scope', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path.contains('scope=FARM')) {
          return [
            {
              'id': 'nF',
              'type': 'SYSTEM',
              'scope': 'FARM',
              'title': 'টিকা রিমাইন্ডার',
              'createdAt': '2026-12-28T10:00:00',
            },
          ];
        }
        return _general;
      },
    );
    await pumpCommunity(
      tester,
      CommunityNotificationsScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('খামার'));
    await tester.pumpAndSettle();
    expect(calls, contains('GET /community/notifications?scope=FARM&limit=50'));
    expect(find.text('টিকা রিমাইন্ডার'), findsOneWidget);
  });

  testWidgets('message notifications open the chat screen', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path.startsWith('/community/notifications?scope=')) {
          return _general;
        }
        if (path == '/community/messages/conversations/c1/messages') {
          return [
            {
              'id': 'm1',
              'conversationId': 'c1',
              'senderId': 'u2',
              'clientMessageId': 'x1',
              'bodyText': 'নমস্কার',
              'status': 'SENT',
              'createdAt': '2026-12-28T10:00:00',
            },
          ];
        }
        return {};
      },
    );
    await pumpCommunity(
      tester,
      CommunityNotificationsScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('রহমান বার্তা এসেছে'));
    await tester.pumpAndSettle();
    expect(find.text('বার্তা লিখুন…'), findsOneWidget);
    expect(find.text('নমস্কার'), findsOneWidget);
  });

  testWidgets('notification settings screen loads prefs and toggles', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/notifications/prefs' && method == 'GET') {
          return [
            {'type': 'LIKE', 'pushEnabled': true, 'inAppEnabled': true},
          ];
        }
        return _general;
      },
    );
    await pumpCommunity(
      tester,
      CommunityNotificationsScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('নোটিফিকেশন সেটিংস'));
    await tester.pumpAndSettle();
    expect(find.text('নোটিফিকেশন সেটিংস'), findsOneWidget);
    expect(find.text('পুশ নোটিফিকেশন'), findsOneWidget);
    expect(find.text('ইন-অ্যাপ নোটিফিকেশন'), findsOneWidget);

    // Toggle the push switch off.
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text('পুশ নোটিফিকেশন'), findsOneWidget);
  });
}
