/// The shapes the shop API really sends. Written against
/// `reports/agent-work/home-shop-2026-12-23/api-samples.json`, which is one live response per
/// route, not against the design.
///
/// Every reader below is total: a missing or wrongly typed field becomes a named fallback, never
/// a thrown cast. A screen must render the rest of the row rather than crash on one bad field.
library;

typedef Json = Map<String, dynamic>;

const String shopMissingName = 'নাম পাওয়া যায়নি';

Json? jsonOf(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

List<Json> rowsOf(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false)
    : const [];

String strOf(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value == null) return fallback;
  return value.toString();
}

String? strOrNull(Object? value) {
  final text = strOf(value).trim();
  return text.isEmpty ? null : text;
}

double numOf(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

double? numOrNull(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int intOf(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : int.tryParse(strOf(value)) ?? fallback;

bool boolOf(Object? value, [bool fallback = false]) => value is bool
    ? value
    : value == 'true'
    ? true
    : value == 'false'
    ? false
    : fallback;

List<String> stringsOf(Object? value) => value is List
    ? value.map(strOf).where((s) => s.isNotEmpty).toList()
    : const [];

/// PRODUCT or MEDICINE, as the API spells it.
String kindOf(Object? value) =>
    strOf(value) == 'MEDICINE' ? 'MEDICINE' : 'PRODUCT';

/// Our price, or `null` when we do not sell the row yet. Never 0 for a missing price.
double? priceOrNull(Object? value) {
  final parsed = numOrNull(value);
  return parsed == null || parsed <= 0 ? null : parsed;
}

const String shopAvailabilityAvailable = 'AVAILABLE';
const String shopAvailabilityOutOfStock = 'OUT_OF_STOCK';
const String shopAvailabilityNotForSale = 'NOT_FOR_SALE';

/// The three states the card draws. An older server that sends no `availability` still lands on one.
String availabilityOf(Object? value, double? priceBdt, String stock) {
  final raw = strOf(value).toUpperCase();
  if (raw == shopAvailabilityAvailable ||
      raw == shopAvailabilityOutOfStock ||
      raw == shopAvailabilityNotForSale) {
    return raw;
  }
  if (priceBdt == null) return shopAvailabilityNotForSale;
  return stock == 'IN_STOCK' || stock == 'LIMITED'
      ? shopAvailabilityAvailable
      : shopAvailabilityOutOfStock;
}

// ---------------------------------------------------------------------------
// Catalogue
// ---------------------------------------------------------------------------

class ShopSubDepartment {
  const ShopSubDepartment({
    required this.key,
    required this.nameBn,
    required this.nameEn,
    required this.count,
  });

  final String key;
  final String nameBn;
  final String nameEn;
  final int count;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  factory ShopSubDepartment.fromJson(Json json) => ShopSubDepartment(
    key: strOf(json['key']),
    nameBn: strOf(json['nameBn']),
    nameEn: strOf(json['nameEn']),
    count: intOf(json['count']),
  );
}

class ShopDepartment {
  const ShopDepartment({
    required this.key,
    required this.nameBn,
    required this.nameEn,
    required this.drawing,
    required this.count,
    required this.subs,
  });

  final String key;
  final String nameBn;
  final String nameEn;
  final String drawing;
  final int count;
  final List<ShopSubDepartment> subs;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  /// The drawing that ships with the app; a department whose file is missing falls back to a
  /// role icon in the widget, never to a broken image.
  String get asset => 'assets/images/shop/departments/$drawing';

  factory ShopDepartment.fromJson(Json json) => ShopDepartment(
    key: strOf(json['key']),
    nameBn: strOf(json['nameBn']),
    nameEn: strOf(json['nameEn']),
    drawing: strOf(json['drawing']),
    count: intOf(json['count']),
    subs: rowsOf(json['subs'])
        .map(ShopSubDepartment.fromJson)
        .toList(growable: false),
  );
}

class ShopRating {
  const ShopRating({required this.average, required this.count});

  final double average;
  final int count;

  bool get shown => count > 0;

  factory ShopRating.fromJson(Json json) =>
      ShopRating(average: numOf(json['average']), count: intOf(json['count']));
}

/// One row in a list, a shelf or a related strip. `id` is the catalogue id; `variantId` is the
/// buyable row the cart takes.
class ShopItem {
  const ShopItem({
    required this.kind,
    required this.id,
    required this.variantId,
    required this.name,
    required this.brand,
    required this.pack,
    required this.priceBdt,
    required this.priceFromBdt,
    required this.variantCount,
    required this.availability,
    required this.photo,
    required this.stock,
    required this.needsPrescription,
    required this.rating,
  });

  final String kind;
  final String id;
  final String variantId;
  final String name;
  final String? brand;
  final String? pack;

  /// Our price. `null` means we do not sell it yet: it is shown, never orderable.
  final double? priceBdt;

  /// Set when several variants carry different prices, so the card can say "৳ ১২০ থেকে".
  final double? priceFromBdt;
  final int variantCount;

  /// AVAILABLE | OUT_OF_STOCK | NOT_FOR_SALE
  final String availability;
  final String? photo;
  final String stock;
  final bool needsPrescription;
  final ShopRating? rating;

  /// Buyable now: our price and stock.
  bool get available => availability == shopAvailabilityAvailable;

  factory ShopItem.fromJson(Json json) => ShopItem(
    kind: kindOf(json['kind']),
    id: strOf(json['id']),
    variantId: strOf(json['variantId']),
    name: strOrNull(json['name']) ?? shopMissingName,
    brand: strOrNull(json['brand']),
    pack: strOrNull(json['pack']),
    priceBdt: priceOrNull(json['priceBdt']),
    priceFromBdt: priceOrNull(json['priceFromBdt']),
    variantCount: intOf(json['variantCount'], 0),
    availability: availabilityOf(
      json['availability'],
      priceOrNull(json['priceBdt']),
      strOf(json['stock'], 'UNKNOWN'),
    ),
    photo: strOrNull(json['photo']),
    stock: strOf(json['stock'], 'UNKNOWN'),
    needsPrescription: boolOf(json['needsPrescription']),
    rating: jsonOf(json['rating']) == null
        ? null
        : ShopRating.fromJson(jsonOf(json['rating'])!),
  );

  ShopItem withRating(ShopRating? value) => ShopItem(
    kind: kind,
    id: id,
    variantId: variantId,
    name: name,
    brand: brand,
    pack: pack,
    priceBdt: priceBdt,
    priceFromBdt: priceFromBdt,
    variantCount: variantCount,
    availability: availability,
    photo: photo,
    stock: stock,
    needsPrescription: needsPrescription,
    rating: value,
  );
}

class ShopFilterCount {
  const ShopFilterCount({required this.key, required this.count});

  final String key;
  final int count;

  factory ShopFilterCount.fromJson(Json json) =>
      ShopFilterCount(key: strOf(json['key']), count: intOf(json['count']));
}

class ShopPriceRange {
  const ShopPriceRange({required this.min, required this.max});

  final double min;
  final double max;

  factory ShopPriceRange.fromJson(Json json) =>
      ShopPriceRange(min: numOf(json['min']), max: numOf(json['max'], 0));
}

class ShopPage {
  const ShopPage({
    required this.items,
    required this.total,
    required this.page,
    required this.hasMore,
  });

  final List<ShopItem> items;
  final int total;
  final int page;
  final bool hasMore;

  factory ShopPage.fromJson(Json json) => ShopPage(
    items: rowsOf(json['items']).map(ShopItem.fromJson).toList(growable: false),
    total: intOf(json['total']),
    page: intOf(json['page'], 1),
    hasMore: boolOf(json['hasMore']),
  );
}

class ShopFilters {
  const ShopFilters({
    required this.animals,
    required this.brands,
    required this.subs,
    required this.priceRange,
    required this.total,
  });

  final List<ShopFilterCount> animals;
  final List<String> brands;
  final List<ShopSubDepartment> subs;
  final ShopPriceRange? priceRange;
  final int total;

  factory ShopFilters.fromJson(Json json) => ShopFilters(
    animals: rowsOf(json['animals'])
        .map(ShopFilterCount.fromJson)
        .toList(growable: false),
    brands: stringsOf(json['brands']),
    subs: rowsOf(json['subs'])
        .map(ShopSubDepartment.fromJson)
        .toList(growable: false),
    priceRange: jsonOf(json['priceRange']) == null
        ? null
        : ShopPriceRange.fromJson(jsonOf(json['priceRange'])!),
    total: intOf(json['total']),
  );
}

class ShopVariant {
  const ShopVariant({
    required this.id,
    required this.name,
    required this.pack,
    required this.priceBdt,
    required this.stock,
    required this.available,
    required this.availability,
  });

  final String id;
  final String name;
  final String? pack;

  /// `null` when this pack has no price of ours: it can be seen, never bought.
  final double? priceBdt;
  final String stock;
  final bool available;
  final String availability;

  bool get purchasable => availability == shopAvailabilityAvailable;

  factory ShopVariant.fromJson(Json json) => ShopVariant(
    id: strOf(json['id']),
    name: strOf(json['name']),
    pack: strOrNull(json['pack']),
    priceBdt: priceOrNull(json['priceBdt']),
    stock: strOf(json['stock'], 'UNKNOWN'),
    available: boolOf(json['available']),
    availability: availabilityOf(
      json['availability'],
      priceOrNull(json['priceBdt']),
      strOf(json['stock'], 'UNKNOWN'),
    ),
  );
}

class ShopComparisonRow {
  const ShopComparisonRow({
    required this.siteName,
    required this.priceBdt,
    required this.lastSeenAt,
    required this.differenceBdt,
  });

  final String siteName;
  final double priceBdt;
  final DateTime? lastSeenAt;

  /// Positive when that site is dearer than us, negative when it is cheaper.
  final double differenceBdt;

  factory ShopComparisonRow.fromJson(Json json) => ShopComparisonRow(
    siteName: strOf(json['siteName']),
    priceBdt: numOf(json['priceBdt']),
    lastSeenAt: DateTime.tryParse(strOf(json['lastSeenAt']))?.toLocal(),
    differenceBdt: numOf(json['differenceBdt']),
  );
}

class ShopComparison {
  const ShopComparison({
    required this.variantId,
    required this.rows,
    required this.oursIsCheapest,
  });

  final String variantId;
  final List<ShopComparisonRow> rows;
  final bool oursIsCheapest;

  factory ShopComparison.fromJson(Json json) => ShopComparison(
    variantId: strOf(json['variantId']),
    rows: rowsOf(json['rows'])
        .map(ShopComparisonRow.fromJson)
        .toList(growable: false),
    oursIsCheapest: boolOf(json['oursIsCheapest']),
  );
}

class ShopFact {
  const ShopFact({
    required this.labelBn,
    required this.labelEn,
    required this.value,
  });

  final String labelBn;
  final String labelEn;
  final String value;

  String label(bool bengali) => bengali ? labelBn : labelEn;

  factory ShopFact.fromJson(Json json) => ShopFact(
    labelBn: strOf(json['labelBn']),
    labelEn: strOf(json['labelEn']),
    value: strOf(json['value']),
  );
}

class ShopDepartmentRef {
  const ShopDepartmentRef({
    required this.key,
    required this.nameBn,
    required this.nameEn,
  });

  final String key;
  final String nameBn;
  final String nameEn;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  factory ShopDepartmentRef.fromJson(Json json) => ShopDepartmentRef(
    key: strOf(json['key']),
    nameBn: strOf(json['nameBn']),
    nameEn: strOf(json['nameEn']),
  );
}

class ShopReviewSummary {
  const ShopReviewSummary({
    required this.average,
    required this.count,
    required this.distribution,
  });

  final double average;
  final int count;

  /// Star to how many. Only the stars that were actually given appear here.
  final Map<int, int> distribution;

  factory ShopReviewSummary.fromJson(Json json) {
    final dist = jsonOf(json['distribution']) ?? const <String, dynamic>{};
    return ShopReviewSummary(
      average: numOf(json['average']),
      count: intOf(json['count']),
      distribution: {
        for (final entry in dist.entries)
          if (int.tryParse(entry.key) != null)
            int.parse(entry.key): intOf(entry.value),
      },
    );
  }
}

class ShopQuestionView {
  const ShopQuestionView({
    required this.id,
    required this.question,
    required this.answer,
    required this.answeredAt,
    required this.askedAt,
  });

  final String id;
  final String question;
  final String? answer;
  final DateTime? answeredAt;
  final DateTime? askedAt;

  bool get answered => answer != null;

  factory ShopQuestionView.fromJson(Json json) => ShopQuestionView(
    id: strOf(json['id']),
    question: strOf(json['question']),
    answer: strOrNull(json['answer']),
    answeredAt: DateTime.tryParse(strOf(json['answeredAt']))?.toLocal(),
    askedAt: DateTime.tryParse(strOf(json['askedAt']))?.toLocal(),
  );
}

class ShopProduct {
  const ShopProduct({
    required this.kind,
    required this.id,
    required this.name,
    required this.brand,
    required this.photos,
    required this.description,
    required this.department,
    required this.variants,
    required this.needsPrescription,
    required this.facts,
    required this.comparison,
    required this.deliveryFeeBdt,
    required this.freeDeliveryOverBdt,
    required this.reviews,
    required this.questions,
    required this.related,
    required this.wishlistedVariantId,
    required this.alertVariantId,
  });

  final String kind;
  final String id;
  final String name;
  final String? brand;
  final List<String> photos;
  final String? description;
  final ShopDepartmentRef? department;
  final List<ShopVariant> variants;
  final bool needsPrescription;
  final List<ShopFact> facts;
  final ShopComparison? comparison;
  final double? deliveryFeeBdt;
  final double? freeDeliveryOverBdt;
  final ShopReviewSummary reviews;
  final List<ShopQuestionView> questions;
  final List<ShopItem> related;
  final String? wishlistedVariantId;
  final String? alertVariantId;

  bool get hasChooser => variants.length > 1;

  factory ShopProduct.fromJson(Json json) {
    final delivery = jsonOf(json['delivery']);
    return ShopProduct(
      kind: kindOf(json['kind']),
      id: strOf(json['id']),
      name: strOrNull(json['name']) ?? shopMissingName,
      brand: strOrNull(json['brand']),
      photos: stringsOf(json['photos']),
      description: strOrNull(json['description']),
      department: jsonOf(json['department']) == null
          ? null
          : ShopDepartmentRef.fromJson(jsonOf(json['department'])!),
      variants: rowsOf(json['variants'])
          .map(ShopVariant.fromJson)
          .toList(growable: false),
      needsPrescription: boolOf(json['needsPrescription']),
      facts: rowsOf(json['facts'])
          .map(ShopFact.fromJson)
          .toList(growable: false),
      comparison: jsonOf(json['comparison']) == null
          ? null
          : ShopComparison.fromJson(jsonOf(json['comparison'])!),
      deliveryFeeBdt: numOrNull(delivery?['feeBdt']),
      freeDeliveryOverBdt: numOrNull(delivery?['freeOverBdt']),
      reviews: ShopReviewSummary.fromJson(
        jsonOf(json['reviews']) ?? const <String, dynamic>{},
      ),
      questions: rowsOf(json['questions'])
          .map(ShopQuestionView.fromJson)
          .toList(growable: false),
      related: rowsOf(json['related'])
          .map(ShopItem.fromJson)
          .toList(growable: false),
      wishlistedVariantId: strOrNull(json['wishlistedVariantId']),
      alertVariantId: strOrNull(json['alertVariantId']),
    );
  }
}

class ShopReview {
  const ShopReview({
    required this.id,
    required this.rating,
    required this.body,
    required this.photos,
    required this.createdAt,
  });

  final String id;
  final int rating;
  final String? body;
  final List<String> photos;
  final DateTime? createdAt;

  factory ShopReview.fromJson(Json json) => ShopReview(
    id: strOf(json['id']),
    rating: intOf(json['rating']),
    body: strOrNull(json['body']),
    photos: stringsOf(json['photos']),
    createdAt: DateTime.tryParse(strOf(json['createdAt']))?.toLocal(),
  );
}

class ShopSearchResult {
  const ShopSearchResult({
    required this.query,
    required this.departments,
    required this.products,
  });

  final String query;
  final List<ShopDepartment> departments;
  final List<ShopItem> products;

  factory ShopSearchResult.fromJson(Json json) => ShopSearchResult(
    query: strOf(json['query']),
    departments: rowsOf(json['departments'])
        .map(ShopDepartment.fromJson)
        .toList(growable: false),
    // `products` is the same page object every list route returns, so the rows are under `items`.
    products: rowsOf(jsonOf(json['products'])?['items'] ?? json['products'])
        .map(ShopItem.fromJson)
        .toList(growable: false),
  );
}

class ShopStockLegendItem {
  const ShopStockLegendItem({
    required this.state,
    required this.textBn,
    required this.buyable,
  });

  final String state;
  final String textBn;
  final bool buyable;

  factory ShopStockLegendItem.fromJson(Json json) => ShopStockLegendItem(
    state: strOf(json['state']),
    textBn: strOf(json['textBn']),
    buyable: boolOf(json['buyable']),
  );
}

// ---------------------------------------------------------------------------
// Cart and orders
// ---------------------------------------------------------------------------

/// One line the phone keeps. The price is never stored on the phone: it comes back in the quote.
class ShopCartLine {
  const ShopCartLine({
    required this.kind,
    required this.variantId,
    required this.quantity,
    this.name,
    this.pack,
    this.photo,
  });

  final String kind;
  final String variantId;
  final int quantity;
  final String? name;
  final String? pack;
  final String? photo;

  Json toJson() => {'kind': kind, 'variantId': variantId, 'quantity': quantity};

  ShopCartLine copyWith({int? quantity}) => ShopCartLine(
    kind: kind,
    variantId: variantId,
    quantity: quantity ?? this.quantity,
    name: name,
    pack: pack,
    photo: photo,
  );

  factory ShopCartLine.fromJson(Json json) => ShopCartLine(
    kind: kindOf(json['kind']),
    variantId: strOf(json['variantId']),
    quantity: intOf(json['quantity'], 1),
    name: strOrNull(json['name']),
    pack: strOrNull(json['pack']),
    photo: strOrNull(json['photo']),
  );
}

class ShopQuoteLine {
  const ShopQuoteLine({
    required this.kind,
    required this.variantId,
    required this.catalogId,
    required this.name,
    required this.pack,
    required this.photo,
    required this.unitPriceBdt,
    required this.quantity,
    required this.lineTotalBdt,
    required this.stock,
    required this.available,
    required this.needsPrescription,
  });

  final String kind;
  final String variantId;
  final String catalogId;
  final String name;
  final String? pack;
  final String? photo;
  final double unitPriceBdt;
  final int quantity;
  final double lineTotalBdt;
  final String stock;
  final bool available;
  final bool needsPrescription;

  factory ShopQuoteLine.fromJson(Json json) => ShopQuoteLine(
    kind: kindOf(json['kind']),
    variantId: strOf(json['variantId']),
    catalogId: strOf(json['catalogId']),
    name: strOrNull(json['name']) ?? shopMissingName,
    pack: strOrNull(json['pack']),
    photo: strOrNull(json['photo']),
    unitPriceBdt: numOf(json['unitPriceBdt']),
    quantity: intOf(json['quantity']),
    lineTotalBdt: numOf(json['lineTotalBdt']),
    stock: strOf(json['stock'], 'UNKNOWN'),
    available: boolOf(json['available']),
    needsPrescription: boolOf(json['needsPrescription']),
  );
}

class ShopBlockedReason {
  const ShopBlockedReason({required this.code, required this.messageBn});

  final String code;
  final String messageBn;

  factory ShopBlockedReason.fromJson(Json json) => ShopBlockedReason(
    code: strOf(json['code']),
    messageBn: strOf(json['messageBn']),
  );
}

class ShopCouponUse {
  const ShopCouponUse({
    required this.code,
    required this.titleBn,
    required this.discountBdt,
  });

  final String code;
  final String titleBn;
  final double discountBdt;

  factory ShopCouponUse.fromJson(Json json) => ShopCouponUse(
    code: strOf(json['code']),
    titleBn: strOf(json['titleBn']),
    discountBdt: numOf(json['discountBdt']),
  );
}

class ShopQuote {
  const ShopQuote({
    required this.lines,
    required this.subtotalBdt,
    required this.discountBdt,
    required this.deliveryBdt,
    required this.totalBdt,
    required this.coupon,
    required this.deliveryFeeBdt,
    required this.freeDeliveryOverBdt,
    required this.freeDeliveryApplied,
    required this.paymentMethods,
    required this.blocked,
  });

  final List<ShopQuoteLine> lines;
  final double subtotalBdt;
  final double discountBdt;
  final double deliveryBdt;
  final double totalBdt;
  final ShopCouponUse? coupon;
  final double? deliveryFeeBdt;
  final double? freeDeliveryOverBdt;
  final bool freeDeliveryApplied;
  final List<String> paymentMethods;
  final List<ShopBlockedReason> blocked;

  bool get canPay =>
      blocked.every((reason) => reason.code == 'PRESCRIPTION_REQUIRED')
      ? false
      : blocked.isEmpty;

  factory ShopQuote.fromJson(Json json) {
    final delivery = jsonOf(json['delivery']) ?? const <String, dynamic>{};
    return ShopQuote(
      lines: rowsOf(json['lines'])
          .map(ShopQuoteLine.fromJson)
          .toList(growable: false),
      subtotalBdt: numOf(json['subtotalBdt']),
      discountBdt: numOf(json['discountBdt']),
      deliveryBdt: numOf(json['deliveryBdt']),
      totalBdt: numOf(json['totalBdt']),
      coupon: jsonOf(json['coupon']) == null
          ? null
          : ShopCouponUse.fromJson(jsonOf(json['coupon'])!),
      deliveryFeeBdt: numOrNull(delivery['feeBdt']),
      freeDeliveryOverBdt: numOrNull(delivery['freeOverBdt']),
      freeDeliveryApplied: boolOf(delivery['freeApplied']),
      paymentMethods: stringsOf(json['paymentMethods']),
      blocked: rowsOf(json['blocked'])
          .map(ShopBlockedReason.fromJson)
          .toList(growable: false),
    );
  }
}

class ShopOrderSummary {
  const ShopOrderSummary({
    required this.id,
    required this.orderNo,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.totalBdt,
    required this.itemCount,
    required this.placedAt,
    required this.firstPhoto,
    required this.firstItemName,
    required this.photos,
    required this.canCancel,
    required this.canReview,
  });

  final String id;
  final String orderNo;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final double totalBdt;
  final int itemCount;
  final DateTime? placedAt;
  final String? firstPhoto;
  final String? firstItemName;
  final List<String> photos;
  final bool canCancel;
  final bool canReview;

  factory ShopOrderSummary.fromJson(Json json) => ShopOrderSummary(
    id: strOf(json['id']),
    orderNo: strOf(json['orderNo']),
    status: strOf(json['status']),
    paymentStatus: strOf(json['paymentStatus']),
    paymentMethod: strOf(json['paymentMethod']),
    totalBdt: numOf(json['totalBdt']),
    itemCount: intOf(json['itemCount']),
    placedAt: DateTime.tryParse(strOf(json['placedAt']))?.toLocal(),
    firstPhoto: strOrNull(json['firstPhoto']),
    firstItemName: strOrNull(json['firstItemName']),
    photos: json['photos'] is List
        ? (json['photos'] as List)
              .map((url) => strOf(url))
              .where((url) => url.isNotEmpty)
              .toList(growable: false)
        : const <String>[],
    canCancel: boolOf(json['canCancel']),
    canReview: boolOf(json['canReview']),
  );
}

class ShopOrderItem {
  const ShopOrderItem({
    required this.id,
    required this.kind,
    required this.catalogId,
    required this.name,
    required this.pack,
    required this.photo,
    required this.unitPriceBdt,
    required this.quantity,
    required this.lineTotalBdt,
    required this.reviewed,
    required this.returnStatus,
  });

  final String id;
  final String kind;
  final String catalogId;
  final String name;
  final String? pack;
  final String? photo;
  final double unitPriceBdt;
  final int quantity;
  final double lineTotalBdt;
  final bool reviewed;
  final String? returnStatus;

  factory ShopOrderItem.fromJson(Json json) => ShopOrderItem(
    id: strOf(json['id']),
    kind: kindOf(json['kind']),
    catalogId: strOf(json['catalogId']),
    name: strOrNull(json['name']) ?? shopMissingName,
    pack: strOrNull(json['pack']),
    photo: strOrNull(json['photo']),
    unitPriceBdt: numOf(json['unitPriceBdt']),
    quantity: intOf(json['quantity']),
    lineTotalBdt: numOf(json['lineTotalBdt']),
    reviewed: boolOf(json['reviewed']),
    returnStatus: strOrNull(json['returnStatus']),
  );
}

/// One attempt at an online payment. The phone needs the merchant id only to ask the server to
/// verify; the amount and the status are what the customer reads.
class ShopPayment {
  const ShopPayment({
    required this.merchantTransactionId,
    required this.status,
    required this.amountBdt,
    required this.createdAt,
  });

  final String merchantTransactionId;
  final String status;
  final double amountBdt;
  final DateTime? createdAt;

  bool get pending => status == 'INITIATED';

  factory ShopPayment.fromJson(Json json) => ShopPayment(
    merchantTransactionId: strOf(json['merchantTransactionId']),
    status: strOf(json['status']),
    amountBdt: numOf(json['amountBdt']),
    createdAt: DateTime.tryParse(strOf(json['createdAt']))?.toLocal(),
  );
}

class ShopOrderEvent {
  const ShopOrderEvent({
    required this.status,
    required this.note,
    required this.at,
  });

  final String status;
  final String? note;
  final DateTime? at;

  factory ShopOrderEvent.fromJson(Json json) => ShopOrderEvent(
    status: strOf(json['status']),
    note: strOrNull(json['note']),
    at: DateTime.tryParse(strOf(json['at']))?.toLocal(),
  );
}

class ShopOrderDetail {
  const ShopOrderDetail({
    required this.id,
    required this.orderNo,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.subtotalBdt,
    required this.discountBdt,
    required this.deliveryBdt,
    required this.totalBdt,
    required this.couponCode,
    required this.placedAt,
    required this.contactName,
    required this.contactPhoneMasked,
    required this.areaText,
    required this.addressLine,
    required this.landmark,
    required this.note,
    required this.cancelReason,
    required this.canCancel,
    required this.items,
    required this.history,
    required this.payments,
  });

  final String id;
  final String orderNo;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final double subtotalBdt;
  final double discountBdt;
  final double deliveryBdt;
  final double totalBdt;
  final String? couponCode;
  final DateTime? placedAt;
  final String contactName;
  final String contactPhoneMasked;
  final String areaText;
  final String addressLine;
  final String? landmark;
  final String? note;
  final String? cancelReason;
  final bool canCancel;
  final List<ShopOrderItem> items;
  final List<ShopOrderEvent> history;
  final List<ShopPayment> payments;

  /// The attempt the phone can verify, if one is still open.
  ShopPayment? get pendingPayment {
    for (final payment in payments) {
      if (payment.pending) return payment;
    }
    return null;
  }

  /// An online order that was never paid still offers a way to pay or to cancel.
  bool get canPayNow =>
      paymentMethod == 'ONLINE' && paymentStatus != 'PAID' && canCancel;

  factory ShopOrderDetail.fromJson(Json json) => ShopOrderDetail(
    id: strOf(json['id']),
    orderNo: strOf(json['orderNo']),
    status: strOf(json['status']),
    paymentStatus: strOf(json['paymentStatus']),
    paymentMethod: strOf(json['paymentMethod']),
    subtotalBdt: numOf(json['subtotalBdt']),
    discountBdt: numOf(json['discountBdt']),
    deliveryBdt: numOf(json['deliveryBdt']),
    totalBdt: numOf(json['totalBdt']),
    couponCode: strOrNull(json['couponCode']),
    placedAt: DateTime.tryParse(strOf(json['placedAt']))?.toLocal(),
    contactName: strOf(json['contactName']),
    contactPhoneMasked: strOf(json['contactPhoneMasked']),
    areaText: strOf(json['areaText']),
    addressLine: strOf(json['addressLine']),
    landmark: strOrNull(json['landmark']),
    note: strOrNull(json['note']),
    cancelReason: strOrNull(json['cancelReason']),
    canCancel: boolOf(json['canCancel']),
    items: rowsOf(json['items'])
        .map(ShopOrderItem.fromJson)
        .toList(growable: false),
    history: rowsOf(json['history'])
        .map(ShopOrderEvent.fromJson)
        .toList(growable: false),
    payments: rowsOf(json['payments'])
        .map(ShopPayment.fromJson)
        .toList(growable: false),
  );
}

class ShopOrderPage {
  const ShopOrderPage({
    required this.items,
    required this.page,
    required this.hasMore,
    required this.activeCount,
  });

  final List<ShopOrderSummary> items;
  final int page;
  final bool hasMore;
  final int activeCount;

  factory ShopOrderPage.fromJson(Json json) => ShopOrderPage(
    items: rowsOf(json['items'])
        .map(ShopOrderSummary.fromJson)
        .toList(growable: false),
    page: intOf(json['page'], 1),
    hasMore: boolOf(json['hasMore']),
    activeCount: intOf(json['activeCount']),
  );
}

class ShopReorderResult {
  const ShopReorderResult({required this.lines, required this.gone});

  final List<ShopCartLine> lines;
  final List<ShopBlockedReason> gone;

  factory ShopReorderResult.fromJson(Json json) => ShopReorderResult(
    lines: rowsOf(json['lines'])
        .map(ShopCartLine.fromJson)
        .toList(growable: false),
    gone: rowsOf(json['gone'])
        .map(
          (row) => ShopBlockedReason(
            code: strOf(row['name']),
            messageBn: strOf(row['reasonBn']),
          ),
        )
        .toList(growable: false),
  );
}

// ---------------------------------------------------------------------------
// Account
// ---------------------------------------------------------------------------

class ShopOverview {
  const ShopOverview({
    required this.activeOrders,
    required this.finishedOrders,
    required this.wishlist,
    required this.coupons,
    required this.returns,
    required this.addresses,
    required this.walletBdt,
    required this.deliveryFeeBdt,
  });

  final int activeOrders;
  final int finishedOrders;
  final int wishlist;
  final int coupons;
  final int returns;
  final int addresses;
  final double walletBdt;
  final double? deliveryFeeBdt;

  factory ShopOverview.fromJson(Json json) => ShopOverview(
    activeOrders: intOf(json['activeOrders']),
    finishedOrders: intOf(json['finishedOrders']),
    wishlist: intOf(json['wishlist']),
    coupons: intOf(json['coupons']),
    returns: intOf(json['returns']),
    addresses: intOf(json['addresses']),
    walletBdt: numOf(json['walletBdt']),
    deliveryFeeBdt: numOrNull(json['deliveryFeeBdt']),
  );
}

class ShopArea {
  const ShopArea({
    required this.id,
    required this.nameBn,
    required this.nameEn,
  });

  final String id;
  final String nameBn;
  final String nameEn;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  factory ShopArea.fromJson(Json json) => ShopArea(
    id: strOf(json['id']),
    nameBn: strOf(json['nameBn']),
    nameEn: strOf(json['nameEn']),
  );
}

class ShopAddress {
  const ShopAddress({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phoneMasked,
    required this.divisionId,
    required this.districtId,
    required this.upazilaId,
    required this.unionId,
    required this.cityCorporation,
    required this.wardNo,
    required this.areaText,
    required this.addressLine,
    required this.landmark,
    required this.line,
    required this.latitude,
    required this.longitude,
    required this.isDefault,
  });

  final String id;
  final String? label;
  final String recipientName;
  final String phoneMasked;
  final String? divisionId;
  final String? districtId;
  final String? upazilaId;
  final String? unionId;

  /// `dhaka-north` or `dhaka-south` when the address is inside a city corporation.
  final String? cityCorporation;
  final String? wardNo;
  final String areaText;
  final String addressLine;
  final String? landmark;

  /// Built on the server from the area names: "মিরপুর ২, ওয়ার্ড ৭, ঢাকা উত্তর সিটি, ঢাকা".
  final String line;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  /// The server's line when it sent one, else the best the app can build.
  String get fullLine => line.trim().isNotEmpty
      ? line
      : [
          addressLine,
          areaText,
          landmark,
        ].where((part) => part != null && part.trim().isNotEmpty).join(', ');

  ShopAddress copyWith({bool? isDefault}) => ShopAddress(
    id: id,
    label: label,
    recipientName: recipientName,
    phoneMasked: phoneMasked,
    divisionId: divisionId,
    districtId: districtId,
    upazilaId: upazilaId,
    unionId: unionId,
    cityCorporation: cityCorporation,
    wardNo: wardNo,
    areaText: areaText,
    addressLine: addressLine,
    landmark: landmark,
    line: line,
    latitude: latitude,
    longitude: longitude,
    isDefault: isDefault ?? this.isDefault,
  );

  factory ShopAddress.fromJson(Json json) => ShopAddress(
    id: strOf(json['id']),
    label: strOrNull(json['label']),
    recipientName: strOf(json['recipientName']),
    phoneMasked: strOf(json['phoneMasked']),
    divisionId: strOrNull(json['divisionId']),
    districtId: strOrNull(json['districtId']),
    upazilaId: strOrNull(json['upazilaId']),
    unionId: strOrNull(json['unionId']),
    cityCorporation: strOrNull(json['cityCorporation']),
    wardNo: strOrNull(json['wardNo']),
    areaText: strOf(json['areaText']),
    addressLine: strOf(json['addressLine']),
    landmark: strOrNull(json['landmark']),
    line: strOf(json['line']),
    latitude: numOrNull(json['latitude']),
    longitude: numOrNull(json['longitude']),
    isDefault: boolOf(json['isDefault']),
  );
}

/// One of the eight animal tiles. Always eight, whatever the catalogue holds.
class ShopAnimal {
  const ShopAnimal({
    required this.key,
    required this.nameBn,
    required this.nameEn,
  });

  final String key;
  final String nameBn;
  final String nameEn;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  /// The shipped photo for this animal; the widget falls back to a quiet placeholder if the file
  /// is missing, never to a broken image.
  String get asset {
    const files = {
      'cattle': 'category_cow_photo.webp',
      'goat': 'category_goat_photo.webp',
      'chicken': 'category_chicken_photo.webp',
      'duck': 'category_duck_photo.webp',
      'cat': 'category_cat_photo.webp',
      'dog': 'category_dog_photo.webp',
      'rabbit': 'category_rabbit_photo.webp',
      'other': 'category_other_pet_photo.webp',
    };
    return 'assets/images/animals/${files[key] ?? files['other']}';
  }

  factory ShopAnimal.fromJson(Json json) => ShopAnimal(
    key: strOf(json['key']),
    nameBn: strOf(json['nameBn']),
    nameEn: strOf(json['nameEn']),
  );
}

class ShopSavedItem {
  const ShopSavedItem({
    required this.id,
    required this.kind,
    required this.catalogId,
    required this.variantId,
    required this.name,
    required this.pack,
    required this.photo,
    required this.priceNowBdt,
    required this.priceWhenSavedBdt,
    required this.priceDropped,
    required this.stock,
    required this.available,
    required this.availability,
    required this.alertOn,
    required this.needsPrescription,
  });

  final String id;
  final String kind;
  final String catalogId;
  final String variantId;
  final String name;
  final String? pack;
  final String? photo;

  /// `null` when the item lost its price of ours: still listed, never orderable.
  final double? priceNowBdt;
  final double? priceWhenSavedBdt;
  final bool priceDropped;
  final String stock;
  final bool available;
  final String availability;
  final bool alertOn;
  final bool needsPrescription;

  /// How much cheaper it is now than when it was saved. Zero when nothing changed.
  double get dropBdt =>
      priceDropped && priceNowBdt != null && priceWhenSavedBdt != null
      ? (priceWhenSavedBdt! - priceNowBdt!).clamp(0, 1e9)
      : 0;

  factory ShopSavedItem.fromJson(Json json) => ShopSavedItem(
    id: strOf(json['id']),
    kind: kindOf(json['kind']),
    catalogId: strOf(json['catalogId']),
    variantId: strOf(json['variantId']),
    name: strOrNull(json['name']) ?? shopMissingName,
    pack: strOrNull(json['pack']),
    photo: strOrNull(json['photo']),
    priceNowBdt: priceOrNull(json['priceNowBdt']),
    priceWhenSavedBdt: priceOrNull(json['priceWhenSavedBdt']),
    priceDropped: boolOf(json['priceDropped']),
    stock: strOf(json['stock'], 'UNKNOWN'),
    available: boolOf(json['available']),
    availability: availabilityOf(
      json['availability'],
      priceOrNull(json['priceNowBdt']),
      strOf(json['stock'], 'UNKNOWN'),
    ),
    alertOn: boolOf(json['alertOn']),
    needsPrescription: boolOf(json['needsPrescription']),
  );
}

class ShopCoupon {
  const ShopCoupon({
    required this.code,
    required this.titleBn,
    required this.titleEn,
    required this.kind,
    required this.value,
    required this.minSubtotalBdt,
    required this.maxDiscountBdt,
    required this.endsAt,
    required this.usable,
    required this.unusableReasonBn,
  });

  final String code;
  final String titleBn;
  final String titleEn;
  final String kind;
  final double value;
  final double minSubtotalBdt;
  final double? maxDiscountBdt;
  final DateTime? endsAt;
  final bool usable;
  final String? unusableReasonBn;

  String title(bool bengali) => bengali ? titleBn : titleEn;

  factory ShopCoupon.fromJson(Json json) => ShopCoupon(
    code: strOf(json['code']),
    titleBn: strOf(json['titleBn']),
    titleEn: strOf(json['titleEn']),
    kind: strOf(json['kind']),
    value: numOf(json['value']),
    minSubtotalBdt: numOf(json['minSubtotalBdt']),
    maxDiscountBdt: numOrNull(json['maxDiscountBdt']),
    endsAt: DateTime.tryParse(strOf(json['endsAt']))?.toLocal(),
    usable: boolOf(json['usable'], true),
    unusableReasonBn: strOrNull(json['unusableReasonBn']),
  );
}

class ShopCouponList {
  const ShopCouponList({required this.usable, required this.expired});

  final List<ShopCoupon> usable;
  final List<ShopCoupon> expired;

  factory ShopCouponList.fromJson(Json json) => ShopCouponList(
    usable: rowsOf(json['usable'])
        .map(ShopCoupon.fromJson)
        .toList(growable: false),
    expired: rowsOf(json['expired'])
        .map(ShopCoupon.fromJson)
        .toList(growable: false),
  );
}

class ShopPrescriptionMedicine {
  const ShopPrescriptionMedicine({
    required this.prescriptionId,
    required this.name,
    required this.dose,
    required this.frequency,
    required this.durationDays,
    required this.catalogId,
    required this.variantId,
    required this.pack,
    required this.photo,
    required this.priceBdt,
    required this.stock,
    required this.available,
  });

  final String prescriptionId;
  final String name;
  final String? dose;
  final String? frequency;
  final int? durationDays;
  final String? catalogId;
  final String? variantId;
  final String? pack;
  final String? photo;
  final double? priceBdt;
  final String stock;
  final bool available;

  /// A medicine the doctor wrote that has no catalogue row cannot be bought here: the app says
  /// so and offers no substitute.
  bool get buyable => variantId != null && priceBdt != null && available;

  factory ShopPrescriptionMedicine.fromJson(Json json) =>
      ShopPrescriptionMedicine(
        prescriptionId: strOf(json['prescriptionId']),
        name: strOrNull(json['name']) ?? shopMissingName,
        dose: strOrNull(json['dose']),
        frequency: strOrNull(json['frequency']),
        durationDays: json['durationDays'] == null
            ? null
            : intOf(json['durationDays']),
        catalogId: strOrNull(json['catalogId']),
        variantId: strOrNull(json['variantId']),
        pack: strOrNull(json['pack']),
        photo: strOrNull(json['photo']),
        priceBdt: numOrNull(json['priceBdt']),
        stock: strOf(json['stock'], 'UNKNOWN'),
        available: boolOf(json['available']),
      );
}

class ShopPrescription {
  const ShopPrescription({
    required this.id,
    required this.serial,
    required this.doctorName,
    required this.submittedAt,
    required this.medicines,
    required this.unmatchedCount,
  });

  final String id;
  final String? serial;
  final String? doctorName;
  final DateTime? submittedAt;
  final List<ShopPrescriptionMedicine> medicines;
  final int unmatchedCount;

  factory ShopPrescription.fromJson(Json json) => ShopPrescription(
    id: strOf(json['id']),
    serial: strOrNull(json['serial']),
    doctorName: strOrNull(json['doctorName']),
    submittedAt: DateTime.tryParse(strOf(json['submittedAt']))?.toLocal(),
    medicines: rowsOf(json['medicines'])
        .map(ShopPrescriptionMedicine.fromJson)
        .toList(growable: false),
    unmatchedCount: intOf(json['unmatchedCount']),
  );
}

class ShopReturnView {
  const ShopReturnView({
    required this.id,
    required this.orderId,
    required this.orderNo,
    required this.itemName,
    required this.reason,
    required this.note,
    required this.photoUrl,
    required this.status,
    required this.refundBdt,
    required this.decisionNote,
    required this.createdAt,
  });

  final String id;
  final String orderId;
  final String orderNo;
  final String itemName;
  final String reason;
  final String? note;
  final String? photoUrl;
  final String status;
  final double? refundBdt;
  final String? decisionNote;
  final DateTime? createdAt;

  factory ShopReturnView.fromJson(Json json) => ShopReturnView(
    id: strOf(json['id']),
    orderId: strOf(json['orderId']),
    orderNo: strOf(json['orderNo']),
    itemName: strOrNull(json['itemName']) ?? shopMissingName,
    reason: strOf(json['reason']),
    note: strOrNull(json['note']),
    photoUrl: strOrNull(json['photoUrl']),
    status: strOf(json['status']),
    refundBdt: numOrNull(json['refundBdt']),
    decisionNote: strOrNull(json['decisionNote']),
    createdAt: DateTime.tryParse(strOf(json['createdAt']))?.toLocal(),
  );
}

/// S01 in one call: departments, three shelves, the prescription card, the account summary and
/// the delivery rule. Any part may be null and the screen renders the rest.
class ShopHome {
  const ShopHome({
    required this.departments,
    required this.animals,
    required this.shelves,
    required this.prescription,
    required this.overview,
    required this.deliveryFeeBdt,
    required this.freeDeliveryOverBdt,
    required this.paymentMethods,
  });

  final List<ShopDepartment> departments;

  /// The eight animal tiles, always drawn.
  final List<ShopAnimal> animals;
  final List<ShopHomeShelf> shelves;
  final ShopPrescription? prescription;
  final ShopOverview? overview;
  final double? deliveryFeeBdt;
  final double? freeDeliveryOverBdt;
  final List<String> paymentMethods;

  factory ShopHome.fromJson(Json json) {
    final delivery = jsonOf(json['delivery']) ?? const <String, dynamic>{};
    return ShopHome(
      departments: rowsOf(json['departments'])
          .map(ShopDepartment.fromJson)
          .toList(growable: false),
      animals: rowsOf(json['animals'])
          .map(ShopAnimal.fromJson)
          .toList(growable: false),
      shelves: rowsOf(json['shelves'])
          .map(ShopHomeShelf.fromJson)
          .toList(growable: false),
      prescription: jsonOf(json['prescription']) == null
          ? null
          : ShopPrescription.fromJson(jsonOf(json['prescription'])!),
      overview: jsonOf(json['overview']) == null
          ? null
          : ShopOverview.fromJson(jsonOf(json['overview'])!),
      deliveryFeeBdt: numOrNull(delivery['feeBdt']),
      freeDeliveryOverBdt: numOrNull(delivery['freeOverBdt']),
      paymentMethods: stringsOf(json['paymentMethods']),
    );
  }
}

class ShopHomeShelf {
  const ShopHomeShelf({
    required this.key,
    required this.titleBn,
    required this.rows,
  });

  final String key;
  final String titleBn;
  final List<ShopItem> rows;

  factory ShopHomeShelf.fromJson(Json json) => ShopHomeShelf(
    key: strOf(json['key']),
    titleBn: strOf(json['titleBn']),
    rows: rowsOf(json['rows']).map(ShopItem.fromJson).toList(growable: false),
  );
}
