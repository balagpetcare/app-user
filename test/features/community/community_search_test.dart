import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/search.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search starts with the idle hint', (tester) async {
    final auth = communityAuthApi(handler: (_, _, _) => {});
    await pumpCommunity(tester, CommunitySearchScreen(api: CommunityApi(auth)));
    expect(find.text('অনুসন্ধান শুরু করুন'), findsOneWidget);
    expect(find.text('ডাক্তার, কোর্স, পোস্ট খুঁজুন…'), findsOneWidget);
  });

  testWidgets('submitting a query shows profiles, courses and posts', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => {
        'profiles': [
          {'userId': 'u9', 'name': 'ডা. করিম', 'role': 'DOCTOR'},
        ],
        'posts': [communityPostJson(id: 'p9', authorName: 'করিম')],
        'courses': [communityCourseJson(id: 'c9', title: 'পোলট্রি পালন')],
      },
    );
    await pumpCommunity(tester, CommunitySearchScreen(api: CommunityApi(auth)));

    await tester.enterText(find.byType(TextField), 'করিম');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('প্রোফাইল'), findsOneWidget);
    expect(find.text('ডা. করিম'), findsWidgets);
    expect(find.text('কোর্স'), findsOneWidget);
    expect(find.text('পোলট্রি পালন'), findsOneWidget);
    expect(find.text('পোস্ট'), findsOneWidget);
    expect(find.text('করিম'), findsWidgets);
  });

  testWidgets('search shows empty results message', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) => {
        'profiles': <Object>[],
        'posts': <Object>[],
        'courses': <Object>[],
      },
    );
    await pumpCommunity(tester, CommunitySearchScreen(api: CommunityApi(auth)));
    await tester.enterText(find.byType(TextField), 'কিছু');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('কোনো ফল পাওয়া যায়নি'), findsOneWidget);
  });

  testWidgets('tapping a profile result opens the profile screen', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/profile/u9') {
          return communityProfileJson(userId: 'u9', name: 'ডা. করিম');
        }
        if (path == '/community/search?q=%E0%A6%95%E0%A6%B0%E0%A6%BF%E0%A6%AE') {
          return {
            'profiles': [
              {'userId': 'u9', 'name': 'ডা. করিম', 'role': 'DOCTOR'},
            ],
            'posts': <Object>[],
            'courses': <Object>[],
          };
        }
        return {};
      },
    );
    await pumpCommunity(tester, CommunitySearchScreen(api: CommunityApi(auth)));
    await tester.enterText(find.byType(TextField), 'করিম');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.tap(find.text('ডা. করিম').first);
    await tester.pumpAndSettle();
    expect(find.text('প্রোফাইল'), findsOneWidget);
  });
}
