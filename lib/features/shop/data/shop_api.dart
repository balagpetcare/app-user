import 'dart:convert';
import 'dart:io';

import '../../auth/auth_api.dart';
import '../../auth/auth_models.dart';
import '../models/shop_models.dart';

/// Uploads one photo through the app's own upload route (`/api/mobile/upload`, the same one the
/// animal photos use) and answers the path a review or a return stores:
/// `/api/mobile/uploads/<id>`. The server keeps the owner, the file type and the size checks.
///
/// ponytail: no refresh-token retry in the middle of an upload; a 401 surfaces as the shop's own
/// "sign in again" failure and the customer taps once more. Add the refresh path when that is seen.
/// Shop review photos are shown to every customer on the product page, so they carry their own
/// purpose (`SHOP_REVIEW_PHOTO`, public download). Return evidence is staff-only and stays
/// `GENERAL_MEDIA`, private to the owner and to staff.
Future<String> uploadShopPhoto(
  AuthApi auth,
  List<int> bytes,
  String mime, {
  String purpose = 'GENERAL_MEDIA',
}) async {
  if (bytes.isEmpty ||
      bytes.length > 12 * 1024 * 1024 ||
      !['image/jpeg', 'image/png', 'image/webp'].contains(mime)) {
    throw const ApiException('Photo upload failed.');
  }
  if (!['GENERAL_MEDIA', 'SHOP_REVIEW_PHOTO'].contains(purpose)) {
    throw const ApiException('Photo upload failed.');
  }
  final token = await auth.storage.readAccessToken();
  if (token == null) {
    throw const ApiException('Session expired.', statusCode: 401);
  }
  final boundary = 'prani-${DateTime.now().microsecondsSinceEpoch}';
  final extension = mime == 'image/png'
      ? 'png'
      : mime == 'image/webp'
      ? 'webp'
      : 'jpg';
  final client = HttpClient();
  try {
    final request = await client
        .postUrl(Uri.parse('${auth.baseUrl}/api/mobile/upload'))
        .timeout(const Duration(seconds: 10));
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );
    request.add(
      utf8.encode(
        '--$boundary\r\nContent-Disposition: form-data; name="purpose"\r\n\r\n$purpose\r\n'
        '--$boundary\r\nContent-Disposition: form-data; name="file"; filename="photo.$extension"\r\n'
        'Content-Type: $mime\r\n\r\n',
      ),
    );
    request.add(bytes);
    request.add(utf8.encode('\r\n--$boundary--\r\n'));
    final response = await request.close().timeout(const Duration(seconds: 45));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Photo upload failed.',
        statusCode: response.statusCode,
      );
    }
    final id = authObject(jsonDecode(body))['fileId'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid upload response.');
    }
    return '/api/mobile/uploads/$id';
  } finally {
    client.close(force: true);
  }
}

/// Everything a shop screen may ask the server. One production implementation ([ShopApi]) and one
/// fixture implementation (`FixtureShopSource`) in `lib/dev/`, so every screen is reachable without
/// a backend.
abstract class ShopSource {
  Future<ShopHome> home();

  Future<List<ShopDepartment>> departments({String? animal});

  Future<ShopDepartment> department(String key);

  Future<ShopPage> products({
    String? department,
    String? sub,
    String? query,
    String? animal,
    String? brand,
    double? minPrice,
    double? maxPrice,
    bool inStockOnly,
    String sort,
    int page,
  });

  Future<ShopFilters> filters({
    String? department,
    String? sub,
    String? query,
    String? animal,
    String? brand,
    double? minPrice,
    double? maxPrice,
    bool inStockOnly,
  });

  Future<ShopProduct> product(String kind, String id, {String? variantId});

  Future<List<ShopReview>> reviews(String kind, String id, {int page});

  Future<List<ShopQuestionView>> questions(String kind, String id);

  Future<void> askQuestion(String kind, String id, String question);

  Future<void> reportPrice({
    required String kind,
    required String variantId,
    String? sourceId,
    String? note,
  });

  Future<ShopSearchResult> search(String query);

  Future<List<String>> recentSearches();

  Future<void> forgetSearch(String term);

  Future<List<ShopStockLegendItem>> stockLegend();

  Future<ShopQuote> quote(List<ShopCartLine> lines, {String? couponCode});

  Future<ShopPlacedOrder> placeOrder({
    required List<ShopCartLine> lines,
    required String addressId,
    required String paymentMethod,
    required String idempotencyKey,
    String? couponCode,
    String? note,
    String? prescriptionId,
    required double expectedTotalBdt,
  });

  Future<ShopOrderPage> orders({String tab, int page});

  Future<ShopOrderDetail> order(String id);

  Future<void> cancelOrder(String id, String reason);

  Future<ShopReorderResult> reorder(String id);

  Future<String> verifyPayment(String id, String merchantTransactionId);

  Future<ShopPaymentStarted> payAgain(String id);

  Future<ShopOverview> overview();

  Future<List<ShopArea>> areas(String level, {String? parentId});

  /// F6: the upazilas nearest a position. The area tables hold no coordinates today, so the route
  /// answers an empty list; the form saves the position either way and the customer picks the area.
  Future<List<ShopArea>> nearestAreas(double lat, double lng) async => const [];

  Future<List<ShopAddress>> addresses();

  Future<ShopAddress> saveAddress({
    String? id,
    required String recipientName,
    required String phone,
    required String areaText,
    required String addressLine,
    String? label,
    String? landmark,
    String? divisionId,
    String? districtId,
    String? upazilaId,
    String? unionId,
    bool isDefault,
  });

  /// F2/F4/F7: the form's own write. It sends the area ids it was given, the city corporation and
  /// typed ward, and the position when the customer took one. `label` and `landmark` are no longer
  /// sent: the columns and the values already stored stay as they are.
  ///
  /// A source that has no place data keeps the older call, so nothing that already worked changes.
  Future<ShopAddress> saveAddressAt({
    String? id,
    required String recipientName,
    required String phone,
    required String divisionId,
    required String districtId,
    String? upazilaId,
    String? cityCorporation,
    String? wardNo,
    required String areaText,
    required String addressLine,
    bool isDefault = false,
    double? latitude,
    double? longitude,
    double? accuracyM,
    DateTime? locationTakenAt,
  }) => saveAddress(
    id: id,
    recipientName: recipientName,
    phone: phone,
    areaText: areaText,
    addressLine: addressLine,
    divisionId: divisionId,
    districtId: districtId,
    upazilaId: upazilaId,
    isDefault: isDefault,
  );

  Future<void> deleteAddress(String id);

  Future<void> makeAddressDefault(String id);

  Future<List<ShopSavedItem>> wishlist();

  Future<void> addWishlist(String kind, String variantId);

  Future<void> removeWishlist(String kind, String variantId);

  Future<void> addStockAlert(String kind, String variantId);

  Future<void> removeStockAlert(String kind, String variantId);

  Future<ShopCouponList> coupons(double subtotalBdt);

  Future<ShopCouponUse> checkCoupon(String code, double subtotalBdt);

  Future<List<ShopPrescription>> prescriptions();

  Future<void> writeReview({
    required String orderItemId,
    required int rating,
    String? body,
    List<String> photoUrls,
  });

  Future<List<ShopReturnView>> returns();

  Future<void> createReturn({
    required String orderItemId,
    required String reason,
    String? note,
    String? photoUrl,
  });
}

class ShopPlacedOrder {
  const ShopPlacedOrder({
    required this.orderId,
    required this.orderNo,
    required this.totalBdt,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.redirectUrl,
    required this.merchantTransactionId,
  });

  final String orderId;
  final String orderNo;
  final double totalBdt;
  final String paymentMethod;
  final String paymentStatus;
  final String? redirectUrl;
  final String? merchantTransactionId;

  factory ShopPlacedOrder.fromJson(Json json) => ShopPlacedOrder(
    orderId: strOf(json['orderId']),
    orderNo: strOf(json['orderNo']),
    totalBdt: numOf(json['totalBdt']),
    paymentMethod: strOf(json['paymentMethod']),
    paymentStatus: strOf(json['paymentStatus']),
    redirectUrl: strOrNull(json['redirectUrl']),
    merchantTransactionId: strOrNull(json['merchantTransactionId']),
  );
}

/// What a fresh payment attempt hands back: the page to open, and the id to verify afterwards.
class ShopPaymentStarted {
  const ShopPaymentStarted({
    required this.redirectUrl,
    required this.merchantTransactionId,
  });

  final String? redirectUrl;
  final String merchantTransactionId;

  factory ShopPaymentStarted.fromJson(Json json) => ShopPaymentStarted(
    redirectUrl: strOrNull(json['redirectUrl']),
    merchantTransactionId: strOf(json['merchantTransactionId']),
  );
}

class ShopApi implements ShopSource {
  const ShopApi(this.auth);

  final AuthApi auth;

  Future<Json> _get(String path, [Map<String, String> query = const {}]) =>
      auth.shopRequest('GET', path, query: query);

  Future<Json> _post(String path, [Json? body]) =>
      auth.shopRequest('POST', path, body: body);

  Future<Json> _put(String path, [Json? body]) =>
      auth.shopRequest('PUT', path, body: body);

  Future<Json> _delete(String path, [Map<String, String> query = const {}]) =>
      auth.shopRequest('DELETE', path, query: query);

  @override
  Future<ShopHome> home() async => ShopHome.fromJson(await _get('/home'));

  @override
  Future<List<ShopDepartment>> departments({String? animal}) async => rowsOf(
    (await _get('/departments', {
      if (animal != null && animal.isNotEmpty) 'animal': animal,
    }))['items'],
  ).map(ShopDepartment.fromJson).toList(growable: false);

  @override
  Future<ShopDepartment> department(String key) async =>
      ShopDepartment.fromJson(await _get('/departments/$key'));

  @override
  Future<ShopPage> products({
    String? department,
    String? sub,
    String? query,
    String? animal,
    String? brand,
    double? minPrice,
    double? maxPrice,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
  }) async => ShopPage.fromJson(
    await _get('/products', {
      if (department != null && department.isNotEmpty) 'department': department,
      if (sub != null && sub.isNotEmpty) 'sub': sub,
      if (query != null && query.isNotEmpty) 'q': query,
      if (animal != null && animal.isNotEmpty) 'animal': animal,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      if (minPrice != null) 'minPrice': minPrice.toStringAsFixed(0),
      if (maxPrice != null) 'maxPrice': maxPrice.toStringAsFixed(0),
      if (inStockOnly) 'inStock': 'true',
      'sort': sort,
      'page': '$page',
    }),
  );

  @override
  Future<ShopFilters> filters({
    String? department,
    String? sub,
    String? query,
    String? animal,
    String? brand,
    double? minPrice,
    double? maxPrice,
    bool inStockOnly = false,
  }) async => ShopFilters.fromJson(
    await _get('/filters', {
      if (department != null && department.isNotEmpty) 'department': department,
      if (sub != null && sub.isNotEmpty) 'sub': sub,
      if (query != null && query.isNotEmpty) 'q': query,
      if (animal != null && animal.isNotEmpty) 'animal': animal,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      if (minPrice != null) 'minPrice': minPrice.toStringAsFixed(0),
      if (maxPrice != null) 'maxPrice': maxPrice.toStringAsFixed(0),
      if (inStockOnly) 'inStock': 'true',
    }),
  );

  @override
  Future<ShopProduct> product(
    String kind,
    String id, {
    String? variantId,
  }) async => ShopProduct.fromJson(
    await _get('/products/$kind/${_seg(id)}', {
      if (variantId != null && variantId.isNotEmpty) 'variantId': variantId,
    }),
  );

  @override
  Future<List<ShopReview>> reviews(
    String kind,
    String id, {
    int page = 1,
  }) async => rowsOf(
    (await _get('/products/$kind/${_seg(id)}/reviews', {
      'page': '$page',
    }))['items'],
  ).map(ShopReview.fromJson).toList(growable: false);

  @override
  Future<List<ShopQuestionView>> questions(String kind, String id) async =>
      rowsOf((await _get('/products/$kind/${_seg(id)}/questions'))['items'])
          .map(ShopQuestionView.fromJson)
          .toList(growable: false);

  @override
  Future<void> askQuestion(String kind, String id, String question) async {
    await _post('/products/$kind/${_seg(id)}/questions', {
      'question': question,
    });
  }

  @override
  Future<void> reportPrice({
    required String kind,
    required String variantId,
    String? sourceId,
    String? note,
  }) async {
    await _post('/products/$kind/${_seg(variantId)}/price-report', {
      'variantId': variantId,
      'sourceId': ?sourceId,
      'note': ?note,
    });
  }

  @override
  Future<ShopSearchResult> search(String query) async =>
      ShopSearchResult.fromJson(await _get('/search', {'q': query}));

  @override
  Future<List<String>> recentSearches() async =>
      stringsOf((await _get('/search/recent'))['items']);

  @override
  Future<void> forgetSearch(String term) async {
    await _delete('/search/recent', {'term': term});
  }

  @override
  Future<List<ShopStockLegendItem>> stockLegend() async =>
      rowsOf((await _get('/stock-legend'))['items'])
          .map(ShopStockLegendItem.fromJson)
          .toList(growable: false);

  @override
  Future<ShopQuote> quote(
    List<ShopCartLine> lines, {
    String? couponCode,
  }) async => ShopQuote.fromJson(
    await _post('/cart/quote', {
      'items': lines.map((line) => line.toJson()).toList(growable: false),
      'couponCode': ?couponCode,
    }),
  );

  @override
  Future<ShopPlacedOrder> placeOrder({
    required List<ShopCartLine> lines,
    required String addressId,
    required String paymentMethod,
    required String idempotencyKey,
    String? couponCode,
    String? note,
    String? prescriptionId,
    required double expectedTotalBdt,
  }) async => ShopPlacedOrder.fromJson(
    await _post('/orders', {
      'items': lines.map((line) => line.toJson()).toList(growable: false),
      'addressId': addressId,
      'paymentMethod': paymentMethod,
      'idempotencyKey': idempotencyKey,
      'expectedTotalBdt': expectedTotalBdt,
      'couponCode': ?couponCode,
      'note': ?note,
      'prescriptionId': ?prescriptionId,
    }),
  );

  @override
  Future<ShopOrderPage> orders({String tab = 'all', int page = 1}) async =>
      ShopOrderPage.fromJson(
        await _get('/orders', {'tab': tab, 'page': '$page'}),
      );

  @override
  Future<ShopOrderDetail> order(String id) async =>
      ShopOrderDetail.fromJson(await _get('/orders/${_seg(id)}'));

  @override
  Future<void> cancelOrder(String id, String reason) async {
    await _post('/orders/${_seg(id)}/cancel', {'reason': reason});
  }

  @override
  Future<ShopReorderResult> reorder(String id) async =>
      ShopReorderResult.fromJson(await _post('/orders/${_seg(id)}/reorder'));

  @override
  Future<String> verifyPayment(String id, String merchantTransactionId) async =>
      strOf(
        (await _post('/orders/${_seg(id)}/payment', {
          'merchantTransactionId': merchantTransactionId,
        }))['paymentStatus'],
      );

  @override
  Future<ShopPaymentStarted> payAgain(String id) async =>
      ShopPaymentStarted.fromJson(await _post('/orders/${_seg(id)}/pay'));

  @override
  Future<ShopOverview> overview() async =>
      ShopOverview.fromJson(await _get('/overview'));

  @override
  Future<List<ShopArea>> areas(String level, {String? parentId}) async =>
      rowsOf(
        (await _get('/areas', {
          'level': level,
          if (parentId != null && parentId.isNotEmpty) 'parentId': parentId,
        }))['items'],
      ).map(ShopArea.fromJson).toList(growable: false);

  @override
  Future<List<ShopArea>> nearestAreas(double lat, double lng) async => rowsOf(
    (await _get('/areas/nearest', {
      'lat': lat.toStringAsFixed(6),
      'lng': lng.toStringAsFixed(6),
    }))['items'],
  ).map(ShopArea.fromJson).toList(growable: false);

  @override
  Future<List<ShopAddress>> addresses() async =>
      rowsOf((await _get('/addresses'))['items'])
          .map(ShopAddress.fromJson)
          .toList(growable: false);

  @override
  Future<ShopAddress> saveAddress({
    String? id,
    required String recipientName,
    required String phone,
    required String areaText,
    required String addressLine,
    String? label,
    String? landmark,
    String? divisionId,
    String? districtId,
    String? upazilaId,
    String? unionId,
    bool isDefault = false,
  }) async {
    final body = <String, dynamic>{
      'recipientName': recipientName,
      'phone': phone,
      'areaText': areaText,
      'addressLine': addressLine,
      'isDefault': isDefault,
      'label': ?label,
      'landmark': ?landmark,
      'divisionId': ?divisionId,
      'districtId': ?districtId,
      'upazilaId': ?upazilaId,
      'unionId': ?unionId,
    };
    final reply = id == null
        ? await _post('/addresses', body)
        : await _put('/addresses/${_seg(id)}', body);
    return ShopAddress.fromJson(jsonOf(reply['data']) ?? reply);
  }

  @override
  Future<ShopAddress> saveAddressAt({
    String? id,
    required String recipientName,
    required String phone,
    required String divisionId,
    required String districtId,
    String? upazilaId,
    String? cityCorporation,
    String? wardNo,
    required String areaText,
    required String addressLine,
    bool isDefault = false,
    double? latitude,
    double? longitude,
    double? accuracyM,
    DateTime? locationTakenAt,
  }) async {
    final body = <String, dynamic>{
      'recipientName': recipientName,
      'phone': phone,
      'divisionId': divisionId,
      'districtId': districtId,
      'upazilaId': ?upazilaId,
      'cityCorporation': ?cityCorporation,
      'wardNo': ?wardNo,
      'areaText': areaText,
      'addressLine': addressLine,
      'isDefault': isDefault,
      'latitude': ?latitude,
      'longitude': ?longitude,
      'accuracyM': ?accuracyM,
      if (locationTakenAt != null)
        'locationTakenAt': locationTakenAt.toUtc().toIso8601String(),
    };
    final reply = id == null
        ? await _post('/addresses', body)
        : await _put('/addresses/${_seg(id)}', body);
    return ShopAddress.fromJson(jsonOf(reply['data']) ?? reply);
  }

  @override
  Future<void> deleteAddress(String id) async {
    await _delete('/addresses/${_seg(id)}');
  }

  @override
  Future<void> makeAddressDefault(String id) async {
    await _post('/addresses/${_seg(id)}/default');
  }

  @override
  Future<List<ShopSavedItem>> wishlist() async =>
      rowsOf((await _get('/wishlist'))['items'])
          .map(ShopSavedItem.fromJson)
          .toList(growable: false);

  @override
  Future<void> addWishlist(String kind, String variantId) async {
    await _post('/wishlist', {'kind': kind, 'variantId': variantId});
  }

  @override
  Future<void> removeWishlist(String kind, String variantId) async {
    await _delete('/wishlist', {'kind': kind, 'variantId': variantId});
  }

  @override
  Future<void> addStockAlert(String kind, String variantId) async {
    await _post('/stock-alerts', {'kind': kind, 'variantId': variantId});
  }

  @override
  Future<void> removeStockAlert(String kind, String variantId) async {
    await _delete('/stock-alerts', {'kind': kind, 'variantId': variantId});
  }

  @override
  Future<ShopCouponList> coupons(double subtotalBdt) async =>
      ShopCouponList.fromJson(
        await _get('/coupons', {'subtotal': subtotalBdt.toStringAsFixed(0)}),
      );

  @override
  Future<ShopCouponUse> checkCoupon(String code, double subtotalBdt) async =>
      ShopCouponUse.fromJson(
        await _post('/coupons/check', {'code': code, 'subtotal': subtotalBdt}),
      );

  @override
  Future<List<ShopPrescription>> prescriptions() async =>
      rowsOf((await _get('/prescriptions'))['items'])
          .map(ShopPrescription.fromJson)
          .toList(growable: false);

  @override
  Future<void> writeReview({
    required String orderItemId,
    required int rating,
    String? body,
    List<String> photoUrls = const [],
  }) async {
    await _post('/reviews', {
      'orderItemId': orderItemId,
      'rating': rating,
      'body': ?body,
      if (photoUrls.isNotEmpty) 'photoUrls': photoUrls,
    });
  }

  @override
  Future<List<ShopReturnView>> returns() async =>
      rowsOf((await _get('/returns'))['items'])
          .map(ShopReturnView.fromJson)
          .toList(growable: false);

  @override
  Future<void> createReturn({
    required String orderItemId,
    required String reason,
    String? note,
    String? photoUrl,
  }) async {
    await _post('/returns', {
      'orderItemId': orderItemId,
      'reason': reason,
      'note': ?note,
      'photoUrl': ?photoUrl,
    });
  }

  static String _seg(String value) => Uri.encodeComponent(value);
}
