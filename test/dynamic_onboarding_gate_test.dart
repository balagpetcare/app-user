import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/onboarding/onboarding_gate.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

Map<String, dynamic> _label(String bn, String en) => {'bn': bn, 'en': en};

const _workflowKey = 'customer_context_v1';
const _question = 'Which type of user are you?';

Map<String, dynamic> _definition() => {
  'workflowKey': _workflowKey,
  'version': 1,
  'app': 'USER',
  'steps': [
    {
      'id': 'context',
      'type': 'single_choice',
      'required': true,
      'label': _label('আপনি কী ধরনের ব্যবহারকারী?', _question),
      'options': ['PET', 'FARM', 'BOTH'],
      'optionLabels': {
        'PET': _label('পোষা প্রাণীর মালিক', 'Pet owner'),
        'FARM': _label('খামারি', 'Farmer'),
        'BOTH': _label('দুটোই', 'Both'),
      },
    },
  ],
};

AuthApi _api(List<String> calls, {bool completed = false}) {
  return AuthApi(
    baseUrl: '',
    storage: _Store(),
    transport: (method, path, body, token) async {
      calls.add('$method $path');
      return {
        'data': {
          'definition': _definition(),
          'progress': completed ? {'status': 'COMPLETED', 'answers': []} : null,
        },
      };
    },
  );
}

Widget _app(AuthApi api, {String? userId}) => MaterialApp(
  home: OnboardingGate(
    api: api,
    bengali: false,
    userId: userId,
    forceEnabled: true,
    child: const Text('Home'),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('signed out: shows home and asks the server nothing', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(_app(_api(calls)));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('a sign-in after the app started brings up the questions', (
    tester,
  ) async {
    final calls = <String>[];
    final api = _api(calls);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);

    await tester.pumpWidget(_app(api, userId: 'u1')); // the person signs in
    await tester.pumpAndSettle();

    expect(find.text(_question), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    // One read by the gate (does this person still need the questions?) and
    // one by the question page (it loads the workflow); nothing else.
    expect(calls, [
      'GET /onboarding/$_workflowKey',
      'GET /onboarding/$_workflowKey',
    ]);
  });

  testWidgets('signing out removes the questions again', (tester) async {
    final calls = <String>[];
    final api = _api(calls);
    await tester.pumpWidget(_app(api, userId: 'u1'));
    await tester.pumpAndSettle();
    expect(find.text(_question), findsOneWidget);

    await tester.pumpWidget(_app(api)); // signed out
    await tester.pumpAndSettle();

    expect(find.text(_question), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('"later" goes to home and is remembered for this account', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(_app(_api(calls), userId: 'u1'));
    await tester.pumpAndSettle();
    expect(find.text(_question), findsOneWidget);

    await tester.tap(find.text('Do it later'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);

    // A person who chose "later" a moment ago is not asked at the next start.
    SharedPreferences.setMockInitialValues({
      'onboarding.later.$_workflowKey.u1':
          DateTime.now().millisecondsSinceEpoch,
    });
    calls.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(_api(calls), userId: 'u1'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('a completed workflow shows home', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(_app(_api(calls, completed: true), userId: 'u1'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(calls, ['GET /onboarding/$_workflowKey']);
  });

  test('the "later" memory expires and is kept per account', () async {
    SharedPreferences.setMockInitialValues({});
    final start = DateTime(2026, 12, 29, 10);
    await OnboardingSnooze.start('u1', now: start);

    expect(await OnboardingSnooze.isActive('u1', now: start), isTrue);
    expect(
      await OnboardingSnooze.isActive(
        'u1',
        now: start.add(OnboardingSnooze.duration + const Duration(minutes: 1)),
      ),
      isFalse,
    );
    expect(await OnboardingSnooze.isActive('u2', now: start), isFalse);
  });
}
