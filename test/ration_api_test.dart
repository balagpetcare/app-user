import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/ration/models/ration_models.dart';
import 'package:pranidoctor_user/features/ration/data/ration_errors.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';

void main() {
  test('only qualified server options are offered', () {
    final result = RationResult.fromJson({
      'rations': {
        'rations': [
          {
            'tier': 'BALANCED',
            'qualified': true,
            'safety': {'blocked': false},
            'result': {
              'totals': {'costTk': 25},
              'lines': [],
            },
          },
          {
            'tier': 'HIGH',
            'qualified': true,
            'safety': {'blocked': true},
          },
        ],
      },
      'advice': null,
    });
    expect(result.options.single.tier, RationTier.balanced);
    expect(result.options.single.dailyCost, 25);
  });
  test('request uses strict wire fields and omits absent values', () {
    const request = RationRequest(
      'animal',
      RationAnimalInput(purpose: 'DAIRY', breedGroup: 'CROSSBRED'),
    );
    expect(request.toJson(tier: RationTier.balanced), {
      'livestockId': 'animal',
      'animal': {'purpose': 'DAIRY', 'breedGroup': 'CROSSBRED'},
      'ingredientCodes': <String>[],
      'tier': 'BALANCED',
    });
  });
  test('maps service, weight, library and lock errors', () {
    for (final entry in {
      'WEIGHT_STALE': RationRecovery.weight,
      'FARM_LIBRARY_EMPTY': RationRecovery.library,
      'RATION_LOCKED': RationRecovery.emergency,
    }.entries) {
      expect(
        RationFailure.from(ApiException('error', code: entry.key)).recovery,
        entry.value,
      );
    }
    expect(
      RationFailure.from(const ApiException('error', statusCode: 503)).recovery,
      RationRecovery.unavailable,
    );
  });
}
