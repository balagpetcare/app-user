import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'farm_planning_test.dart' show PlanningFixture, planningController;

class OperationVisualFixture extends PlanningFixture {
  @override
  Future<Map<String, dynamic>> planningRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (method == 'GET' && path.startsWith('/farm-ops/farms/section-1/')) {
      switch (Uri.parse(path).path.split('/').last) {
        case 'daily':
          return {
            'summary': {'milkTotalL': 24, 'feedEntries': 2},
            'items': [
              {
                'id': 'log-1',
                'kind': 'MILK',
                'animalName': 'গাভী ১',
                'quantity': 12,
                'unit': 'L',
                'note': 'সকালের নথি',
                'mine': true,
              },
              {
                'id': 'log-2',
                'kind': 'FEED',
                'quantity': 40,
                'unit': 'KG',
                'mine': false,
              },
            ],
          };
        case 'requests':
          return {
            'requests': [
              {
                'id': 'request-1',
                'summary': 'নতুন প্রাণী যোগ',
                'status': 'PENDING',
              },
            ],
          };
        case 'ledger':
          return {
            'summary': {'incomeTk': 1200, 'expenseTk': 800, 'netTk': 400},
            'entries': [
              {
                'id': 'entry-1',
                'category': 'FEED',
                'labelBn': 'খাদ্য',
                'date': '2026-12-20',
                'amountTk': 800,
              },
            ],
          };
        case 'day-close':
          return {
            'closes': [
              {'day': '2026-12-19', 'note': 'দিনের হিসাব'},
            ],
          };
        case 'sheds':
          return {
            'sheds': [
              {
                'id': 'shed-1',
                'name': 'শেড ১',
                'animalCount': 4,
                'capacityHead': 8,
              },
            ],
          };
        case 'rations':
          return {
            'groups': [
              {
                'stage': 'DAIRY_MILKING',
                'labelBn': 'দুগ্ধবতী',
                'withRation': 3,
                'withoutRation': 1,
              },
            ],
          };
        case 'payroll':
          return {
            'month': '2026-12',
            'lines': [
              {
                'memberId': 'member-1',
                'name': 'কর্মী ১',
                'salaryTk': 9000,
                'paidTk': null,
                'payableTk': 9000,
              },
            ],
          };
        case 'profile':
          return {
            'profile': {'note': 'দুগ্ধ বিভাগের তথ্য', 'capacityHead': 8},
          };
      }
    }
    return super.planningRequest(method, path, body: body);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in [AppLanguage.bengali, AppLanguage.english]) {
        testWidgets(
          'operations visuals $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final controller = await planningController(
              OperationVisualFixture(),
              language,
            );
            final boundary = GlobalKey();
            for (final page in [
              'animals',
              'daily',
              'requests',
              'ledger',
              'day-close',
              'sheds',
              'rations',
              'payroll',
              'members',
              'profile',
            ]) {
              await tester.pumpWidget(
                MaterialApp(
                  theme: PraniDoctorUserApp.themeFor(brightness),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(
                        language == AppLanguage.bengali ? 1.3 : 1,
                      ),
                    ),
                    child: RepaintBoundary(key: boundary, child: child!),
                  ),
                  home: FarmOperationScreen(
                    controller: controller,
                    farmId: 'section-1',
                    page: page,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: page);
              final expected = <String, String>{
                'animals': 'গাভী ১',
                'daily': 'সকালের নথি',
                'requests': 'নতুন প্রাণী যোগ',
                'ledger': language == AppLanguage.bengali ? 'খাদ্য' : 'Feed',
                'day-close': '2026-12-19',
                'sheds': 'শেড ১',
                'rations': 'দুগ্ধবতী',
                'payroll': 'কর্মী ১',
                'members': 'Worker',
                'profile': 'দুগ্ধ বিভাগের তথ্য',
              };
              expect(
                find.textContaining(expected[page]!),
                findsWidgets,
                reason: page,
              );
              if (const bool.fromEnvironment('PD_CAPTURE_FARM')) {
                await expectLater(
                  find.byKey(boundary),
                  matchesGoldenFile(
                    '../../reports/farm-planning-visual/operation-$page-$width-${brightness.name}-${language.name}.png',
                  ),
                );
              }
            }
          },
        );
      }
    }
  }
}
