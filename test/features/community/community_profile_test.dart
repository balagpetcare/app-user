import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/profile.dart';
import 'package:pranidoctor_user/features/community/screens/profile_details.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('profile renders header, stats and posts', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => communityProfileJson(
        posts: [communityPostJson(id: 'p1')],
        courses: [communityCourseJson()],
      ),
    );
    await pumpCommunity(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );

    expect(find.text('প্রোফাইল'), findsOneWidget);
    // The name appears in the header and on the post card's author.
    expect(find.text('ডা. রহমান'), findsNWidgets(2));
    expect(find.text('ডাক্তার'), findsWidgets);
    expect(find.text('১'), findsOneWidget); // followers 12 -> ১২ shows bn digits
    expect(find.text('১২'), findsOneWidget);
    expect(find.text('৩'), findsOneWidget);
    expect(find.text('পোস্ট'), findsOneWidget);
    expect(find.text('গরুর খাদ্য নিয়ে আলোচনা'), findsOneWidget);
    expect(find.text('অনুসরণ করুন'), findsOneWidget);
    expect(find.text('বার্তা'), findsOneWidget);
  });

  testWidgets('follow button toggles through the API', (tester) async {
    var following = false;
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (method == 'POST' && path == '/community/profile/u1/follow') {
          following = true;
        }
        if (method == 'DELETE' && path == '/community/profile/u1/follow') {
          following = false;
        }
        return communityProfileJson(isFollowing: following);
      },
    );
    await pumpCommunity(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    expect(find.text('অনুসরণ করুন'), findsOneWidget);

    await tester.tap(find.text('অনুসরণ করুন'));
    await tester.pumpAndSettle();
    expect(find.text('অনুসরণ করছেন'), findsOneWidget);
    expect(calls, contains('POST /community/profile/u1/follow'));

    await tester.tap(find.text('অনুসরণ করছেন'));
    await tester.pumpAndSettle();
    expect(find.text('অনুসরণ করুন'), findsOneWidget);
  });

  testWidgets('message button starts a conversation and opens chat', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/messages/conversations' && method == 'POST') {
          return {'id': 'c1'};
        }
        if (path == '/community/messages/conversations/c1/messages') {
          return <Object>[];
        }
        return communityProfileJson(canMessage: true);
      },
    );
    await pumpCommunity(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    await tester.tap(find.text('বার্তা'));
    await tester.pumpAndSettle();
    expect(find.text('বার্তা লিখুন…'), findsOneWidget);
    expect(find.text('কথোপকথন শুরু করুন'), findsOneWidget);
  });

  testWidgets('doctors who do not accept messages hide the message button', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) =>
          communityProfileJson(canMessage: false, acceptsMessages: false),
    );
    await pumpCommunity(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    expect(find.text('বার্তা'), findsNothing);
    expect(find.text('অনুসরণ করুন'), findsOneWidget);
  });

  testWidgets('details tab opens profile details', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/profile/u1/details') {
          return communityProfileJson(courses: [communityCourseJson()]);
        }
        return communityProfileJson();
      },
    );
    await pumpCommunity(
      tester,
      CommunityProfileScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    await tester.tap(find.text('বিবরণ'));
    await tester.pumpAndSettle();

    expect(find.text('প্রোফাইলের বিস্তারিত'), findsOneWidget);
    expect(find.text('অনুসরণকারী'), findsOneWidget);
    expect(find.text('১২ জন'), findsOneWidget);
    expect(find.text('কোর্সসমূহ'), findsOneWidget);
    expect(find.text('গবাদি পশুর পুষ্টি'), findsOneWidget);
  });

  testWidgets('profile details shows warning when messages are off', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => communityProfileJson(
        canMessage: false,
        acceptsMessages: false,
      ),
    );
    await pumpCommunity(
      tester,
      CommunityProfileDetailsScreen(api: CommunityApi(auth), userId: 'u1'),
    );
    expect(
      find.text('এই ডাক্তার বর্তমানে বার্তা নিচ্ছেন না।'),
      findsOneWidget,
    );
    expect(find.text('বার্তা উপলব্ধ নয়'), findsOneWidget);
  });
}
