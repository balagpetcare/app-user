import '../../auth/auth_api.dart';
import 'models/models.dart';

class DewormingApi {
  const DewormingApi(this.auth);
  final AuthApi auth;

  String _id(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value)) {
      throw ArgumentError.value(value, 'id', 'Invalid identifier');
    }
    return value;
  }

  String _subject(
    String id,
    DewormSubjectKind kind,
    String endpoint, [
    Map<String, String>? query,
  ]) => Uri(
    path: '/deworming/${kind.name}/${_id(id)}/$endpoint',
    queryParameters: query == null || query.isEmpty ? null : query,
  ).toString();

  Future<DewormSetup> getSetup(
    String id, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormSetup.fromJson(
    await auth.dewormingRequest('GET', _subject(id, kind, 'setup')),
  );

  Future<DewormSetup> putSetup(
    String id,
    DewormDeclaration declaration, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormSetup.fromJson(
    await auth.dewormingRequest(
      'PUT',
      _subject(id, kind, 'setup'),
      body: {'historyDeclaration': declaration.wire},
    ),
  );

  Future<DewormPlan> getPlan(
    String id, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormPlan.fromJson(
    await auth.dewormingRequest('GET', _subject(id, kind, 'plan')),
  );

  Future<DewormProducts> getProducts(
    String id,
    String itemId, {
    List<String> excludeProductIds = const [],
    num? weightKg,
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormProducts.fromJson(
    await auth.dewormingRequest(
      'GET',
      _subject(id, kind, 'products', {
        'itemId': _id(itemId),
        if (excludeProductIds.isNotEmpty)
          'excludeProductIds': excludeProductIds.map(_id).join(','),
        if (weightKg != null) 'weightKg': weightKg.toString(),
      }),
    ),
  );

  Future<DewormWithdrawal> getWithdrawal(
    String id,
    DewormWithdrawalIntent intent, {
    String? onKey,
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormWithdrawal.fromJson(
    await auth.dewormingRequest(
      'GET',
      _subject(id, kind, 'withdrawal', {
        'intent': intent.name.toUpperCase(),
        'on': ?onKey,
      }),
    ),
  );

  Future<DewormEvents> getEvents(
    String id, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormEvents.fromJson(
    await auth.dewormingRequest('GET', _subject(id, kind, 'events')),
  );

  Future<DewormEvent> postEvent(
    String id,
    DewormEventInput input, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormEvent.fromJson(
    await auth.dewormingRequest(
      'POST',
      _subject(id, kind, 'events'),
      body: input.toJson(),
    ),
  );

  Future<DewormHistory> getHistory(
    String id, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormHistory.fromJson(
    await auth.dewormingRequest('GET', _subject(id, kind, 'history')),
  );

  Future<DewormEvent> postHistory(
    String id,
    DewormHistoryInput input, {
    DewormSubjectKind kind = DewormSubjectKind.animals,
  }) async => DewormEvent.fromJson(
    await auth.dewormingRequest(
      'POST',
      _subject(id, kind, 'history'),
      body: input.toJson(),
    ),
  );

  Future<DewormCare> getCare(String animalId) async => DewormCare.fromJson(
    await auth.dewormingRequest('GET', '/care/animals/${_id(animalId)}'),
  );

  Future<DewormCompletion> completeTask(
    String animalId,
    DewormCompletionInput input,
  ) async => DewormCompletion.fromJson(
    await auth.dewormingRequest(
      'POST',
      '/care/animals/${_id(animalId)}/tasks/complete',
      body: input.toJson(),
    ),
  );
}
