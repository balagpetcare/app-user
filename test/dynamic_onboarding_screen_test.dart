import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/onboarding/onboarding_screen.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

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

const _customerWorkflowKey = 'customer_context_v1';

Map<String, dynamic> _definition() => {
  'workflowKey': _customerWorkflowKey,
  'version': 1,
  'app': 'USER',
  'steps': [
    {
      'id': 'context',
      'type': 'single_choice',
      'required': true,
      'label': _label(
        'আপনি কী ধরনের ব্যবহারকারী?',
        'Which type of user are you?',
      ),
      'help': _label(
        'পরে যেকোনো সময় বদলাতে পারবেন।',
        'You can change this later.',
      ),
      'options': ['PET', 'FARM', 'BOTH'],
      'optionLabels': {
        'PET': _label('পোষা প্রাণীর মালিক', 'Pet owner'),
        'FARM': _label('খামারি', 'Farmer'),
        'BOTH': _label('দুটোই', 'Both'),
      },
    },
    {
      'id': 'pet_kinds',
      'type': 'multi_choice',
      'required': true,
      'condition': {
        'field': 'context',
        'in': ['PET', 'BOTH'],
      },
      'label': _label(
        'আপনার কোন কোন পোষা প্রাণী আছে?',
        'Which pets do you have?',
      ),
      'options': ['DOG', 'CAT', 'BIRD', 'OTHER'],
      'optionLabels': {
        'DOG': _label('কুকুর', 'Dog'),
        'CAT': _label('বিড়াল', 'Cat'),
        'BIRD': _label('পাখি', 'Bird'),
        'OTHER': _label('অন্যান্য', 'Other'),
      },
    },
    {
      'id': 'farm_kinds',
      'type': 'multi_choice',
      'required': true,
      'condition': {
        'field': 'context',
        'in': ['FARM', 'BOTH'],
      },
      'label': _label(
        'আপনার খামারে কোন কোন প্রাণী আছে?',
        'Which animals are on your farm?',
      ),
      'options': [
        'COW',
        'BUFFALO',
        'GOAT',
        'SHEEP',
        'CHICKEN',
        'DUCK',
        'OTHER',
      ],
      'optionLabels': {
        'COW': _label('গরু', 'Cattle'),
        'GOAT': _label('ছাগল', 'Goat'),
      },
    },
  ],
};

({List<String> calls, Map<String, dynamic> state}) _harness() {
  final state = <String, dynamic>{'answers': <Map<String, dynamic>>[]};
  return (calls: <String>[], state: state);
}

AuthApi _api(
  List<String> calls,
  Map<String, dynamic> state, {
  Object? failSaveWith,
}) {
  return AuthApi(
    baseUrl: '',
    storage: _Store(),
    transport: (method, path, body, token) async {
      calls.add('$method $path');
      if (method == 'GET') {
        return {
          'data': {
            'definition': _definition(),
            'progress':
                state['answers'] is List &&
                    (state['answers'] as List).isNotEmpty
                ? {
                    'status': state['status'] ?? 'IN_PROGRESS',
                    'answers': state['answers'],
                  }
                : null,
          },
        };
      }
      if (method == 'PUT') {
        if (failSaveWith != null) throw failSaveWith;
        final match = RegExp(
          r'^/onboarding/' +
              _customerWorkflowKey +
              r'/answers/([A-Za-z0-9_]+)$',
        ).firstMatch(path);
        final stepId = match?.group(1);
        if (stepId == null) throw const ApiException('bad path');
        final answers = (state['answers'] as List)
            .where((a) => (a as Map)['stepId'] != stepId)
            .toList();
        answers.add({'stepId': stepId, 'value': body?['value']});
        state['answers'] = answers;
        return {
          'data': {'status': 'IN_PROGRESS', 'answers': state['answers']},
        };
      }
      // POST complete
      state['status'] = 'COMPLETED';
      return {
        'data': {'status': 'COMPLETED', 'answers': state['answers']},
      };
    },
  );
}

Future<void> _pumpFlow(
  WidgetTester tester,
  AuthApi api, {
  bool bengali = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: DynamicOnboardingPage(
        api: api,
        bengali: bengali,
        onFinished: (context, {required completed}) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the first step and disables Continue until answered', (
    tester,
  ) async {
    final harness = _harness();
    await _pumpFlow(tester, _api(harness.calls, harness.state));

    expect(find.text('Which type of user are you?'), findsOneWidget);
    expect(find.text('Step 1 of 1'), findsOneWidget);
    expect(find.text('Pet owner'), findsOneWidget);

    // The only visible step is also the last, so the primary action is Finish.
    final finishButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Finish'),
    );
    expect(finishButton.onPressed, isNull);

    await tester.tap(find.text('Pet owner'));
    await tester.pump();
    // Answering context reveals pet_kinds, so the action becomes Continue.
    final enabled = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    );
    expect(enabled.onPressed, isNotNull);
  });

  testWidgets('renders in Bengali with Bengali digit step count', (
    tester,
  ) async {
    final harness = _harness();
    await _pumpFlow(tester, _api(harness.calls, harness.state), bengali: true);

    expect(find.text('আপনি কী ধরনের ব্যবহারকারী?'), findsOneWidget);
    expect(find.text('ধাপ ১ / ১'), findsOneWidget);
    expect(find.text('পোষা প্রাণীর মালিক'), findsOneWidget);
  });

  testWidgets('multi-select toggles choices and keeps them on next step', (
    tester,
  ) async {
    final harness = _harness();
    final api = _api(harness.calls, harness.state);
    await _pumpFlow(tester, api);

    await tester.tap(find.text('Pet owner'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Now on the multi-choice pet step.
    expect(find.text('Which pets do you have?'), findsOneWidget);
    expect(find.text('You can choose more than one.'), findsOneWidget);

    await tester.tap(find.text('Dog'));
    await tester.pump();
    await tester.tap(find.text('Cat'));
    await tester.pump();

    // Toggle Dog off again.
    await tester.tap(find.text('Dog'));
    await tester.pump();

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    // The PUT body for pet_kinds must be exactly ['CAT'].
    final putCalls = harness.calls.where((c) => c.startsWith('PUT')).toList();
    expect(putCalls, isNotEmpty);
    final answers = (harness.state['answers'] as List).cast<Map>();
    final kinds =
        answers.firstWhere((a) => a['stepId'] == 'pet_kinds')['value'] as List;
    expect(kinds, ['CAT']);
  });

  testWidgets('a failed save keeps the answer and shows the error notice', (
    tester,
  ) async {
    final harness = _harness();
    final api = _api(
      harness.calls,
      harness.state,
      failSaveWith: const ApiException('offline'),
    );
    await _pumpFlow(tester, api);

    await tester.tap(find.text('Pet owner'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Not saved'), findsOneWidget);
    expect(
      find.text('Could not save. Check your connection and try again.'),
      findsOneWidget,
    );

    // The choice remains selected on the same step.
    expect(find.text('Which type of user are you?'), findsOneWidget);

    // Retry succeeds after the transport recovers.
    final retryApi = _api(harness.calls, harness.state);
    await tester.pumpWidget(
      MaterialApp(
        home: DynamicOnboardingPage(
          api: retryApi,
          bengali: false,
          onFinished: (context, {required completed}) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Which type of user are you?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Which pets do you have?'), findsOneWidget);
  });

  testWidgets('resumes at the first unanswered required step', (tester) async {
    final harness = _harness();
    // context answered, pet_kinds not — the flow must land on pet_kinds.
    harness.state['answers'] = [
      {'stepId': 'context', 'value': 'PET'},
    ];
    await _pumpFlow(tester, _api(harness.calls, harness.state));

    expect(find.text('Which pets do you have?'), findsOneWidget);
  });

  testWidgets('Later calls onFinished with completed:false', (tester) async {
    final harness = _harness();
    String? finishedContext;
    var finishedCompleted = true;
    await tester.pumpWidget(
      MaterialApp(
        home: DynamicOnboardingPage(
          api: _api(harness.calls, harness.state),
          bengali: false,
          onFinished: (context, {required completed}) {
            finishedContext = context;
            finishedCompleted = completed;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Do it later'));
    await tester.pumpAndSettle();

    expect(finishedContext, isNull);
    expect(finishedCompleted, isFalse);
  });

  testWidgets('Later on a question also reports onLater', (tester) async {
    final harness = _harness();
    var laterCalls = 0;
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DynamicOnboardingPage(
          api: _api(harness.calls, harness.state),
          bengali: false,
          onLater: () => laterCalls += 1,
          onFinished: (context, {required completed}) => finished = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Do it later'));
    await tester.pumpAndSettle();

    expect(laterCalls, 1);
    expect(finished, isTrue);
  });

  testWidgets('completing the workflow calls onFinished with the context', (
    tester,
  ) async {
    final harness = _harness();
    String? finishedContext;
    var finishedCompleted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DynamicOnboardingPage(
          api: _api(harness.calls, harness.state),
          bengali: false,
          onFinished: (context, {required completed}) {
            finishedContext = context;
            finishedCompleted = completed;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pet owner'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dog'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    // Completion confirmation screen.
    expect(find.text('Setup complete'), findsOneWidget);
    await tester.tap(find.text("Let's get started"));
    await tester.pumpAndSettle();

    expect(finishedContext, 'PET');
    expect(finishedCompleted, isTrue);
  });
}
