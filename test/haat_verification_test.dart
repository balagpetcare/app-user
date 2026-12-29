// Visual + layout verification harness for the Haat marketplace screens.
//
// Mirrors test/verification_evidence_test.dart: every variant renders a real
// Haat screen through the production theme and asserts no Flutter exception
// (including RenderFlex overflow) was thrown. With
//   --dart-define=CAPTURE_VERIFICATION=true
// the same runs write PNG evidence for the handoff screenshots.
//
//   flutter test test/haat_verification_test.dart \
//     --dart-define=CAPTURE_VERIFICATION=true \
//     --dart-define=VERIFICATION_OUT=../reports/agent-work/flutter-verification/screenshots/app-user

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

const _captureEnabled = bool.fromEnvironment('CAPTURE_VERIFICATION');
const _outDir = String.fromEnvironment(
  'VERIFICATION_OUT',
  defaultValue:
      '../reports/agent-work/flutter-verification/screenshots/app-user',
);

class _MemoryStore implements TokenStore {
  String? access = 'access-token';
  String? refresh = 'refresh-token';
  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }

  @override
  Future<String?> readAccessToken() async => access;
  @override
  Future<String?> readRefreshToken() async => refresh;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }
}

const _categories = [
  {
    'id': 'cat-cattle',
    'code': 'CATTLE',
    'labelBn': 'গরু',
    'labelEn': 'Cattle',
    'type': 'ANIMAL',
    'enabled': true,
    'sortOrder': 1,
  },
  {
    'id': 'cat-goat',
    'code': 'GOAT',
    'labelBn': 'ছাগল',
    'labelEn': 'Goat',
    'type': 'ANIMAL',
    'enabled': true,
    'sortOrder': 2,
  },
  {
    'id': 'cat-produce',
    'code': 'PRODUCE',
    'labelBn': 'খড় ও ঘাস',
    'labelEn': 'Straw & grass',
    'type': 'PRODUCE',
    'enabled': true,
    'sortOrder': 3,
  },
  {
    'id': 'cat-poultry',
    'code': 'POULTRY',
    'labelBn': 'হাঁস-মুরগি',
    'labelEn': 'Poultry',
    'type': 'POULTRY_LOT',
    'enabled': false,
    'sortOrder': 4,
  },
  {
    'id': 'cat-equipment',
    'code': 'EQUIPMENT',
    'labelBn': 'সরঞ্জাম',
    'labelEn': 'Equipment',
    'type': 'EQUIPMENT',
    'enabled': false,
    'sortOrder': 5,
  },
];

const _animalListing = {
  'id': 'listing-1',
  'sellerId': 'seller-1',
  'status': 'ACTIVE',
  'title': 'স্বাস্থ্যকর গরু বিক্রি হবে',
  'description': '৩ বছরের দেশি গরু। আমিষের জন্য উপযুক্ত।',
  'priceBdt': 185000,
  'priceBasis': 'TOTAL',
  'negotiable': true,
  'lat': null,
  'lng': null,
  'distanceKm': 12.4,
  'area': {'name': 'Savar, Dhaka', 'nameBn': 'সাভার, ঢাকা'},
  'category': {
    'id': 'cat-cattle',
    'code': 'CATTLE',
    'labelBn': 'গরু',
    'labelEn': 'Cattle',
    'type': 'ANIMAL',
  },
  'photos': <Map<String, dynamic>>[],
  'animalId': 'animal-1',
  'speciesCode': 'COW',
  'breedCode': 'local',
  'ageDays': 1095,
  'weightKg': 285,
  'weightMeasuredAt': '2026-12-20T08:00:00Z',
  'shareHealth': true,
  'medicineGivenRecently': true,
  'withdrawalMeatUntil': '2027-01-05T08:00:00Z',
  'withdrawalMilkUntil': '2027-01-10T08:00:00Z',
  'createdAt': '2026-12-25T08:00:00Z',
};

const _produceListing = {
  'id': 'listing-2',
  'sellerId': 'seller-1',
  'status': 'ACTIVE',
  'title': 'খড় বিক্রি হবে',
  'description': '৩০০ মন খড়। ট্রাক পাঠালে লোড করে দেওয়া হবে।',
  'priceBdt': 24000,
  'priceBasis': 'TOTAL',
  'negotiable': false,
  'lat': null,
  'lng': null,
  'distanceKm': 5.0,
  'area': {'name': 'Gazipur', 'nameBn': 'গাজীপুর'},
  'category': {
    'id': 'cat-produce',
    'code': 'PRODUCE',
    'labelBn': 'খড় ও ঘাস',
    'labelEn': 'Straw & grass',
    'type': 'PRODUCE',
  },
  'photos': <Map<String, dynamic>>[],
  'produceKind': 'STRAW',
  'produceForm': 'HARVESTED',
  'quantity': 300,
  'unit': 'MAUND',
  'landDecimal': null,
  'harvestDate': null,
  'harvestBy': null,
  'transport': 'ট্রাক পাঠালে লোড করে দেওয়া হবে।',
  'createdAt': '2026-12-26T08:00:00Z',
};

const _standingProduce = {
  'id': 'listing-3',
  'sellerId': 'seller-1',
  'status': 'ACTIVE',
  'title': 'ক্ষেতসহ ভুট্টা',
  'description': '১০ শতক জমির ভুট্টা ক্ষেতসহ বিক্রি হবে।',
  'priceBdt': 45000,
  'priceBasis': 'TOTAL',
  'negotiable': true,
  'lat': null,
  'lng': null,
  'distanceKm': 8.0,
  'area': {'name': 'Mymensingh', 'nameBn': 'ময়মনসিংহ'},
  'category': {
    'id': 'cat-produce',
    'code': 'PRODUCE',
    'labelBn': 'ভুট্টা ও ক্ষেত',
    'labelEn': 'Maize & fields',
    'type': 'PRODUCE',
  },
  'photos': <Map<String, dynamic>>[],
  'produceKind': 'MAIZE',
  'produceForm': 'STANDING',
  'quantity': 80,
  'unit': 'MAUND',
  'landDecimal': 10,
  'harvestDate': '2027-02-10T00:00:00Z',
  'harvestBy': 'BUYER',
  'transport': 'ক্রেতা নিজে কেটে নিয়ে যাবেন।',
  'createdAt': '2026-12-27T08:00:00Z',
};

/// Weights older than 30 days are refused, so the fixture stays fresh whenever the tests run.
final _recent = DateTime.now()
    .subtract(const Duration(days: 6))
    .toIso8601String();

final Map<String, dynamic> _animals = {
  'animals': [
    {
      'id': 'animal-1',
      'name': 'বসু',
      'tagNumber': 'PD-1001',
      'species': {
        'code': 'COW',
        'labelBn': 'গরু',
        'labelEn': 'Cattle',
      },
      'breed': {'code': 'local', 'labelBn': 'দেশি', 'labelEn': 'Local'},
      'latestMeasurement': {
        'weightKg': 285,
        'measuredAt': _recent,
        'source': 'TAPE',
      },
    },
    {
      'id': 'animal-2',
      'name': 'কলা',
      'tagNumber': 'PD-1002',
      'species': {'code': 'GOAT', 'labelBn': 'ছাগল', 'labelEn': 'Goat'},
      'breed': {'code': 'local', 'labelBn': 'দেশি', 'labelEn': 'Local'},
      'latestMeasurement': {
        'weightKg': 22,
        'measuredAt': _recent,
        'source': 'TAPE',
      },
    },
  ],
};

/// Fixture API. Shapes are exactly the verified Haat mobile contracts, so the
/// production parsers run unchanged.
class _HaatFixtureApi extends AuthApi {
  _HaatFixtureApi({this.emptyListings = false, this.emptyMessages = false})
    : super(baseUrl: 'http://test.invalid', storage: _MemoryStore());

  final bool emptyListings;
  final bool emptyMessages;

  @override
  Future<Map<String, dynamic>> haatRequest(
    String method,
    String route, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) async {
    final path = route.split('?').first;
    if (method == 'GET' && path == '/categories') {
      return {'items': _categories};
    }
    if (method == 'GET' && path == '/listings') {
      if (emptyListings) return {'items': <Map<String, dynamic>>[]};
      return {
        'items': [_animalListing, _produceListing, _standingProduce],
      };
    }
    if (method == 'GET' && path == '/areas') {
      return {
        'items': [
          {
            'id': 'upazila-1',
            'nameBn': 'কোটালীপাড়া',
            'nameEn': 'Kotalipara',
            'districtBn': 'গোপালগঞ্জ',
            'districtEn': 'Gopalganj',
          },
        ],
      };
    }
    if (method == 'GET' && path == '/listings/mine') {
      if (emptyListings) return {'items': <Map<String, dynamic>>[]};
      return {
        'items': [
          {..._animalListing, 'requestCount': 3, 'expiresAt': '2099-01-01'},
          {..._standingProduce, 'status': 'PENDING'},
          {
            ..._produceListing,
            'status': 'REJECTED',
            'rejectReason': 'ছবি অস্পষ্ট। ছবি বদলে আবার পাঠান।',
          },
          {
            ..._produceListing,
            'status': 'SOLD',
            'updatedAt': '2026-12-02T08:00:00Z',
          },
        ],
      };
    }
    if (method == 'GET' && path == '/listings/listing-1') {
      return _animalListing;
    }
    if (method == 'GET' && path == '/listings/listing-2') {
      return _produceListing;
    }
    if (method == 'GET' && path == '/listings/listing-3') {
      return _standingProduce;
    }
    if (method == 'GET' && path == '/contacts') {
      if (emptyListings) return {'items': <Map<String, dynamic>>[]};
      Map<String, dynamic> request(String id, String status) => {
        'id': id,
        'status': status,
        'role': 'SELLER',
        'revealPhone': false,
        'canReveal': true,
        'otherUserId': 'buyer-1',
        'otherName': 'রফিক মিয়া',
        'distanceKm': 8,
        'listing': {'id': 'listing-1', 'title': 'শাহিওয়াল ক্রস ষাঁড়'},
        'lastMessage': {'body': 'গরুটা কাল বিকালে দেখতে চাই।'},
      };
      return {
        'items': [request('r1', 'PENDING'), request('r2', 'ACCEPTED')],
      };
    }
    if (method == 'GET' && path == '/contacts/request-1/messages') {
      if (emptyMessages) return {'items': <Map<String, dynamic>>[]};
      return {
        'items': [
          {
            'id': 'message-1',
            'requestId': 'request-1',
            'senderId': 'seller-1',
            'body': 'আসসালামু আলাইকুম, গরুটার দাম কি দরদাম করা যাবে?',
            'createdAt': '2026-12-28T08:00:00Z',
          },
          {
            'id': 'message-2',
            'requestId': 'request-1',
            'senderId': 'customer-1',
            'body': 'হ্যাঁ, নিশ্চয়ই।',
            'createdAt': '2026-12-28T08:05:00Z',
          },
        ],
      };
    }
    if (method == 'GET' && path == '/price-help') {
      return {'min': 150000, 'max': 200000, 'basis': 'PER_KG_LIVE'};
    }
    return const {};
  }

  @override
  Future<Map<String, dynamic>> registryGet(String path) async {
    if (path.startsWith('/animals')) return _animals;
    return const {};
  }

  @override
  Future<Uint8List?> haatPhoto(String listingId, String assetId) async => null;
}

class _Variant {
  const _Variant(this.width, this.brightness, this.language);
  final double width;
  final Brightness brightness;
  final AppLanguage language;

  bool get english => language == AppLanguage.english;
  double get textScale => english ? 1.0 : 1.3;
  String get suffix =>
      '${width.toInt()}_${brightness.name}_${english ? 'en' : 'bn13'}';
}

final List<_Variant> _matrix = [
  for (final width in const [320.0, 393.0])
    for (final brightness in Brightness.values)
      for (final language in AppLanguage.values)
        _Variant(width, brightness, language),
];

Future<void> _loadFonts() async {
  final bengali = FontLoader('NotoSansBengali')
    ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
  await bengali.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
  _Variant variant,
) async {
  if (!_captureEnabled) return;
  await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    await dir.create(recursive: true);
    await File('${dir.path}/haat_${name}_${variant.suffix}.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<GlobalKey> _pumpScreen(
  WidgetTester tester,
  _Variant variant,
  Widget screen,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(variant.width, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PraniDoctorUserApp.themeFor(variant.brightness),
        locale: Locale(variant.english ? 'en' : 'bn'),
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(variant.width, 800),
            textScaler: TextScaler.linear(variant.textScale),
          ),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  HaatScope scope(bool emptyListings, bool emptyMessages) => HaatScope(
    api: _HaatFixtureApi(
      emptyListings: emptyListings,
      emptyMessages: emptyMessages,
    ),
    language: AppLanguage.bengali,
    userId: 'customer-1',
  );

  group('haat screens', () {
    for (final variant in _matrix) {
      testWidgets('main ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatHomePage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'main overflow');
        await _capture(tester, boundary, 'main', variant);
      });

      testWidgets('main empty ${variant.suffix}', (tester) async {
        final s = scope(true, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatHomePage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'main empty overflow');
        await _capture(tester, boundary, 'main_empty', variant);
      });

      testWidgets('list ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatListPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            code: 'CATTLE',
            title: variant.english ? 'Cattle' : 'গরু',
            produce: false,
          ),
        );
        expect(tester.takeException(), isNull, reason: 'list overflow');
        await _capture(tester, boundary, 'list', variant);
      });

      testWidgets('animal detail ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatListingPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            listing: _animalListing,
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'animal detail overflow',
        );
        await _capture(tester, boundary, 'animal', variant);
      });

      testWidgets('produce detail ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatListingPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            listing: _standingProduce,
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'produce detail overflow',
        );
        await _capture(tester, boundary, 'produce_detail', variant);
      });

      testWidgets('sell ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatSellPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'sell overflow');
        // The design shows five sell cards; the two disabled ones (poultry,
        // equipment) must still be exposed with a "Soon" badge.
        for (final title in [
          if (variant.english)
            'Cattle, buffalo, goat, sheep'
          else
            'গরু, মহিষ, ছাগল, ভেড়া',
          if (variant.english) 'Poultry' else 'হাঁস-মুরগি',
          if (variant.english)
            'Straw, grass, maize, silage'
          else
            'খড়, ঘাস, ভুট্টা, সাইলেজ',
          if (variant.english)
            'Standing grass or maize'
          else
            'ক্ষেতসহ ঘাস বা ভুট্টা',
          if (variant.english) 'Farm equipment' else 'খামারের সরঞ্জাম',
        ]) {
          expect(find.text(title), findsOneWidget, reason: 'sell card: $title');
        }
        expect(
          find.text(variant.english ? 'Soon' : 'শিগগিরই'),
          findsNWidgets(2),
          reason: 'two disabled sell cards show Soon',
        );
        await _capture(tester, boundary, 'sell', variant);
      });

      testWidgets('sell disabled shows coming soon ${variant.suffix}', (
        tester,
      ) async {
        final s = scope(false, false);
        await _pumpScreen(
          tester,
          variant,
          HaatSellPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        await tester.tap(find.text(variant.english ? 'Poultry' : 'হাঁস-মুরগি'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            variant.english
                ? 'This category is coming soon.'
                : 'এই বিভাগটি শিগগিরই আসছে।',
          ),
          findsOneWidget,
          reason: 'disabled sell card shows coming soon snackbar',
        );
      });

      testWidgets('post poultry ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostMiscPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories[3],
          ),
        );
        expect(tester.takeException(), isNull, reason: 'post poultry overflow');
        expect(find.text(variant.english ? 'Count' : 'সংখ্যা'), findsOneWidget);
        expect(
          find.text(variant.english ? 'Average weight (kg)' : 'গড় ওজন (কেজি)'),
          findsOneWidget,
        );
        await _capture(tester, boundary, 'post_poultry', variant);
      });

      testWidgets('post equipment ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostMiscPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories[4],
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'post equipment overflow',
        );
        expect(
          find.text(variant.english ? 'Description' : 'বিবরণ'),
          findsOneWidget,
        );
        await _capture(tester, boundary, 'post_equipment', variant);
      });

      testWidgets('post animal ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostAnimalPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories.first,
            draft: HaatPostDraft(category: _categories.first),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'post animal overflow');
        await _capture(tester, boundary, 'post_animal', variant);
      });

      testWidgets('post animal resolves goat category ${variant.suffix}', (
        tester,
      ) async {
        final s = scope(false, false);
        final draft = HaatPostDraft(category: _categories.first);
        await _pumpScreen(
          tester,
          variant,
          HaatPostAnimalPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories.first,
            draft: draft,
            categories: _categories,
          ),
        );
        final goat = find.textContaining('কলা');
        await tester.ensureVisible(goat);
        await tester.tap(goat);
        await tester.pumpAndSettle();
        expect(draft.animal?['id'], 'animal-2');
        expect(
          draft.category['code'],
          'GOAT',
          reason: 'goat animal must switch card category to GOAT',
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('post price ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final draft = HaatPostDraft(category: _categories.first)
          ..animal = (_animals['animals'] as List).first as Map<String, dynamic>
          ..title = 'স্বাস্থ্যকর গরু'
          ..description = 'দেশি গরু'
          ..price = 185000
          ..areaId = 'area-1'
          ..areaLabel = 'সাভার, ঢাকা';
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostPricePage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            draft: draft,
          ),
        );
        expect(tester.takeException(), isNull, reason: 'post price overflow');
        await _capture(tester, boundary, 'post_price', variant);
      });

      testWidgets('post produce harvested ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostProducePage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories[2],
          ),
        );
        expect(tester.takeException(), isNull, reason: 'post produce overflow');
        await _capture(tester, boundary, 'post_produce', variant);
      });

      testWidgets('post produce standing ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatPostProducePage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            category: _categories[2],
            editing: _standingProduce,
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'post produce standing overflow',
        );
        // standing form must show yield + transport fields
        final yieldLabel = variant.english ? 'Estimated yield' : 'আনুমানিক ফলন';
        final transportLabel = variant.english ? 'Transport' : 'পরিবহন';
        expect(find.text(yieldLabel), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(transportLabel),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(transportLabel), findsOneWidget);
        await _capture(tester, boundary, 'post_produce_standing', variant);
      });

      testWidgets('my ads ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatMyAdsPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'my ads overflow');
        await _capture(tester, boundary, 'my_ads', variant);
      });

      testWidgets('requests ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatRequestsPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'requests overflow');
        await _capture(tester, boundary, 'requests', variant);
      });

      testWidgets('messages ${variant.suffix}', (tester) async {
        final s = scope(false, false);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatMessagesPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            requestId: 'request-1',
          ),
        );
        expect(tester.takeException(), isNull, reason: 'messages overflow');
        await _capture(tester, boundary, 'messages', variant);
      });

      testWidgets('messages empty has composer ${variant.suffix}', (
        tester,
      ) async {
        final s = scope(false, true);
        final boundary = await _pumpScreen(
          tester,
          variant,
          HaatMessagesPage(
            scope: HaatScope(
              api: s.api,
              language: variant.language,
              userId: 'customer-1',
            ),
            requestId: 'request-1',
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'empty messages overflow',
        );
        // The composer must remain visible so the first message can be sent.
        expect(find.byType(TextField), findsOneWidget);
        await _capture(tester, boundary, 'messages_empty', variant);
      });
    }
  });
}
