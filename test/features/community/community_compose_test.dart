import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/create_post.dart';
import 'package:pranidoctor_user/features/community/screens/post_settings.dart';
import 'package:pranidoctor_user/features/community/screens/schedule_post.dart';
import 'package:pranidoctor_user/features/community/screens/scheduled_posts.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

/// The compose screen's ListView builds lazily; the action buttons sit below
/// the fold on the default 800×600 test surface. Scroll to them first.
/// (The TextField also contains a Scrollable, so target the ListView's.)
Future<void> scrollToActions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('প্রকাশ করুন'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  testWidgets('create post screen offers text, tags and actions', (
    tester,
  ) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(
      tester,
      CommunityCreatePostScreen(api: CommunityApi(auth)),
    );
    await scrollToActions(tester);

    expect(find.text('পোস্ট তৈরি করুন'), findsOneWidget);
    expect(find.text('কী নিয়ে কথা বলতে চান?'), findsOneWidget);
    expect(find.text('ট্যাগ'), findsOneWidget);
    expect(find.text('গরু'), findsOneWidget);
    expect(find.text('ছাগল'), findsOneWidget);
    expect(find.text('খসড়া সংরক্ষণ'), findsOneWidget);
    expect(find.text('প্রকাশ করুন'), findsOneWidget);
  });

  testWidgets('publishing posts the text and pops', (tester) async {
    Map<String, dynamic>? sent;
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/posts') {
          sent = body;
          return communityPostJson();
        }
        return {};
      },
    );
    await pumpCommunity(
      tester,
      CommunityCreatePostScreen(api: CommunityApi(auth)),
    );
    await scrollToActions(tester);
    await tester.enterText(find.byType(TextField), 'নতুন পোস্ট');
    await tester.tap(find.text('প্রকাশ করুন'));
    await tester.pumpAndSettle();

    expect(sent!['bodyText'], 'নতুন পোস্ট');
    expect(sent!['draft'], isFalse);
    expect(calls, contains('POST /community/posts'));
    // Screen popped after success.
    expect(find.text('পোস্ট তৈরি করুন'), findsNothing);
  });

  testWidgets('saving a draft sends draft: true', (tester) async {
    Map<String, dynamic>? sent;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/posts') {
          sent = body;
          return communityPostJson(status: 'DRAFT');
        }
        return {};
      },
    );
    await pumpCommunity(
      tester,
      CommunityCreatePostScreen(api: CommunityApi(auth)),
    );
    await scrollToActions(tester);
    await tester.enterText(find.byType(TextField), 'খসড়া টেক্সট');
    await tester.tap(find.text('খসড়া সংরক্ষণ'));
    await tester.pumpAndSettle();
    expect(sent!['draft'], isTrue);
    expect(sent!['bodyText'], 'খসড়া টেক্সট');
  });

  testWidgets('empty create post shows a friendly error', (tester) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(
      tester,
      CommunityCreatePostScreen(api: CommunityApi(auth)),
    );
    await scrollToActions(tester);
    await tester.tap(find.text('প্রকাশ করুন'));
    await tester.pumpAndSettle();
    expect(find.text('কিছু লিখুন।'), findsOneWidget);
  });

  testWidgets('schedule screen picks a time and confirms with Bengali text', (
    tester,
  ) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(
      tester,
      CommunitySchedulePostScreen(api: CommunityApi(auth)),
    );

    expect(find.text('পোস্টের সময় ঠিক করুন'), findsOneWidget);
    expect(find.text('এখনই'), findsOneWidget);
    expect(find.text('আজ সন্ধ্যা ৬:০০'), findsOneWidget);
    expect(find.text('নিজে ঠিক করুন'), findsOneWidget);
    expect(find.text('আজ'), findsOneWidget);
    expect(find.text('আগামীকাল'), findsOneWidget);
    expect(find.textContaining('পোস্ট হবে:'), findsOneWidget);
    expect(find.text('বাতিল'), findsOneWidget);
    expect(find.text('সময় নির্ধারণ করুন'), findsOneWidget);

    await tester.tap(find.text('সময় নির্ধারণ করুন'));
    await tester.pumpAndSettle();
    // Screen returns a future DateTime; the page is popped.
    expect(find.text('পোস্টের সময় ঠিক করুন'), findsNothing);
  });

  testWidgets('scheduled posts screen shows tabs and scheduled cards', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/posts/mine?status=SCHEDULED') {
          return {
            'items': [
              communityPostJson(
                id: 'd1',
                status: 'SCHEDULED',
                scheduledAt: '2027-01-01T02:00:00',
                bodyText: 'আসছে পোস্ট',
              ),
            ],
          };
        }
        return {'items': <Object>[]};
      },
    );
    await pumpCommunity(
      tester,
      CommunityScheduledPostsScreen(api: CommunityApi(auth)),
    );

    expect(find.text('আমার পোস্ট'), findsOneWidget);
    expect(find.text('খসড়া'), findsOneWidget);
    expect(find.text('নির্ধারিত'), findsOneWidget);
    expect(find.text('প্রকাশিত'), findsOneWidget);
    expect(find.text('আসছে পোস্ট'), findsOneWidget);
    expect(find.text('এখনই প্রকাশ করুন'), findsOneWidget);
    expect(find.text('বাতিল করুন'), findsOneWidget);
  });

  testWidgets('publish now calls the endpoint', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/posts/mine?status=SCHEDULED') {
          return {
            'items': [
              communityPostJson(
                id: 'd1',
                status: 'SCHEDULED',
                scheduledAt: '2027-01-01T02:00:00',
                bodyText: 'আসছে পোস্ট',
              ),
            ],
          };
        }
        return {'items': <Object>[]};
      },
    );
    await pumpCommunity(
      tester,
      CommunityScheduledPostsScreen(api: CommunityApi(auth)),
    );
    await tester.tap(find.text('এখনই প্রকাশ করুন'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /community/posts/d1/publish'));
  });

  testWidgets('post settings screen toggles audience and switches', (
    tester,
  ) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(
      tester,
      CommunityPostSettingsScreen(api: CommunityApi(auth), postId: 'p1'),
    );

    expect(find.text('পোস্ট সেটিংস'), findsOneWidget);
    expect(find.text('সবার জন্য'), findsOneWidget);
    expect(find.text('শুধু অনুসরণকারীরা'), findsOneWidget);
    expect(find.text('মন্তব্য চালু'), findsOneWidget);
    expect(find.text('শেয়ার চালু'), findsOneWidget);
    expect(find.text('সংরক্ষণ করুন'), findsOneWidget);

    await tester.tap(find.text('শুধু অনুসরণকারীরা'));
    await tester.pump();
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    await tester.tap(find.text('সংরক্ষণ করুন'));
    await tester.pumpAndSettle();
    expect(find.text('পোস্ট সেটিংস'), findsNothing); // popped after save
  });

  testWidgets('post settings with empty postId acts as composer preview', (
    tester,
  ) async {
    String? lastAudience;
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(
      tester,
      CommunityPostSettingsScreen(
        api: CommunityApi(auth),
        postId: '',
        onChanged: (audience, comments, sharing) {
          lastAudience = audience;
        },
      ),
    );
    expect(find.text('সংরক্ষণ করুন'), findsNothing);
    await tester.tap(find.text('শুধু অনুসরণকারীরা'));
    await tester.pump();
    expect(lastAudience, 'FOLLOWERS');
  });
}
