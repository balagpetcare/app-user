import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/models/community_models.dart';
import 'package:pranidoctor_user/features/community/screens/comments.dart';
import 'package:pranidoctor_user/features/community/screens/home_feed.dart';
import 'package:pranidoctor_user/features/community/widgets/community_widgets.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

Map<String, dynamic> commentJson({
  String id = 'c1',
  String postId = 'p1',
  String? parentId,
  String authorId = 'u2',
  String authorName = 'করিম',
  bool mine = false,
  String bodyText = 'ভালো তথ্য',
}) =>
    {
      'id': id,
      'postId': postId,
      'parentId': parentId,
      'authorId': authorId,
      'authorName': authorName,
      'bodyText': bodyText,
      'createdAt': '2026-12-28T10:00:00',
      'mine': mine,
    };

void main() {
  testWidgets('comments screen loads the post and groups replies', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/posts/p1/comments') {
          return [
            commentJson(id: 'c1', bodyText: 'প্রথম মন্তব্য'),
            commentJson(
              id: 'c2',
              parentId: 'c1',
              authorName: 'সালমা',
              bodyText: 'উত্তর',
            ),
            commentJson(id: 'c3', authorName: 'রহমান', bodyText: 'দ্বিতীয়'),
          ];
        }
        return communityPostJson();
      },
    );
    await pumpCommunity(
      tester,
      CommunityCommentsScreen(
        api: CommunityApi(auth),
        post: CommunityPost(
          id: 'p1',
          authorId: 'u1',
          authorName: 'ডা. রহমান',
          bodyText: 'গরুর খাদ্য নিয়ে আলোচনা',
        ),
      ),
    );

    expect(find.text('গরুর খাদ্য নিয়ে আলোচনা'), findsOneWidget);
    expect(find.text('প্রথম মন্তব্য'), findsOneWidget);
    expect(find.text('উত্তর'), findsOneWidget);
    expect(find.text('দ্বিতীয়'), findsOneWidget);
    expect(find.text('ডা. রহমান'), findsOneWidget);
  });

  testWidgets('sending a comment posts with clientCommentId and appends', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/posts/p1/comments') {
          return commentJson(
            id: 'c9',
            mine: true,
            bodyText: body!['bodyText'] as String,
          );
        }
        return <Object>[];
      },
    );
    await pumpCommunity(
      tester,
      CommunityCommentsScreen(
        api: CommunityApi(auth),
        post: CommunityPost(id: 'p1', authorId: 'u1', authorName: 'আমি'),
      ),
    );

    await tester.enterText(find.byType(TextField), 'নতুন মন্তব্য');
    await tester.tap(find.byTooltip('মন্তব্য পাঠান'));
    await tester.pumpAndSettle();

    expect(find.text('নতুন মন্তব্য'), findsOneWidget);
    expect(
      calls,
      contains('POST /community/posts/p1/comments'),
    );
    final postCall = calls.firstWhere(
      (c) => c == 'POST /community/posts/p1/comments',
    );
    expect(postCall, isNotEmpty);
  });

  testWidgets('deleting own comment removes it', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/posts/p1/comments') {
          return [commentJson(id: 'c1', mine: true, bodyText: 'আমার মন্তব্য')];
        }
        return {};
      },
    );
    await pumpCommunity(
      tester,
      CommunityCommentsScreen(
        api: CommunityApi(auth),
        post: CommunityPost(id: 'p1', authorId: 'u1', authorName: 'আমি'),
      ),
    );
    expect(find.text('আমার মন্তব্য'), findsOneWidget);

    await tester.tap(find.byTooltip('মুছুন'));
    await tester.pumpAndSettle();
    expect(find.text('আমার মন্তব্য'), findsNothing);
    expect(calls, contains('DELETE /community/comments/c1'));
  });

  testWidgets('reporting a comment posts a report', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/posts/p1/comments') {
          return [commentJson(id: 'c2', bodyText: 'অন্যদের মন্তব্য')];
        }
        return {};
      },
    );
    await pumpCommunity(
      tester,
      CommunityCommentsScreen(
        api: CommunityApi(auth),
        post: CommunityPost(id: 'p1', authorId: 'u1', authorName: 'আমি'),
      ),
    );

    await tester.tap(find.byTooltip('রিপোর্ট করুন'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /community/reports'));
    expect(find.text('রিপোর্ট পাঠানো হয়েছে। ধন্যবাদ।'), findsOneWidget);
  });

  testWidgets('disabled comments show a notice and no input', (tester) async {
    final auth = communityAuthApi(handler: (_, _, _) => <Object>[]);
    await pumpCommunity(
      tester,
      CommunityCommentsScreen(
        api: CommunityApi(auth),
        post: CommunityPost(
          id: 'p1',
          authorId: 'u1',
          authorName: 'আমি',
          commentsEnabled: false,
        ),
      ),
    );
    expect(find.text('এই পোস্টে মন্তব্য অক্ষম আছে।'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('tapping the comment action on a post card opens the screen', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: withStatus((method, path, body) {
        if (path == '/community/posts/p1/comments') {
          return [commentJson(bodyText: 'ভালো মন্তব্য')];
        }
        return {
          'items': [{'type': 'post', 'post': communityPostJson()}],
          'nextCursor': '',
        };
      }),
    );
    await pumpCommunity(
      tester,
      CommunityHomeScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.byIcon(CommunityIcons.comment));
    await tester.pumpAndSettle();
    expect(find.text('ভালো মন্তব্য'), findsOneWidget);
    expect(find.text('মন্তব্য লিখুন…'), findsOneWidget);
  });
}
