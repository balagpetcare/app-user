import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_api.dart';
import '../data/deworming_api.dart';
import '../data/models/models.dart';

/// Override with the signed-in AppController's AuthApi at the Riverpod scope.
final dewormAuthApiProvider = Provider<AuthApi>(
  (ref) => throw StateError(
    'Provide the signed-in AuthApi through a Riverpod override.',
  ),
);

final dewormingApiProvider = Provider<DewormingApi>(
  (ref) => DewormingApi(ref.watch(dewormAuthApiProvider)),
);

final dewormPlanProvider = FutureProvider.autoDispose
    .family<DewormPlan, String>(
      (ref, animalId) => ref.watch(dewormingApiProvider).getPlan(animalId),
    );

final dewormHistoryProvider = FutureProvider.autoDispose
    .family<DewormHistory, String>(
      (ref, animalId) => ref.watch(dewormingApiProvider).getHistory(animalId),
    );

final dewormEventsProvider = FutureProvider.autoDispose
    .family<DewormEvents, String>(
      (ref, animalId) => ref.watch(dewormingApiProvider).getEvents(animalId),
    );

class DewormWithdrawalQuery {
  const DewormWithdrawalQuery(this.animalId, this.intent);
  final String animalId;
  final DewormWithdrawalIntent intent;
  @override
  bool operator ==(Object other) =>
      other is DewormWithdrawalQuery &&
      other.animalId == animalId &&
      other.intent == intent;
  @override
  int get hashCode => Object.hash(animalId, intent);
}

final _withdrawal = FutureProvider.autoDispose
    .family<DewormWithdrawal, DewormWithdrawalQuery>(
      (ref, query) => ref
          .watch(dewormingApiProvider)
          .getWithdrawal(query.animalId, query.intent),
    );

AutoDisposeFutureProvider<DewormWithdrawal> dewormWithdrawalProvider(
  String animalId,
  DewormWithdrawalIntent intent,
) => _withdrawal(DewormWithdrawalQuery(animalId, intent));

class DewormBrandsQuery {
  DewormBrandsQuery(
    this.animalId,
    this.itemId,
    List<String> excludeProductIds,
    this.weightKg,
  ) : excludeProductIds = List.unmodifiable(excludeProductIds);
  final String animalId, itemId;
  final List<String> excludeProductIds;
  final num? weightKg;
  @override
  bool operator ==(Object other) {
    if (other is! DewormBrandsQuery ||
        other.animalId != animalId ||
        other.itemId != itemId ||
        other.weightKg != weightKg ||
        other.excludeProductIds.length != excludeProductIds.length) {
      return false;
    }
    for (var i = 0; i < excludeProductIds.length; i++) {
      if (other.excludeProductIds[i] != excludeProductIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    animalId,
    itemId,
    weightKg,
    Object.hashAll(excludeProductIds),
  );
}

final _brands = FutureProvider.autoDispose
    .family<DewormProducts, DewormBrandsQuery>(
      (ref, query) => ref
          .watch(dewormingApiProvider)
          .getProducts(
            query.animalId,
            query.itemId,
            excludeProductIds: query.excludeProductIds,
            weightKg: query.weightKg,
          ),
    );

/// The products endpoint also requires the owning animal ID.
AutoDisposeFutureProvider<DewormProducts> dewormBrandsProvider(
  String itemId,
  List<String> excludeProductIds,
  num? weightKg, {
  required String animalId,
}) => _brands(DewormBrandsQuery(animalId, itemId, excludeProductIds, weightKg));
