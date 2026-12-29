import '../../auth/auth_api.dart';
import '../models/ration_models.dart';

class RationApi {
  const RationApi(this.auth);
  final AuthApi auth;
  Future<List<FeedIngredient>> ingredients() async =>
      objectsOf((await auth.feedRequest('GET', '/feed/ingredients'))['items'])
          .map(FeedIngredient.fromJson)
          .toList();
  Future<FarmFeedList> farmList() async =>
      FarmFeedList.fromJson(await auth.feedRequest('GET', '/feed/farm-list'));
  Future<FarmFeedList> saveFarmList(FarmFeedList list) async =>
      FarmFeedList.fromJson(
        await auth.feedRequest('PUT', '/feed/farm-list', body: list.toJson()),
      );
  Future<FarmFeedList> addFeeds(List<String> codes) async =>
      FarmFeedList.fromJson(
        await auth.feedRequest(
          'POST',
          '/feed/farm-list/add',
          body: {'codes': codes},
        ),
      );
  Future<RationResult> calculate(RationRequest request) async =>
      RationResult.fromJson(
        await auth.feedRequest('POST', '/feed/rations', body: request.toJson()),
      );
  Future<Json> save(
    RationRequest request,
    RationTier tier, {
    Json? emergency,
    bool draft = false,
  }) => auth.feedRequest(
    'POST',
    draft ? '/feed/draft' : '/feed/plan',
    body: request.toJson(tier: tier, emergency: emergency),
  );
  Future<ActiveRation> active(String id) async => ActiveRation.fromJson(
    await auth.feedRequest('GET', '/feed/plan/${Uri.encodeComponent(id)}'),
  );
  Future<Json> nutrition(String id) => auth.feedRequest(
    'GET',
    '/feed/plan/${Uri.encodeComponent(id)}/nutrition',
  );
  Future<Json> product(String code) =>
      auth.feedRequest('GET', '/feed/pd-products/${Uri.encodeComponent(code)}');
  Future<Json> analyze(
    RationRequest request,
    List<Json> amounts, {
    bool suggestions = false,
    String? suggestFrom,
  }) => auth.feedRequest(
    'POST',
    '/feed/analyze',
    body: {
      'livestockId': request.livestockId,
      'animal': request.animal.toJson(),
      'amounts': amounts,
      'includeSuggestions': suggestions,
      'suggestFrom': ?suggestFrom,
    },
  );
  Future<Json> weight(String id, {bool fattening = false, double? kg}) =>
      auth.animalWeight(id, fattening: fattening, knownKg: kg);

  /// Tape measure (cm) → the server's estimate, its error band and the
  /// adjustment limits. Nothing is saved by this call.
  Future<Json> weightPreview(
    String id, {
    required double heartGirthCm,
    required double bodyLengthCm,
  }) => auth.planningRequest(
    'POST',
    '/animals/${Uri.encodeComponent(id)}/weight/preview',
    body: {'heartGirthCm': heartGirthCm, 'bodyLengthCm': bodyLengthCm},
  );

  /// Saves a tape-measured weight (`PREVIEW` numbers are never reused).
  Future<Json> recordTape(
    String id, {
    required double weightKg,
    required double heartGirthCm,
    required double bodyLengthCm,
    bool acknowledgeJump = false,
  }) => auth.planningRequest(
    'POST',
    '/animals/${Uri.encodeComponent(id)}/weight',
    body: {
      'method': 'TAPE',
      'weightKg': weightKg,
      'heartGirthCm': heartGirthCm,
      'bodyLengthCm': bodyLengthCm,
      if (acknowledgeJump) 'acknowledgeJump': true,
    },
  );
  Future<List<Json>> animals() async =>
      objectsOf((await auth.registryGet('/animals'))['animals']);
  Future<Json> store() => auth.feedRequest('GET', '/feed/store');
  Future<Json> storeItem(Json body) =>
      auth.feedRequest('PUT', '/feed/store/item', body: body);
  Future<Json> ledger(Json body) =>
      auth.feedRequest('POST', '/feed/store/ledger', body: body);
}
