import 'dart:async';

import '../features/auth/auth_api.dart';
import '../features/shop/data/shop_api.dart';
import '../features/shop/models/shop_models.dart';

/// A shop that answers from typed fixtures instead of the backend, so every screen and every state
/// is reachable without a server, an account or a network. Dev only: nothing in `main.dart` imports
/// this file and the release tree never reaches it.
class FixtureShopSource implements ShopSource {
  FixtureShopSource({this.empty = false, this.failure, this.paged = false});

  /// Every list comes back with no rows, so the empty state is what the screen draws.
  final bool empty;

  /// Two pages of rows, so "load more" and the end of the list are reachable.
  final bool paged;

  /// `offline` throws with no status code, `server` with a 500.
  final String? failure;

  Future<void> _wait() =>
      Future<void>.delayed(const Duration(milliseconds: 220));

  void _throwIfFailing() {
    switch (failure) {
      case 'offline':
        // The real ApiClient reports a transport failure in English; screens must not show it.
        throw const ApiException('No internet connection.');
      case 'server':
        throw const ApiException(
          'সার্ভারে কিছু ভুল হয়েছে।',
          statusCode: 500,
          code: 'INTERNAL_ERROR',
        );
    }
  }

  // ---------------------------------------------------------------- catalogue

  @override
  Future<ShopHome> home() async {
    await _wait();
    _throwIfFailing();
    return ShopHome.fromJson({
      'departments': empty ? [] : _departments,
      'shelves': empty
          ? []
          : [
              {'key': 'popular', 'titleBn': 'সবচেয়ে বিক্রি', 'rows': _items},
              {
                'key': 'new',
                'titleBn': 'নতুন এসেছে',
                'rows': _items.reversed.toList(),
              },
            ],
      'prescription': empty ? null : _prescription,
      'overview': _overview,
      'delivery': {'feeBdt': 60, 'freeOverBdt': 1000},
      'paymentMethods': ['COD', 'WALLET', 'ONLINE'],
    });
  }

  @override
  Future<List<ShopDepartment>> departments({String? animal}) async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return ShopHome.fromJson({'departments': _departments, 'shelves': []})
        .departments;
  }

  @override
  Future<ShopDepartment> department(String key) async {
    final rows = await departments();
    return rows.firstWhere((row) => row.key == key, orElse: () => rows.first);
  }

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
  }) async {
    await _wait();
    _throwIfFailing();
    final all = empty ? <Map<String, dynamic>>[] : _items;
    // Paged mode: one row on page 1 and the rest on page 2, so the footer and the end line are real.
    final rows = !paged
        ? all
        : (page <= 1 ? all.take(1).toList() : all.skip(1).toList());
    return ShopPage.fromJson({
      'items': rows,
      'total': all.length,
      'page': paged ? page : 1,
      'hasMore': paged && page <= 1,
      'animals': [
        {'key': 'pet', 'count': 2},
        {'key': 'cattle', 'count': 1},
      ],
      'brands': ['প্রাণি ভেট'],
      'priceRange': {'min': 120, 'max': 420},
    });
  }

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
  }) async {
    await _wait();
    _throwIfFailing();
    return ShopFilters.fromJson({
      'animals': [
        {'key': 'pet', 'count': 2},
        {'key': 'cattle', 'count': 1},
        {'key': 'poultry', 'count': 0},
      ],
      'brands': ['প্রাণি ভেট'],
      'priceRange': {'min': 120, 'max': 420},
      'subs': [
        {
          'key': 'pet-food:dry',
          'nameBn': 'শুকনো খাবার',
          'nameEn': 'Dry food',
          'count': 2,
        },
      ],
      'total': empty ? 0 : _items.length,
    });
  }

  @override
  Future<ShopProduct> product(
    String kind,
    String id, {
    String? variantId,
  }) async {
    await _wait();
    _throwIfFailing();
    return productSync(kind, id);
  }

  /// The same detail without the wait, for a preview that has to hand a product to a page.
  ShopProduct productSync(String kind, String id) => ShopProduct.fromJson(
    kind == 'MEDICINE' ? _medicineDetail : _productDetail,
  );

  @override
  Future<List<ShopReview>> reviews(
    String kind,
    String id, {
    int page = 1,
  }) async {
    await _wait();
    _throwIfFailing();
    if (empty || page > 1) return const [];
    return [
      ShopReview.fromJson({
        'id': 'r1',
        'rating': 5,
        'body': 'প্যাকেট ভালো ছিল, দামও ঠিক।',
        'photos': const [],
        'createdAt': '2026-12-20T09:30:00.000Z',
      }),
    ];
  }

  @override
  Future<List<ShopQuestionView>> questions(String kind, String id) async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return [
      ShopQuestionView.fromJson({
        'id': 'q1',
        'question': 'এই প্যাকেট কতদিন চলবে?',
        'answer': 'একটি গবাদি পশুর জন্য প্রায় এক মাস।',
        'askedAt': '2026-12-19T06:00:00.000Z',
      }),
    ];
  }

  @override
  Future<void> askQuestion(String kind, String id, String question) async {
    await _wait();
    _throwIfFailing();
  }

  @override
  Future<void> reportPrice({
    required String kind,
    required String variantId,
    String? sourceId,
    String? note,
  }) async {
    await _wait();
    _throwIfFailing();
  }

  @override
  Future<ShopSearchResult> search(String query) async {
    await _wait();
    _throwIfFailing();
    return ShopSearchResult.fromJson({
      'query': query,
      'departments': empty ? [] : _departments.take(2).toList(),
      'products': empty ? [] : _items,
    });
  }

  @override
  Future<List<String>> recentSearches() async {
    await _wait();
    return empty ? const [] : const ['ভিটামিন', 'কৃমির ওষুধ'];
  }

  @override
  Future<void> forgetSearch(String term) async => _wait();

  @override
  Future<List<ShopStockLegendItem>> stockLegend() async => const [
    ShopStockLegendItem(state: 'IN_STOCK', textBn: 'মজুদ আছে', buyable: true),
    ShopStockLegendItem(state: 'LIMITED', textBn: 'সীমিত মজুদ', buyable: true),
    ShopStockLegendItem(
      state: 'OUT_OF_STOCK',
      textBn: 'মজুদ নেই',
      buyable: false,
    ),
    ShopStockLegendItem(
      state: 'UNKNOWN',
      textBn: 'অর্ডারের পর নিশ্চিত করা হবে',
      buyable: true,
    ),
  ];

  // -------------------------------------------------------------------- cart

  @override
  Future<ShopQuote> quote(
    List<ShopCartLine> lines, {
    String? couponCode,
  }) async {
    await _wait();
    _throwIfFailing();
    return quoteSync(lines, couponCode: couponCode);
  }

  /// The cart screen reads the same arithmetic as the quote call, so a preview and a real quote
  /// cannot disagree about the delivery threshold.
  ShopQuote quoteSync(List<ShopCartLine> lines, {String? couponCode}) {
    final quoted = [
      for (final line in lines)
        {
          'kind': line.kind,
          'variantId': line.variantId,
          'catalogId': line.kind == 'MEDICINE' ? 'm1' : 'p1',
          'name': line.name ?? 'পণ্য',
          'pack': line.pack,
          'photo': line.photo,
          'unitPriceBdt': line.kind == 'MEDICINE' ? 180 : 420,
          'quantity': line.quantity,
          'lineTotalBdt': (line.kind == 'MEDICINE' ? 180 : 420) * line.quantity,
          'stock': 'IN_STOCK',
          'available': true,
          'needsPrescription': false,
        },
    ];
    final subtotal = quoted.fold<double>(
      0,
      (sum, row) => sum + (row['lineTotalBdt']! as num).toDouble(),
    );
    final free = subtotal >= 1000;
    final coupon = couponCode == null || couponCode.isEmpty
        ? null
        : {'code': couponCode, 'titleBn': '৫০ টাকা ছাড়', 'discountBdt': 50};
    final discount = coupon == null ? 0.0 : 50.0;
    return ShopQuote.fromJson({
      'lines': quoted,
      'subtotalBdt': subtotal,
      'discountBdt': discount,
      'deliveryBdt': free ? 0 : 60,
      'totalBdt': subtotal - discount + (free ? 0 : 60),
      'coupon': coupon,
      'delivery': {'feeBdt': 60, 'freeOverBdt': 1000},
      'freeDeliveryApplied': free,
      'paymentMethods': ['COD', 'WALLET', 'ONLINE'],
      'blocked': const [],
    });
  }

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
  }) async {
    await _wait();
    _throwIfFailing();
    return ShopPlacedOrder.fromJson({
      'orderId': 'o1',
      'orderNo': 'SH-PREVIEW-0001',
      'totalBdt': expectedTotalBdt,
      'paymentMethod': paymentMethod,
      'paymentStatus': 'UNPAID',
      'redirectUrl': null,
      'merchantTransactionId': null,
    });
  }

  // ------------------------------------------------------------------ orders

  @override
  Future<ShopOrderPage> orders({String tab = 'all', int page = 1}) async {
    await _wait();
    _throwIfFailing();
    final rows = empty || page > 1
        ? const <Map<String, dynamic>>[]
        : [if (tab != 'finished') _orderSummary, _finishedOrderSummary];
    return ShopOrderPage.fromJson({
      'items': rows,
      'page': 1,
      'hasMore': false,
      'activeCount': rows == const <Map<String, dynamic>>[] ? 0 : 1,
    });
  }

  @override
  Future<ShopOrderDetail> order(String id) async {
    await _wait();
    _throwIfFailing();
    return ShopOrderDetail.fromJson(_orderDetail);
  }

  @override
  Future<void> cancelOrder(String id, String reason) async {
    await _wait();
    _throwIfFailing();
  }

  @override
  Future<ShopReorderResult> reorder(String id) async {
    await _wait();
    _throwIfFailing();
    return ShopReorderResult.fromJson({
      'lines': [
        {
          'kind': 'PRODUCT',
          'variantId': 'p1-v1',
          'quantity': 1,
          'name': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
          'pack': '১ কেজি',
          'photo': null,
        },
      ],
      'gone': [
        {'code': 'ONE_GONE', 'messageBn': 'একটি পণ্য আর নেই।'},
      ],
    });
  }

  @override
  Future<String> verifyPayment(String id, String merchantTransactionId) async {
    await _wait();
    _throwIfFailing();
    return 'PAID';
  }

  @override
  Future<ShopPaymentStarted> payAgain(String id) async {
    await _wait();
    _throwIfFailing();
    return const ShopPaymentStarted(
      redirectUrl: null,
      merchantTransactionId: 'preview-merchant',
    );
  }

  @override
  Future<ShopOverview> overview() async {
    await _wait();
    _throwIfFailing();
    return ShopOverview.fromJson(_overview);
  }

  // ---------------------------------------------------------------- account

  @override
  Future<List<ShopArea>> areas(String level, {String? parentId}) async {
    await _wait();
    if (empty) return const [];
    // F3/F4: each level answers its own names, so the dependent selects and the Dhaka city rows are
    // reachable in a test without a server.
    final rows = switch (level) {
      'division' => [
        {'id': 'd1', 'nameBn': 'ঢাকা', 'nameEn': 'Dhaka'},
        {'id': 'd2', 'nameBn': 'চট্টগ্রাম', 'nameEn': 'Chattogram'},
      ],
      'district' => [
        {'id': 'k1', 'nameBn': 'ঢাকা', 'nameEn': 'Dhaka'},
        {'id': 'k2', 'nameBn': 'গাজীপুর', 'nameEn': 'Gazipur'},
      ],
      _ => [
        {'id': 'u1', 'nameBn': 'মিরপুর', 'nameEn': 'Mirpur'},
        {'id': 'u2', 'nameBn': 'উত্তরা', 'nameEn': 'Uttara'},
      ],
    };
    return rows.map(ShopArea.fromJson).toList();
  }

  @override
  Future<List<ShopAddress>> addresses() async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return [
      ShopAddress.fromJson({
        'id': 'ad1',
        'label': 'বাড়ি',
        'recipientName': 'প্রিভিউ ব্যবহারকারী',
        'phoneMasked': '01712••••78',
        'areaText': 'মিরপুর, ঢাকা',
        'addressLine': 'বাড়ি ১২, রোড ৫',
        'landmark': 'মসজিদের পাশে',
        'isDefault': true,
      }),
    ];
  }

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
    await _wait();
    _throwIfFailing();
    return ShopAddress.fromJson({
      'id': id ?? 'ad-new',
      'label': label,
      'recipientName': recipientName,
      'phoneMasked': '01712••••78',
      'areaText': areaText,
      'addressLine': addressLine,
      'landmark': landmark,
      'isDefault': isDefault,
    });
  }

  @override
  Future<List<ShopArea>> nearestAreas(double lat, double lng) async => const [];

  /// F2/F4/F7: the form's own write. The fixture keeps the old shape and ignores the extra facts.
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
    await _wait();
    _throwIfFailing();
    return ShopAddress.fromJson({
      'id': id ?? 'ad-new',
      'recipientName': recipientName,
      'phoneMasked': '01712••••78',
      'areaText': areaText,
      'addressLine': addressLine,
      'cityCorporation': cityCorporation,
      'wardNo': wardNo,
      'line': [
        areaText,
        wardNo == null ? null : 'ওয়ার্ড $wardNo',
        addressLine,
      ].whereType<String>().join(', '),
      'latitude': latitude,
      'longitude': longitude,
      'isDefault': isDefault,
    });
  }

  @override
  Future<void> deleteAddress(String id) async => _wait();

  @override
  Future<void> makeAddressDefault(String id) async => _wait();

  @override
  Future<List<ShopSavedItem>> wishlist() async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return [
      ShopSavedItem.fromJson({
        'id': 'w1',
        'kind': 'PRODUCT',
        'catalogId': 'p1',
        'variantId': 'p1-v1',
        'name': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
        'pack': '১ কেজি',
        'photo': null,
        'priceNowBdt': 380,
        'priceWhenSavedBdt': 420,
        'priceDropped': true,
        'stock': 'IN_STOCK',
        'available': true,
        'alertOn': false,
        'needsPrescription': false,
      }),
      ShopSavedItem.fromJson({
        'id': 'w2',
        'kind': 'MEDICINE',
        'catalogId': 'm1',
        'variantId': 'm1-v1',
        'name': 'অ্যান্টিবায়োটিক ইনজেকশন',
        'pack': '১০০ মিলি',
        'photo': null,
        'priceNowBdt': 180,
        'priceWhenSavedBdt': 180,
        'priceDropped': false,
        'stock': 'OUT_OF_STOCK',
        'available': false,
        'alertOn': true,
        'needsPrescription': true,
      }),
    ];
  }

  @override
  Future<void> addWishlist(String kind, String variantId) async => _wait();

  @override
  Future<void> removeWishlist(String kind, String variantId) async => _wait();

  @override
  Future<void> addStockAlert(String kind, String variantId) async => _wait();

  @override
  Future<void> removeStockAlert(String kind, String variantId) async => _wait();

  @override
  Future<ShopCouponList> coupons(double subtotalBdt) async {
    await _wait();
    _throwIfFailing();
    if (empty) {
      return ShopCouponList.fromJson({'usable': [], 'expired': []});
    }
    return ShopCouponList.fromJson({
      'usable': [
        {
          'code': 'PREVIEW50',
          'titleBn': '৫০ টাকা ছাড়',
          'titleEn': '৳50 off',
          'kind': 'FLAT',
          'value': 50,
          'minSubtotalBdt': 300,
          'endsAt': '2026-12-31T18:00:00.000Z',
          'usable': true,
        },
      ],
      'expired': [
        {
          'code': 'OLD100',
          'titleBn': '১০০ টাকা ছাড়',
          'titleEn': '৳100 off',
          'kind': 'FLAT',
          'value': 100,
          'minSubtotalBdt': 500,
          'usable': false,
          'unusableReasonBn': 'মেয়াদ শেষ হয়েছে।',
        },
      ],
    });
  }

  @override
  Future<ShopCouponUse> checkCoupon(String code, double subtotalBdt) async {
    await _wait();
    _throwIfFailing();
    return ShopCouponUse.fromJson({
      'code': code,
      'titleBn': '৫০ টাকা ছাড়',
      'discountBdt': 50,
    });
  }

  @override
  Future<List<ShopPrescription>> prescriptions() async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return [ShopPrescription.fromJson(_prescription)];
  }

  @override
  Future<void> writeReview({
    required String orderItemId,
    required int rating,
    String? body,
    List<String> photoUrls = const [],
  }) async {
    await _wait();
    _throwIfFailing();
  }

  @override
  Future<List<ShopReturnView>> returns() async {
    await _wait();
    _throwIfFailing();
    if (empty) return const [];
    return [
      ShopReturnView.fromJson({
        'id': 'ret1',
        'orderId': 'o2',
        'orderNo': 'SH-PREVIEW-0000',
        'itemName': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
        'reason': 'DAMAGED',
        'note': 'প্যাকেট ছিঁড়ে এসেছে।',
        'status': 'REQUESTED',
        'createdAt': '2026-12-21T10:00:00.000Z',
      }),
    ];
  }

  @override
  Future<void> createReturn({
    required String orderItemId,
    required String reason,
    String? note,
    String? photoUrl,
  }) async {
    await _wait();
    _throwIfFailing();
  }

  /// The item the review and return pages are opened with.
  ShopOrderItem get sampleDeliveredItem =>
      ShopOrderDetail.fromJson(_orderDetail).items.first;

  // ----------------------------------------------------------------- fixtures

  static const List<Map<String, dynamic>> _departments = [
    {
      'key': 'medicine',
      'nameBn': 'ওষুধ',
      'nameEn': 'Medicine',
      'drawing': 'medicine.png',
      'count': 1,
      'subs': [
        {
          'key': 'medicine:antibiotic',
          'nameBn': 'অ্যান্টিবায়োটিক',
          'nameEn': 'Antibiotics',
          'count': 1,
        },
      ],
    },
    {
      'key': 'pet-food',
      'nameBn': 'পোষা প্রাণীর খাবার',
      'nameEn': 'Pet food',
      'drawing': 'pet-food.png',
      'count': 2,
      'subs': [
        {
          'key': 'pet-food:dry',
          'nameBn': 'শুকনো খাবার',
          'nameEn': 'Dry food',
          'count': 2,
        },
      ],
    },
    {
      'key': 'cattle-feed',
      'nameBn': 'গবাদি পশুর খাবার',
      'nameEn': 'Cattle feed',
      'drawing': 'cattle-feed.png',
      'count': 1,
      'subs': [],
    },
  ];

  static const List<Map<String, dynamic>> _items = [
    {
      'kind': 'PRODUCT',
      'id': 'p1',
      'variantId': 'p1-v1',
      'name': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
      'brand': 'প্রাণি ভেট',
      'pack': '১ কেজি',
      'priceBdt': 420,
      'photo': null,
      'stock': 'IN_STOCK',
      'needsPrescription': false,
      'rating': {'average': 4.6, 'count': 12},
    },
    {
      'kind': 'PRODUCT',
      'id': 'p2',
      'variantId': 'p2-v1',
      'name': 'গবাদি পশুর খনিজ মিশ্রণ',
      'brand': 'প্রাণি ভেট',
      'pack': '৫০০ গ্রাম',
      'priceBdt': 260,
      'photo': null,
      'stock': 'LIMITED',
      'needsPrescription': false,
      'rating': null,
    },
    {
      'kind': 'MEDICINE',
      'id': 'm1',
      'variantId': 'm1-v1',
      'name': 'অ্যান্টিবায়োটিক ইনজেকশন',
      'brand': 'প্রাণি ভেট',
      'pack': '১০০ মিলি',
      'priceBdt': 180,
      'photo': null,
      'stock': 'OUT_OF_STOCK',
      'needsPrescription': true,
      'rating': null,
    },
    {
      // A4/A1: a row we do not sell yet. Shown, never buyable, never priced at zero.
      'kind': 'PRODUCT',
      'id': 'p3',
      'variantId': 'p3-v1',
      'name': 'বিড়ালের ঝুঁটি',
      'brand': 'প্রাণি ভেট',
      'pack': '১টি',
      'priceBdt': null,
      'availability': 'NOT_FOR_SALE',
      'photo': null,
      'stock': 'UNKNOWN',
      'needsPrescription': false,
      'rating': null,
    },
  ];

  static const Map<String, dynamic> _productDetail = {
    'kind': 'PRODUCT',
    'id': 'p1',
    'name': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
    'brand': 'প্রাণি ভেট',
    'photos': [
      'https://preview.invalid/p1-1.jpg',
      'https://preview.invalid/p1-2.jpg',
      'https://preview.invalid/p1-3.jpg',
      'https://preview.invalid/p1-4.jpg',
    ],
    'description': 'গবাদি পশু ও হাঁস-মুরগির জন্য ভিটামিন ও খনিজের মিশ্রণ।',
    'department': {
      'key': 'pet-food',
      'nameBn': 'পোষা প্রাণীর খাবার',
      'nameEn': 'Pet food',
    },
    'variants': [
      {
        'id': 'p1-v1',
        'name': '১ কেজি',
        'pack': '১ কেজি',
        'priceBdt': 420,
        'stock': 'IN_STOCK',
        'available': true,
      },
      {
        'id': 'p1-v2',
        'name': '৫ কেজি',
        'pack': '৫ কেজি',
        'priceBdt': 1850,
        'stock': 'LIMITED',
        'available': true,
      },
    ],
    'needsPrescription': false,
    'facts': [
      {'labelBn': 'ব্র্যান্ড', 'labelEn': 'Brand', 'value': 'প্রাণি ভেট'},
    ],
    'comparison': {
      'variantId': 'p1-v1',
      'rows': [
        {
          'siteName': 'অন্য সাইট',
          'priceBdt': 450,
          'lastSeenAt': '2026-12-22T06:00:00.000Z',
          'differenceBdt': 30,
        },
      ],
      'oursIsCheapest': true,
    },
    'delivery': {'feeBdt': 60, 'freeOverBdt': 1000},
    'reviews': {
      'average': 4.6,
      'count': 12,
      'distribution': {'1': 0, '2': 1, '3': 1, '4': 2, '5': 8},
    },
    'questions': [
      {
        'id': 'q1',
        'question': 'এই প্যাকেট কতদিন চলবে?',
        'answer': 'একটি গবাদি পশুর জন্য প্রায় এক মাস।',
        'askedAt': '2026-12-19T06:00:00.000Z',
      },
    ],
    'related': _items,
    'wishlistedVariantId': null,
    'alertVariantId': null,
  };

  static const Map<String, dynamic> _medicineDetail = {
    'kind': 'MEDICINE',
    'id': 'm1',
    'name': 'অ্যান্টিবায়োটিক ইনজেকশন',
    'brand': 'প্রাণি ভেট',
    'photos': <String>[],
    'description': null,
    'department': {'key': 'medicine', 'nameBn': 'ওষুধ', 'nameEn': 'Medicine'},
    'variants': [
      {
        'id': 'm1-v1',
        'name': '১০০ মিলি',
        'pack': '১০০ মিলি',
        'priceBdt': 180,
        'stock': 'OUT_OF_STOCK',
        'available': false,
      },
    ],
    'needsPrescription': true,
    'facts': [
      {
        'labelBn': 'জেনেরিক',
        'labelEn': 'Generic',
        'value': 'অক্সিটেট্রাসাইক্লিন',
      },
    ],
    'comparison': null,
    'delivery': {'feeBdt': 60, 'freeOverBdt': 1000},
    'reviews': {
      'average': 0.0,
      'count': 0,
      'distribution': {'1': 0, '2': 0, '3': 0, '4': 0, '5': 0},
    },
    'questions': <Map<String, dynamic>>[],
    'related': _items,
    'wishlistedVariantId': null,
    'alertVariantId': null,
  };

  static const Map<String, dynamic> _overview = {
    'activeOrders': 1,
    'finishedOrders': 1,
    'wishlist': 2,
    'coupons': 1,
    'returns': 1,
    'addresses': 1,
    'walletBdt': 250,
    'deliveryFeeBdt': 60,
  };

  static const Map<String, dynamic> _orderSummary = {
    'id': 'o1',
    'orderNo': 'SH-PREVIEW-0001',
    'status': 'ON_THE_WAY',
    'paymentStatus': 'UNPAID',
    'paymentMethod': 'COD',
    'totalBdt': 480,
    'itemCount': 1,
    'placedAt': '2026-12-22T04:15:00.000Z',
    'firstPhoto': null,
    'firstItemName': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
    'canCancel': true,
    'canReview': false,
  };

  static const Map<String, dynamic> _finishedOrderSummary = {
    'id': 'o2',
    'orderNo': 'SH-PREVIEW-0000',
    'status': 'DELIVERED',
    'paymentStatus': 'PAID',
    'paymentMethod': 'COD',
    'totalBdt': 260,
    'itemCount': 1,
    'placedAt': '2026-12-10T04:15:00.000Z',
    'firstPhoto': null,
    'firstItemName': 'গবাদি পশুর খনিজ মিশ্রণ',
    'canCancel': false,
    'canReview': true,
  };

  static const Map<String, dynamic> _orderDetail = {
    'id': 'o2',
    'orderNo': 'SH-PREVIEW-0000',
    'status': 'DELIVERED',
    'paymentStatus': 'PAID',
    'paymentMethod': 'COD',
    'subtotalBdt': 200,
    'discountBdt': 0,
    'deliveryBdt': 60,
    'totalBdt': 260,
    'couponCode': null,
    'placedAt': '2026-12-10T04:15:00.000Z',
    'contactName': 'প্রিভিউ ব্যবহারকারী',
    'contactPhoneMasked': '01712••••78',
    'areaText': 'মিরপুর, ঢাকা',
    'addressLine': 'বাড়ি ১২, রোড ৫',
    'landmark': 'মসজিদের পাশে',
    'note': null,
    'cancelReason': null,
    'canCancel': false,
    'items': [
      {
        'id': 'oi1',
        'kind': 'PRODUCT',
        'catalogId': 'p1',
        'name': 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
        'pack': '১ কেজি',
        'photo': null,
        'unitPriceBdt': 200,
        'quantity': 1,
        'lineTotalBdt': 200,
        'reviewed': false,
        'returnStatus': null,
      },
    ],
    'history': [
      {'status': 'PLACED', 'note': null, 'at': '2026-12-10T04:15:00.000Z'},
      {'status': 'DELIVERED', 'note': null, 'at': '2026-12-11T09:00:00.000Z'},
      // Payment events reach the same timeline; the screen must word them like the rest.
      {
        'status': 'PAYMENT_PAID',
        'note': 'COD',
        'at': '2026-12-11T09:00:00.000Z',
      },
    ],
    'payments': <Map<String, dynamic>>[],
  };

  static const Map<String, dynamic> _prescription = {
    'id': 'rx1',
    'serial': '১২',
    'doctorName': 'ডা. প্রিভিউ',
    'submittedAt': '2026-12-18T05:00:00.000Z',
    'unmatchedCount': 1,
    'medicines': [
      {
        'prescriptionId': 'rx1',
        'name': 'অ্যান্টিবায়োটিক ইনজেকশন',
        'dose': '৫ মিলি',
        'frequency': 'দিনে একবার',
        'durationDays': 5,
        'catalogId': 'm1',
        'variantId': 'm1-v1',
        'pack': '১০০ মিলি',
        'photo': null,
        'priceBdt': 180,
        'stock': 'IN_STOCK',
        'available': true,
      },
      {
        'prescriptionId': 'rx1',
        'name': 'যে ওষুধটি আমাদের তালিকায় নেই',
        'dose': null,
        'frequency': null,
        'durationDays': null,
        'catalogId': null,
        'variantId': null,
        'pack': null,
        'photo': null,
        'priceBdt': null,
        'stock': 'UNKNOWN',
        'available': false,
      },
    ],
  };
}
