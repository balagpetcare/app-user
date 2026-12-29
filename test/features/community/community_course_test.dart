import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/course.dart';

import 'community_test_fixtures.dart';

Future<void> pumpCommunity(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

/// The course screen's ListView builds lazily, so the purchase bar may sit
/// below the fold on the default 800×600 test surface. Scroll until it is
/// actually laid out before asserting/tapping it.
Future<void> scrollToPurchaseBar(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('কোর্স কিনুন'), 200);
}

void main() {
  testWidgets('course page shows hero, lessons and purchase bar', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/courses/c1') {
          return communityCourseJson();
        }
        return <Object>[];
      },
    );
    await pumpCommunity(
      tester,
      CommunityCourseScreen(api: CommunityApi(auth), courseId: 'c1'),
    );

    expect(find.text('পাঠশালা'), findsOneWidget);
    expect(find.text('গবাদি পশুর পুষ্টি'), findsOneWidget);
    expect(find.text('৳২৯৯'), findsOneWidget);
    expect(find.text('১টি পাঠ ফ্রি, বাকি ১টি কিনে দেখুন'), findsOneWidget);
    expect(find.text('পাঠসমূহ · ২টি'), findsOneWidget);
    expect(find.text('ভূমিকা'), findsOneWidget);
    expect(find.text('ফ্রি'), findsOneWidget);
    expect(find.text('খাদ্য তালিকা'), findsOneWidget);
    await scrollToPurchaseBar(tester);
    expect(find.text('কোর্স কিনুন'), findsOneWidget);
  });

  testWidgets('free course shows the free label and no price', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) =>
          communityCourseJson(priceBdt: 0, status: 'PUBLISHED'),
    );
    await pumpCommunity(
      tester,
      CommunityCourseScreen(api: CommunityApi(auth), courseId: 'c1'),
    );
    expect(find.text('ফ্রি কোর্স'), findsWidgets);
  });

  testWidgets('purchase calls the endpoint and shows confirmation', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) {
        if (path == '/community/courses/c1/purchase') {
          return {'id': 'o1', 'status': 'OWNED'};
        }
        return communityCourseJson();
      },
    );
    await pumpCommunity(
      tester,
      CommunityCourseScreen(api: CommunityApi(auth), courseId: 'c1'),
    );
    await scrollToPurchaseBar(tester);
    await tester.tap(find.text('কোর্স কিনুন'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /community/courses/c1/purchase'));
    expect(find.text('কোর্সটি কেনা হয়েছে। ধন্যবাদ!'), findsOneWidget);
  });
  testWidgets('playing a free lesson renders the player and prompts on locked', (
    tester,
  ) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/courses/c1') {
          return communityCourseJson(lessons: [
            {
              'id': 'l1',
              'courseId': 'c1',
              'title': 'ভূমিকা',
              'sortOrder': 1,
              'isFree': true,
            },
            {
              'id': 'l2',
              'courseId': 'c1',
              'title': 'খাদ্য তালিকা',
              'sortOrder': 2,
              'isFree': false,
              'locked': true,
            },
          ]);
        }
        return <Object>[];
      },
    );
    // The player area renders through the deterministic override; the free
    // lesson (`l1`) is selected by default so the override is always built.
    var built = false;
    await pumpCommunity(
      tester,
      CommunityCourseScreen(
        api: CommunityApi(auth),
        courseId: 'c1',
        playbackBuilder: (context, course, lesson) {
          built = true;
          return Container(
            key: const ValueKey('fake-player'),
            height: 180,
            color: const Color(0xFF000000),
          );
        },
      ),
    );
    expect(built, isTrue);

    // Switching to the locked lesson shows the "buy to watch" message.
    await tester.ensureVisible(find.text('খাদ্য তালিকা'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('খাদ্য তালিকা'));
    await tester.pumpAndSettle();
    expect(find.text('পাঠটি কিনলে দেখতে পারবেন।'), findsOneWidget);
  });
}
