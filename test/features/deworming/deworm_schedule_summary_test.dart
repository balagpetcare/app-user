import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/deworming/data/models/models.dart';
import 'package:pranidoctor_user/features/deworming/pages/deworming_pages.dart';
import 'package:pranidoctor_user/features/deworming/state/deworming_providers.dart';

DewormPlan _plan({required bool available, List<String> states = const []}) {
  final item =
      (jsonDecode(File('test/fixtures/deworming/plan.json').readAsStringSync())
              as Map)['data']['items'][0]
          as Map;
  return DewormPlan.fromJson({
    'available': available,
    'vetApproved': true,
    'reviewPending': false,
    'needsHistoryAnswer': false,
    'needsGroupSelection': false,
    'needsLactationAnswer': false,
    'authorizedAt': null,
    'vetNoteBn': null,
    'weight': null,
    'items': [
      for (final state in states) {...item, 'state': state},
    ],
  });
}

Widget _host(DewormPlan plan) => ProviderScope(
  overrides: [dewormPlanProvider('animal-1').overrideWith((ref) async => plan)],
  child: const MaterialApp(
    home: Scaffold(body: DewormPlanSummary(animalId: 'animal-1')),
  ),
);

void main() {
  testWidgets('schedule summary shows no-plan state', (tester) async {
    await tester.pumpWidget(_host(_plan(available: false)));
    await tester.pumpAndSettle();
    expect(find.text('কোনো কৃমিনাশক পরিকল্পনা নেই।'), findsOneWidget);
  });

  testWidgets('schedule summary shows next item', (tester) async {
    await tester.pumpWidget(_host(_plan(available: true, states: ['DUE'])));
    await tester.pumpAndSettle();
    expect(find.textContaining('পরবর্তী:'), findsOneWidget);
  });

  testWidgets('schedule summary shows overdue count', (tester) async {
    await tester.pumpWidget(
      _host(_plan(available: true, states: ['OVERDUE', 'OVERDUE'])),
    );
    await tester.pumpAndSettle();
    expect(find.text('বকেয়া: 2'), findsOneWidget);
  });
}
