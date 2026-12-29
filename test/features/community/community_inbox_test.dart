import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/chat.dart';
import 'package:pranidoctor_user/features/community/screens/inbox.dart';
import 'package:pranidoctor_user/features/community/screens/messaging_settings.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

const _conversations = [
  {
    'id': 'c1',
    'userAId': 'u1',
    'userBId': 'u2',
    'peerName': 'করিম',
    'unread': true,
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
  {
    'id': 'c2',
    'userAId': 'u1',
    'userBId': 'u3',
    'peerName': 'সালমা',
    'unread': false,
    'messages': <Object>[],
  },
];

void main() {
  testWidgets('inbox lists conversations with retention banner and new badge', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => _conversations,
    );
    await pumpCommunity(
      tester,
      CommunityInboxScreen(api: CommunityApi(auth)),
    );

    expect(find.text('বার্তা'), findsOneWidget);
    expect(find.textContaining('২ বছর সংরক্ষিত'), findsOneWidget);
    expect(find.text('করিম'), findsOneWidget);
    expect(find.text('সালমা'), findsOneWidget);
    expect(find.text('নতুন'), findsOneWidget); // unread badge
    expect(find.text('নমস্কার'), findsOneWidget); // last message preview
  });

  testWidgets('tapping a conversation opens chat for the right peer', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/messages/conversations/c1/messages') {
          return _conversations.first['messages'];
        }
        return _conversations;
      },
    );
    await pumpCommunity(
      tester,
      CommunityInboxScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('করিম'));
    await tester.pumpAndSettle();

    expect(find.text('বার্তা লিখুন…'), findsOneWidget);
    expect(find.text('নমস্কার'), findsOneWidget);
    expect(find.textContaining('বার্তাটি আটকে যাবে'), findsOneWidget);
  });

  testWidgets('inbox settings icon opens messaging settings', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/doctor/messaging' && method == 'GET') {
          return {'isDoctor': true, 'acceptsMessages': true};
        }
        return _conversations;
      },
    );
    await pumpCommunity(
      tester,
      CommunityInboxScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.byTooltip('বার্তা সেটিংস'));
    await tester.pumpAndSettle();
    expect(find.text('বার্তা সেটিংস'), findsOneWidget);
    expect(find.text('বার্তা গ্রহণ করুন'), findsOneWidget);
  });

  testWidgets('messaging settings toggle persists to the backend', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/doctor/messaging' && method == 'GET') {
          return {'isDoctor': true, 'acceptsMessages': true};
        }
        return {'acceptsMessages': true};
      },
    );
    await pumpCommunity(
      tester,
      CommunityMessagingSettingsScreen(api: CommunityApi(auth)),
    );
    expect(find.text('বার্তা গ্রহণ করুন'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH /community/doctor/messaging'));
    expect(
      find.text('আপনি বর্তমানে নতুন বার্তা পাচ্ছেন না।'),
      findsOneWidget,
    );
  });

  testWidgets('chat renders incoming and outgoing bubbles', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => [
        {
          'id': 'm1',
          'conversationId': 'c1',
          'senderId': 'u2',
          'clientMessageId': 'x1',
          'bodyText': 'আপনি কেমন আছেন?',
          'status': 'READ',
          'createdAt': '2026-12-28T10:00:00',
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
    expect(find.text('করিম'), findsOneWidget);
    expect(find.text('আপনি কেমন আছেন?'), findsOneWidget);
    expect(find.text('দেখা হয়েছে'), findsOneWidget);
  });

  testWidgets('sending a message posts with clientMessageId and appends it', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (method == 'POST' &&
            path == '/community/messages/conversations/c1/messages') {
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
        return <Object>[];
      },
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

    await tester.enterText(find.byType(TextField), 'আমি ভালো আছি');
    await tester.tap(find.byTooltip('বার্তা পাঠান'));
    await tester.pumpAndSettle();

    expect(find.text('আমি ভালো আছি'), findsOneWidget);
    // Chat loads the thread first (GET), then the send goes through as the
    // final call — assert it is the last one rather than the only one.
    expect(calls.last, startsWith('POST /community/messages/conversations/c1/messages'));
  });
}
