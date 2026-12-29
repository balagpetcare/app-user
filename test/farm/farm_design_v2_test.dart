import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/dev/farm_fixtures.dart';

/// Design v2 pages: the ration hub, the five groups, the mix wizard and the two
/// checkers. Every figure below is the fixture's own sample herd (six animals,
/// three of them covered by a saved mix), so the numbers in the assertions are
/// the ones `/feed/farm-plan` sends.

const _farmId = 'farm-0e14d9ef-6629-4897-98f2-61c68f9ec029';

Future<FarmScope> _scope(String scene) async {
  SharedPreferences.setMockInitialValues({});
  final controller = await AppController.load();
  final api = FixtureFarmDataSource(scene);
  final resolved = await FarmTab.resolve(api);
  return FarmScope(
    controller: controller,
    api: api,
    site: resolved.site,
    section: resolved.section,
  );
}

/// A tall surface so an assertion never depends on what is scrolled into view.
Future<FixtureFarmDataSource> _pump(
  WidgetTester tester, {
  String scene = 'default',
  required Widget Function(FarmScope scope) page,
}) async {
  final scope = await _scope(scene);
  tester.view.physicalSize = const Size(1200, 12000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: page(scope)));
  await tester.pumpAndSettle();
  return scope.api as FixtureFarmDataSource;
}

/// 360dp wide and 1.3× text: the narrowest surface the farm pages must survive.
Future<void> _pumpNarrow(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(360, 2400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(home: page));
  await tester.pumpAndSettle();
}

/// Throws the first layout overflow the frame reported, if any.
void _expectNoOverflow(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

void main() {
  group('ration hub (design 2)', () {
    testWidgets('shows the daily cost and how many animals are covered', (
      tester,
    ) async {
      await _pump(tester, page: (scope) => FarmRationHubPage(scope: scope));
      expect(find.text('রেশন কেন্দ্র'), findsOneWidget);
      expect(find.text('৳৬৮৭'), findsOneWidget);
      expect(find.text('৬টির মধ্যে ৩টি রেশনে আছে'), findsOneWidget);
      expect(find.text('৩টি প্রাণীর রেশন এখনো ঠিক করা হয়নি'), findsOneWidget);
      expect(find.text('৫টি খাবার আছে'), findsOneWidget);
    });

    testWidgets('lists all five groups with their head and covered counts', (
      tester,
    ) async {
      await _pump(tester, page: (scope) => FarmRationHubPage(scope: scope));
      expect(find.text('৫টি দলের অবস্থা'), findsOneWidget);
      expect(find.text('বাছুর'), findsOneWidget);
      expect(find.text('বকনা'), findsOneWidget);
      expect(find.text('বাড়ন্ত এঁড়ে'), findsOneWidget);
      expect(find.text('মোটাতাজা'), findsOneWidget);
      expect(find.text('দুধের ও গাভিন গাই'), findsOneWidget);
      expect(find.text('এই দলে প্রাণী নেই'), findsOneWidget);
      expect(find.text('২টি প্রাণী রেশনে আছে'), findsOneWidget);
      expect(find.text('১টি খাচ্ছে, ১টির তথ্য বাকি'), findsOneWidget);
      expect(find.text('০টি খাচ্ছে, ১টির তথ্য বাকি'), findsNWidgets(2));
    });

    testWidgets('360dp at 1.3x: nothing overflows', (tester) async {
      final scope = await _scope('default');
      await _pumpNarrow(tester, FarmRationHubPage(scope: scope));
      expect(find.text('৫টি দলের অবস্থা'), findsOneWidget);
      // The "৬টির মধ্যে ৩টি রেশনে আছে" chip in `_FarmHubCostCard` sits in a
      // Flexible so it wraps instead of widening the Row.
      expect(tester.takeException(), isNull);
    });
  });

  group('the five groups (design 17)', () {
    testWidgets('each card says its head count and whether a mix runs', (
      tester,
    ) async {
      await _pump(
        tester,
        page: (scope) => FarmGroupRationListPage(scope: scope),
      );
      expect(find.text('দলের রেশন'), findsOneWidget);
      // CALF and HEIFER have one animal each and no mix.
      expect(find.text('১টি প্রাণী · মিশ্রণ বানানো হয়নি'), findsNWidgets(2));
      expect(find.text('২টি প্রাণী · দিনে ১৪ কেজি'), findsOneWidget);
      expect(find.text('২টি প্রাণী · দিনে ২৪ কেজি'), findsOneWidget);
      expect(find.text('চলছে'), findsNWidgets(2));
      // The two groups with no mix, and GROWING, which has no animal either.
      expect(find.text('বানানো হয়নি'), findsNWidgets(3));
      expect(find.text('মিশ্রণ বানান'), findsNWidgets(2));
      expect(find.text('মিশ্রণ দেখুন'), findsNWidgets(2));
      // GROWING has no animal at all, so the card offers the way out.
      expect(find.text('এই দলে প্রাণী নেই'), findsOneWidget);
      expect(find.text('প্রাণী যোগ করুন'), findsOneWidget);
      expect(find.text('৩টি প্রাণী কোনো দলে নেই'), findsOneWidget);
    });

    testWidgets('the group home reads its mix, today and the plan', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        page: (scope) => FarmGroupHomePage(scope: scope, group: 'DAIRY'),
      );
      expect(find.text('দুধের ও গাভিন গাই দল'), findsOneWidget);
      expect(find.text('মিশ্রণ আছে ৯৬ কেজি'), findsOneWidget);
      expect(find.text('৪ দিন চলবে'), findsOneWidget);
      expect(find.text('দল চেক করুন'), findsOneWidget);
      expect(api.calls, contains('GET /feed/mix?farmId=$_farmId'));
      expect(api.calls, contains('GET /feed/today?farmId=$_farmId'));
    });
  });

  group('mix wizard (design 21, 22, 23)', () {
    // The wizard walks the same three steps for every group that has an animal:
    // who is in it, which feeds, how much. GROWING has no animal, so page 18
    // is where its flow stops (its card offers "প্রাণী যোগ করুন" instead).
    const chosen = {'CALF': 1, 'HEIFER': 1, 'FATTENING': 1, 'DAIRY': 2};
    for (final entry in chosen.entries) {
      testWidgets('${entry.key} walks members, feeds, amount and result', (
        tester,
      ) async {
        await _pump(
          tester,
          page: (scope) =>
              FarmGroupMixCreatePage(scope: scope, group: entry.key),
        );
        expect(find.text('দলে কে কে থাকবে?'), findsOneWidget);
        expect(find.text('ধাপ ১ / ৪'), findsOneWidget);
        expect(find.text('তৈরি (${_bn(entry.value)})'), findsOneWidget);
        // The count in the footer is interpolated as a plain number, not digits.
        expect(
          find.text('${entry.value}টি প্রাণী নিয়ে হিসাব হবে'),
          findsOneWidget,
        );

        await tester.tap(find.textContaining('নিয়ে এগোন'));
        await tester.pumpAndSettle();
        expect(find.text('কোন খাবার দিয়ে মিশ্রণ হবে?'), findsOneWidget);
        expect(find.text('দানাদার'), findsOneWidget);
        expect(find.text('গমের ভুষি'), findsOneWidget);

        await tester.tap(find.text('পরের ধাপ'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(find.text('কতদিনের মিশ্রণ বানাবেন?'), findsOneWidget);
        expect(find.text('মোট মিশ্রণ লাগবে'), findsOneWidget);
        expect(find.text('কম খরচের'), findsOneWidget);
        expect(find.text('মাঝারি'), findsOneWidget);
        expect(find.text('বেশি পুষ্টির'), findsOneWidget);

        await tester.tap(find.text('মিশ্রণ হিসাব করুন'));
        await tester.pumpAndSettle();
        expect(find.text('মিশ্রণ তৈরি, দেখে নিন'), findsOneWidget);
        expect(find.text('১০০ ভাগে কী কতটুকু'), findsOneWidget);
      });
    }

    testWidgets('the preview body matches the strict server schema', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        page: (scope) => FarmGroupMixCreatePage(scope: scope, group: 'DAIRY'),
      );
      // Taking কালী out of the mix is the one optional field the body carries.
      await tester.tap(find.text('কালী'));
      await tester.pumpAndSettle();
      expect(find.text('1টি প্রাণী নিয়ে হিসাব হবে'), findsOneWidget);

      await tester.tap(find.textContaining('নিয়ে এগোন'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('পরের ধাপ'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(api.bodies['POST /feed/section-formula'], [
        {
          'farmId': _farmId,
          'group': 'DAIRY',
          'tier': 'BALANCED',
          'breedGroup': 'CROSSBRED',
          'excludeAnimalIds': ['a2'],
          'batchDays': 7,
          'save': false,
        },
      ]);
      // Only the animals that are in the mix are in the answer.
      expect(find.text('১৬৮'), findsOneWidget);
    });

    testWidgets('a saved group mix can be made into stock', (tester) async {
      final api = await _pump(
        tester,
        page: (scope) => FarmGroupMixDetailPage(scope: scope, group: 'DAIRY'),
      );
      expect(find.text('মিশ্রণ চলছে'), findsOneWidget);
      // The batch button lives on the weighing-chart tab.
      await tester.tap(find.text('মাপার তালিকা'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('এই মিশ্রণ বানান'));
      await tester.pumpAndSettle();
      expect(find.text('মিশ্রণ বানাবেন?'), findsOneWidget);
      await tester.tap(find.text('হ্যাঁ'));
      await tester.pumpAndSettle();
      expect(api.bodies['POST /feed/mix'], [
        {
          'farmId': _farmId,
          'action': 'make',
          'group': 'DAIRY',
          'batchKg': 168.0,
        },
      ]);
      expect(find.text('মিশ্রণ মজুদে যোগ হয়েছে'), findsOneWidget);
    });

    testWidgets('a group with no mix is not judged', (tester) async {
      await _pump(
        tester,
        page: (scope) => FarmGroupCheckPage(scope: scope, group: 'HEIFER'),
      );
      expect(find.text('মিশ্রণ বানানো হয়নি'), findsOneWidget);
      expect(find.text('আগে এই দলের খাবারের মিশ্রণ ঠিক করুন।'), findsOneWidget);
    });
  });

  group('group checker (design 27-32)', () {
    testWidgets('a dairy group counts one fine and one short', (tester) async {
      await _pump(
        tester,
        page: (scope) => FarmGroupCheckPage(scope: scope, group: 'DAIRY'),
      );
      expect(find.text('দল চেকার'), findsOneWidget);
      expect(find.text('সব ঠিক'), findsNWidgets(2)); // the figure and a1's chip
      expect(find.text('কম আছে'), findsOneWidget);
      expect(find.text('হিসাব হয়নি'), findsOneWidget);
      expect(find.text('সব ২'), findsOneWidget);
      expect(find.text('সমস্যা আছে ১'), findsOneWidget);
      // a2's own chip and the protein average say the same thing.
      expect(find.text('১টি কম'), findsNWidgets(2));
      expect(find.text('মিশ্রণ ১২ কেজি · ঘাস-খড় ২১.৬ কেজি'), findsNWidgets(2));
      expect(find.text('দলের গড়'), findsOneWidget);
      // Protein is one short, energy and the two minerals are fine; the fibre
      // row has no unknown on this group.
      expect(find.text('ঠিক আছে'), findsNWidgets(3));
    });

    testWidgets(
      'a fattening group shows high, missing and the unknown average',
      (tester) async {
        await _pump(
          tester,
          page: (scope) => FarmGroupCheckPage(scope: scope, group: 'FATTENING'),
        );
        expect(
          find.text('১টি বেশি'),
          findsNWidgets(2),
        ); // a3's chip and the average
        expect(find.text('হিসাব হয়নি'), findsNWidgets(2)); // the figure and a4
        expect(find.text('তথ্য নেই'), findsOneWidget); // the fibre average
        expect(find.text('এটি রোগ নির্ণয় নয়'), findsOneWidget);
      },
    );

    testWidgets('no overflow at 360dp and 1.3x text', (tester) async {
      final scope = await _scope('default');
      await _pumpNarrow(
        tester,
        FarmGroupCheckPage(scope: scope, group: 'DAIRY'),
      );
      expect(find.text('দল চেকার'), findsOneWidget);
      _expectNoOverflow(tester);
    });

    testWidgets('the animal check sends the strict /feed/analyze body', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        page: (scope) => FarmRationCheckInputPage(scope: scope, animalId: 'a1'),
      );
      // The last check for this animal fills the boxes back in, so the button
      // is already live: wheat bran 4 kg and napier 18 kg.
      expect(find.text('২টি খাবার'), findsOneWidget);
      expect(find.text('২২ কেজি'), findsOneWidget);
      await tester.tap(find.text('মিলিয়ে দেখুন'));
      await tester.pumpAndSettle();
      expect(api.bodies['POST /feed/analyze'], [
        {
          'livestockId': 'a1',
          'animal': {
            'purpose': 'DAIRY',
            'breedGroup': 'CROSSBRED',
            'ageMonths': 60,
          },
          'amounts': [
            {'code': 'BD_WHEAT_BRAN', 'asFedKgPerDay': 4.0},
            {'code': 'BD_NAPIER_GRASS', 'asFedKgPerDay': 18.0},
          ],
          'includeSuggestions': true,
          'suggestFrom': 'LIBRARY',
          'record': true,
        },
      ]);
      expect(find.text('চেকারের ফল'), findsOneWidget);
      expect(find.text('কম'), findsWidgets);
      expect(find.text('ঠিক আছে'), findsWidgets);
    });

    testWidgets('kilos and grams are the same amount in Bengali digits', (
      tester,
    ) async {
      await _pump(
        tester,
        page: (scope) => FarmRationCheckInputPage(scope: scope, animalId: 'a1'),
      );
      expect(find.text('৪'), findsWidgets); // wheat bran, 4 kg
      expect(find.text('কেজি / দিন'), findsNWidgets(5));

      await tester.tap(find.text('গ্রাম'));
      await tester.pumpAndSettle();
      expect(find.text('৪০০০'), findsOneWidget);
      expect(find.text('১৮০০০'), findsOneWidget);
      expect(find.text('গ্রাম / দিন'), findsNWidgets(5));
    });
  });

  group('feed library (design 33-35)', () {
    testWidgets('splits the saved feeds into roughage and concentrate', (
      tester,
    ) async {
      await _pump(tester, page: (scope) => FarmFeedLibraryPage(scope: scope));
      expect(find.text('আমার খাবার ৫'), findsOneWidget);
      expect(find.text('সব খাবার ৫'), findsOneWidget);
      expect(find.text('ঘাস ও খড়'), findsOneWidget);
      expect(find.text('নেপিয়ার ঘাস'), findsOneWidget);
      expect(find.text('দানাদার'), findsOneWidget);
      expect(find.text('গমের ভুষি'), findsOneWidget);
      expect(find.text('চালের কুঁড়া'), findsOneWidget);
    });

    testWidgets('saving the library sends the list the server validates', (
      tester,
    ) async {
      final api = await _pump(
        tester,
        page: (scope) => FarmFeedLibraryPage(scope: scope),
      );
      await tester.tap(find.text('ভাণ্ডার সংরক্ষণ করুন'));
      await tester.pumpAndSettle();
      expect(api.bodies['PUT /feed/farm-list'], [
        {
          'codes': [
            'BD_WHEAT_BRAN',
            'BD_RICE_POLISH',
            'BD_SOYBEAN_MEAL',
            'BD_MUSTARD_CAKE',
            'BD_NAPIER_GRASS',
          ],
          'custom': <Object>[],
          'prices': {'BD_SOYBEAN_MEAL': 62.0, 'BD_NAPIER_GRASS': 8.0},
          'own': ['BD_NAPIER_GRASS'],
          'buy': [
            'BD_WHEAT_BRAN',
            'BD_RICE_POLISH',
            'BD_SOYBEAN_MEAL',
            'BD_MUSTARD_CAKE',
          ],
          'preferred': <Object>[],
          'limited': <Object>[],
          'unavailable': <Object>[],
        },
      ]);
      expect(find.text('ভাণ্ডার সংরক্ষণ হয়েছে'), findsOneWidget);
    });

    testWidgets('no overflow at 360dp and 1.3x text', (tester) async {
      final scope = await _scope('default');
      await _pumpNarrow(tester, FarmFeedLibraryPage(scope: scope));
      expect(find.text('আমার খাবার ৫'), findsOneWidget);
      _expectNoOverflow(tester);
    });
  });

  group('milk calves', () {
    testWidgets('a herd with no unweaned calf says so', (tester) async {
      await _pump(tester, page: (scope) => FarmMilkCalvesPage(scope: scope));
      expect(find.text('দুধ খাওয়া বাছুর'), findsOneWidget);
      expect(find.text('দুধ খাওয়া বাছুর নেই'), findsOneWidget);
      expect(
        find.text(
          '৩ মাসের কম বয়স বা ৭৫ কেজির কম ওজনের বাছুর দুধ ও স্টার্টার পায়।',
        ),
        findsOneWidget,
      );
    });
  });
}

/// The app's own Bengali digits, so a count in an assertion reads like the page.
String _bn(int value) => pdDigits('$value');
