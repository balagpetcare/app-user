import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/dynamic_onboarding.dart';

OnboardingStepDef step(Map<String, dynamic> json) =>
    OnboardingStepDef.fromJson({'id': 's', 'type': 'single_choice', ...json});

void main() {
  test('a step without a condition always applies', () {
    expect(step({}).appliesTo({}), isTrue);
  });

  test('equals and in conditions mirror the server grammar', () {
    final pet = step({
      'condition': {
        'field': 'context',
        'in': ['PET', 'BOTH'],
      },
    });
    expect(pet.appliesTo({'context': 'PET'}), isTrue);
    expect(pet.appliesTo({'context': 'BOTH'}), isTrue);
    expect(pet.appliesTo({'context': 'FARM'}), isFalse);
    final only = step({
      'condition': {'field': 'context', 'equals': 'FARM'},
    });
    expect(only.appliesTo({'context': 'FARM'}), isTrue);
    expect(only.appliesTo({'context': 'PET'}), isFalse);
  });

  test('a missing controlling answer hides the step', () {
    final pet = step({
      'condition': {'field': 'context', 'equals': 'PET'},
    });
    expect(pet.appliesTo({}), isFalse);
  });

  test('parses options, required flag and labels', () {
    final parsed = step({
      'required': true,
      'options': ['A', 'B'],
      'optionLabels': {
        'A': {'bn': 'ক', 'en': 'A'},
      },
    });
    expect(parsed.required, isTrue);
    expect(parsed.options, ['A', 'B']);
    expect(parsed.optionLabels.containsKey('A'), isTrue);
  });

  test('the flow is off unless the compile flag is set', () {
    expect(DynamicOnboardingFlags.enabled, isFalse);
  });
}
