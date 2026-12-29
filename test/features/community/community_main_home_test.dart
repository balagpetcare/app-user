import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';
import 'package:pranidoctor_user/features/community/screens/main_home.dart';
import 'package:pranidoctor_user/main.dart';

import 'community_test_fixtures.dart';

Widget _home(
  CommunityApi api, {
  List<CommunityShortcut> shortcuts = const [],
}) => MaterialApp(
  theme: PraniDoctorUserApp.themeFor(Brightness.light),
  home: Scaffold(
    body: CommunityMainHome(
      api: api,
      userName: 'রহিম',
      onSearch: () {},
      shortcuts: shortcuts,
      onSeeAll: (source) => source == 'DOCTORS' ? () {} : null,
    ),
  ),
);

Future<void> _pump(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pumpAndSettle(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('composer, shortcuts, topics and mixed feed, page after page', (
    tester,
  ) async {
    var haat = 0;
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (!path.startsWith('/community/home')) return <String, dynamic>{};
        final second = path.contains('cursor=c2');
        return {
          'items': [
            if (!second)
              {
                'type': 'section',
                'section': {
                  'key': 'doctors',
                  'title': 'আমাদের ডাক্তার',
                  'source': 'DOCTORS',
                  'items': [
                    {
                      'id': 'd1',
                      'title': 'ডা. সালমা',
                      'target': {'type': 'PROFILE', 'id': 'd1'},
                    },
                  ],
                },
              },
            for (var i = 0; i < 8; i++)
              {
                'type': 'post',
                'post': communityPostJson(
                  id: '${second ? 'b' : 'a'}$i',
                  bodyText: '${second ? 'পরের' : 'প্রথম'} পাতা $i',
                ),
              },
          ],
          'nextCursor': second ? null : 'c2',
        };
      },
    );
    await _pump(
      tester,
      _home(
        CommunityApi(auth),
        shortcuts: [
          CommunityShortcut(
            label: 'হাট',
            icon: Icons.store_mall_directory_outlined,
            onTap: () => haat++,
          ),
        ],
      ),
    );
    expect(find.text('কী নিয়ে কথা বলতে চান?'), findsOneWidget);
    expect(find.text('গরু'), findsOneWidget);
    expect(find.text('আমাদের ডাক্তার'), findsOneWidget);
    expect(find.text('সব দেখুন'), findsOneWidget);
    await tester.tap(find.text('হাট'));
    expect(haat, 1);
    await tester.scrollUntilVisible(
      find.text('পরের পাতা 7'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('পরের পাতা 7'), findsOneWidget);
  });

  testWidgets('a topic asks the server for that topic only', (tester) async {
    final calls = <String>[];
    final auth = communityAuthApi(
      calls: calls,
      handler: (method, path, body) => {
        'items': <Object>[],
        'nextCursor': null,
      },
    );
    await _pump(tester, _home(CommunityApi(auth)));
    await tester.tap(find.text('গরু'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(calls.any((c) => c.contains('tag=CATTLE')), isTrue);
  });

  testWidgets('courses open from the home page', (tester) async {
    final auth = communityAuthApi(
      handler: (method, path, body) {
        if (path == '/community/courses') {
          return [
            {...communityCourseJson(), 'lessonCount': 4, 'lessons': <Object>[]},
          ];
        }
        return <String, dynamic>{};
      },
    );
    await _pump(tester, _home(CommunityApi(auth)));
    await tester.tap(find.text('পাঠশালা'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('গবাদি পশুর পুষ্টি'), findsOneWidget);
    expect(find.textContaining('৪টি পাঠ'), findsOneWidget);
  });

  testWidgets('without a connection the page stays and offers retry', (
    tester,
  ) async {
    final auth = communityAuthApi(offline: true);
    await _pump(tester, _home(CommunityApi(auth)));
    expect(find.text('কী নিয়ে কথা বলতে চান?'), findsOneWidget);
    expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
  });
}
