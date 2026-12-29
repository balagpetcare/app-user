/// Round 3's rules, each one pinned by a test (H2):
///
///  - a row without our price is a real row: null in every model, "এখন পাওয়া যাচ্ছে না" on screen,
///    never ৳ ০;
///  - the one card has five button states and the heart, the card and the button are three
///    different taps;
///  - the gallery and the full-screen viewer page, count and thumbnail together;
///  - the three area selects, the two Dhaka city corporations and the ward rules;
///  - every GPS failure has its own sentence and leaves the form usable;
///  - the shop drawer's entries, for a signed-in customer and for a guest;
///  - paging past page 1.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/shop_fixtures.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/shop/shop.dart';
import 'package:pranidoctor_user/features/shop/widgets/shop_drawer.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences _preferences;

/// The fixture source waits on purpose, so a screen really draws its skeleton first.
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<ShopSession> _session({
  bool signedIn = true,
  FixtureShopSource? source,
  ShopCart? cart,
}) async {
  final controller = AppController(_preferences);
  if (signedIn) {
    controller.user = const AuthUser(
      id: 'preview',
      name: 'প্রিভিউ ব্যবহারকারী',
      phone: '01700000000',
    );
  }
  return ShopSession(
    source: source ?? FixtureShopSource(),
    app: controller,
    cart: cart ?? ShopCart(_preferences),
  );
}

Future<void> _pumpShop(
  WidgetTester tester,
  Widget page, {
  bool signedIn = true,
  FixtureShopSource? source,
  ShopCart? cart,
  Size size = const Size(393, 900),
  double textScale = 1,
  NavigatorObserver? observer,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final session = await _session(
    signedIn: signedIn,
    source: source,
    cart: cart,
  );
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PraniDoctorUserApp.themeFor(Brightness.light),
        navigatorObservers: [?observer],
        home: ShopScope(session: session, child: page),
      ),
    ),
  );
  await _settle(tester);
}

ShopItem _item({
  double? priceBdt = 420,
  int variantCount = 1,
  bool needsPrescription = false,
  String stock = 'IN_STOCK',
  String availability = shopAvailabilityAvailable,
  String name = 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
}) => ShopItem.fromJson({
  'kind': 'PRODUCT',
  'id': 'p1',
  'variantId': 'p1-v1',
  'name': name,
  'brand': 'প্রাণি ভেট',
  'pack': '১ কেজি',
  'priceBdt': priceBdt,
  'variantCount': variantCount,
  'availability': availability,
  'stock': stock,
  'needsPrescription': needsPrescription,
});

/// Counts pushes, so "the card opened the product" is a fact and not a guess.
class _RouteSpy extends NavigatorObserver {
  final List<Route<dynamic>> pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
    super.didPush(route, previousRoute);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });

  group('a row without our price (A1, A2)', () {
    test('is null in every model, never 0', () {
      final item = ShopItem.fromJson({
        'kind': 'PRODUCT',
        'id': 'p3',
        'variantId': 'p3-v1',
        'name': 'বিড়ালের ঝুঁটি',
        'priceBdt': null,
        'stock': 'UNKNOWN',
      });
      expect(item.priceBdt, isNull);
      expect(item.availability, shopAvailabilityNotForSale);
      expect(item.available, isFalse);

      final variant = ShopVariant.fromJson({
        'id': 'v1',
        'name': '১টি',
        'priceBdt': null,
        'stock': 'UNKNOWN',
      });
      expect(variant.priceBdt, isNull);
      expect(variant.availability, shopAvailabilityNotForSale);

      final saved = ShopSavedItem.fromJson({
        'id': 'w1',
        'kind': 'PRODUCT',
        'catalogId': 'p3',
        'variantId': 'p3-v1',
        'name': 'বিড়ালের ঝুঁটি',
        'priceNowBdt': null,
        'availability': 'NOT_FOR_SALE',
      });
      expect(saved.priceNowBdt, isNull);
      expect(saved.availability, shopAvailabilityNotForSale);
    });

    testWidgets('is drawn as "এখন পাওয়া যাচ্ছে না", never as ৳ ০', (
      tester,
    ) async {
      await _pumpShop(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: ShopProductTile(
                item: _item(
                  priceBdt: null,
                  availability: shopAvailabilityNotForSale,
                ),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('এখন পাওয়া যাচ্ছে না'), findsOneWidget);
      expect(find.text('এলে জানাবেন'), findsOneWidget);
      expect(find.textContaining('৳'), findsNothing);
    });
  });

  group('the one card (C4)', () {
    Future<void> pumpTile(
      WidgetTester tester,
      ShopItem item, {
      int quantity = 0,
      bool notified = false,
    }) async {
      await _pumpShop(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: ShopProductTile(
                item: item,
                quantity: quantity,
                notified: notified,
                onTap: () {},
                onAdd: () {},
                onQuantity: (_) {},
                onWishlist: () {},
                onChooseVariant: () {},
                onPrescription: () {},
                onNotify: () {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('says "ঝুড়িতে নিন" for a buyable row', (tester) async {
      await pumpTile(tester, _item());
      expect(find.text('ঝুড়িতে নিন'), findsOneWidget);
      expect(
        find.bySemanticsLabel('পছন্দের তালিকায় যোগ করুন'),
        findsOneWidget,
      );
    });

    testWidgets('says "ধরন বেছে নিন" when several packs exist', (tester) async {
      await pumpTile(tester, _item(variantCount: 3));
      expect(find.text('ধরন বেছে নিন'), findsOneWidget);
      expect(find.text('ঝুড়িতে নিন'), findsNothing);
    });

    testWidgets('says "প্রেসক্রিপশন লাগবে" for a prescription medicine', (
      tester,
    ) async {
      await pumpTile(tester, _item(needsPrescription: true));
      expect(find.text('প্রেসক্রিপশন লাগবে'), findsOneWidget);
    });

    testWidgets('says "এলে জানাবেন", then "জানানো হবে" once it was asked', (
      tester,
    ) async {
      await pumpTile(
        tester,
        _item(stock: 'OUT_OF_STOCK', availability: shopAvailabilityOutOfStock),
      );
      expect(find.text('মজুদ নেই'), findsOneWidget);
      expect(find.text('এলে জানাবেন'), findsOneWidget);

      await pumpTile(
        tester,
        _item(stock: 'OUT_OF_STOCK', availability: shopAvailabilityOutOfStock),
        notified: true,
      );
      expect(find.text('জানানো হবে'), findsOneWidget);
    });

    testWidgets('shows the stepper and the count once it is in the basket', (
      tester,
    ) async {
      await pumpTile(tester, _item(), quantity: 2);
      expect(find.text('২'), findsOneWidget);
      expect(find.bySemanticsLabel('সংখ্যা কমান'), findsOneWidget);
      expect(find.bySemanticsLabel('সংখ্যা বাড়ান'), findsOneWidget);
      expect(find.text('ঝুড়িতে নিন'), findsNothing);
    });
  });

  group('the heart and the button (C4)', () {
    testWidgets('the heart saves without opening the product', (tester) async {
      final spy = _RouteSpy();
      final cart = ShopCart(_preferences);
      await _pumpShop(tester, const ShopHomePage(), cart: cart, observer: spy);
      final pushed = spy.pushed.length;
      // The card sits below the questions; the first heart is the first product on the page.
      await _scrollTo(
        tester,
        find.bySemanticsLabel('পছন্দের তালিকায় যোগ করুন').first,
      );
      await tester.tap(
        find.bySemanticsLabel('পছন্দের তালিকায় যোগ করুন').first,
      );
      await _settle(tester);
      expect(spy.pushed.length, pushed);
      expect(find.text('পছন্দের তালিকায় রাখা হলো'), findsOneWidget);
      expect(cart.isEmpty, isTrue);
    });

    testWidgets('the button adds to the basket without opening the product', (
      tester,
    ) async {
      final spy = _RouteSpy();
      final cart = ShopCart(_preferences);
      await _pumpShop(tester, const ShopHomePage(), cart: cart, observer: spy);
      final pushed = spy.pushed.length;
      await _scrollTo(tester, find.text('ঝুড়িতে নিন').first);
      await tester.tap(find.text('ঝুড়িতে নিন').first);
      await _settle(tester);
      expect(spy.pushed.length, pushed);
      expect(find.text('ঝুড়িতে যোগ হয়েছে'), findsOneWidget);
      expect(cart.count, 1);
    });
  });

  group('the gallery and the viewer (E1, E2)', () {
    testWidgets('swipes, counts and picks a photo by its thumbnail', (
      tester,
    ) async {
      await _pumpShop(tester, const ShopProductPage(kind: 'PRODUCT', id: 'p1'));
      expect(find.text('১ / ৪'), findsOneWidget);
      await tester.drag(find.byType(PageView).first, const Offset(-260, 0));
      await _settle(tester);
      expect(find.text('২ / ৪'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('ছবি ৪'));
      await _settle(tester);
      expect(find.text('৪ / ৪'), findsOneWidget);
    });

    testWidgets('the photo opens the viewer and closes back onto that photo', (
      tester,
    ) async {
      final spy = _RouteSpy();
      await _pumpShop(
        tester,
        const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
        observer: spy,
      );
      await tester.tap(find.byType(PageView).first);
      await _settle(tester);
      expect(spy.pushed.length, greaterThan(1));
      expect(find.byTooltip('বন্ধ করুন'), findsOneWidget);
      await tester.drag(find.byType(PageView).first, const Offset(-260, 0));
      await _settle(tester);
      expect(find.text('২ / ৪'), findsWidgets);
      await tester.tap(find.byTooltip('বন্ধ করুন'));
      await _settle(tester);
      expect(find.byTooltip('বন্ধ করুন'), findsNothing);
      expect(find.text('২ / ৪'), findsOneWidget);
    });
  });

  group('the address form (F3, F4)', () {
    testWidgets('each select opens only after the one above it', (
      tester,
    ) async {
      await _pumpShop(tester, const ShopAddressFormPage());
      expect(find.text('বিভাগ'), findsOneWidget);
      // জেলা is closed until a division is chosen: tapping it changes nothing.
      await tester.tap(find.text('জেলা'));
      await _settle(tester);
      expect(find.text('ঢাকা'), findsNothing);

      await tester.tap(find.text('বিভাগ'));
      await _settle(tester);
      expect(find.text('বিভাগ বেছে নিন'), findsOneWidget);
      await tester.tap(find.text('ঢাকা').last);
      await _settle(tester);

      await tester.tap(find.text('জেলা'));
      await _settle(tester);
      expect(find.text('জেলা বেছে নিন'), findsOneWidget);
      expect(find.text('গাজীপুর'), findsOneWidget);
      await tester.tap(find.text('ঢাকা').last);
      await _settle(tester);

      // District ঢাকা offers the two city corporations first, then the upazilas.
      await tester.tap(find.text('উপজেলা'));
      await _settle(tester);
      expect(find.text('ঢাকা উত্তর সিটি'), findsOneWidget);
      expect(find.text('ঢাকা দক্ষিণ সিটি'), findsOneWidget);
      expect(find.text('মিরপুর'), findsOneWidget);
      await tester.tap(find.text('ঢাকা উত্তর সিটি'));
      await _settle(tester);

      // The ward is typed by the customer, required, and north Dhaka runs 1 to 54.
      expect(find.text('ওয়ার্ড নম্বর'), findsOneWidget);
      expect(find.text('১ থেকে ৫৪'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the location button (F5)', () {
    const channel = MethodChannel('pranidoctor/service-location');

    Future<void> pumpWithError(WidgetTester tester, String code) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            throw PlatformException(code: code);
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      await _pumpShop(tester, const ShopAddressFormPage());
      await tester.tap(find.text('আমার এখনকার অবস্থান নিন'));
      await _settle(tester);
    }

    testWidgets('refused permission has its own sentence', (tester) async {
      await pumpWithError(tester, 'LOCATION_DENIED');
      expect(
        find.textContaining('অবস্থানের অনুমতি দেওয়া হয়নি'),
        findsOneWidget,
      );
      // The form still works without a position.
      expect(find.text('বিভাগ'), findsOneWidget);
    });

    testWidgets('a phone with location off says so', (tester) async {
      await pumpWithError(tester, 'LOCATION_DISABLED');
      expect(find.textContaining('ফোনের লোকেশন বন্ধ আছে'), findsOneWidget);
    });

    testWidgets('a slow fix says so', (tester) async {
      await pumpWithError(tester, 'LOCATION_TIMEOUT');
      expect(find.textContaining('অবস্থান পেতে দেরি হচ্ছে'), findsOneWidget);
    });

    testWidgets('a busy request says so', (tester) async {
      await pumpWithError(tester, 'LOCATION_BUSY');
      expect(find.textContaining('অবস্থান এখন ব্যস্ত আছে'), findsOneWidget);
    });

    testWidgets('a phone that cannot place itself says so', (tester) async {
      await pumpWithError(tester, 'LOCATION_UNAVAILABLE');
      expect(
        find.textContaining('এই ফোনে অবস্থান পাওয়া যাচ্ছে না'),
        findsOneWidget,
      );
    });

    testWidgets('a good fix keeps the customer choosing the area (F6)', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            return <String, double>{
              'lat': 23.8069,
              'lng': 90.3687,
              'accuracyM': 25,
            };
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      await _pumpShop(tester, const ShopAddressFormPage());
      await tester.tap(find.text('আমার এখনকার অবস্থান নিন'));
      await _settle(tester);
      expect(find.textContaining('অবস্থান নেওয়া হয়েছে'), findsOneWidget);
      // No area and no ward is picked for the customer.
      expect(find.text('বাছুন'), findsNWidgets(3));
    });
  });

  group('the shop drawer (D2, D4)', () {
    Future<void> openDrawer(WidgetTester tester, {bool signedIn = true}) async {
      final session = await _session(signedIn: signedIn);
      await tester.binding.setSurfaceSize(const Size(393, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(393, 900)),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: PraniDoctorUserApp.themeFor(Brightness.light),
            home: ShopScope(
              session: session,
              child: Scaffold(
                endDrawer: const ShopDrawer(),
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
    }

    testWidgets('lists every entry of R7 in three groups', (tester) async {
      await openDrawer(tester);
      for (final entry in [
        'দোকানের প্রথম পাতা',
        'সব বিভাগ',
        'পণ্য খুঁজুন',
        'আমার কেনাকাটা',
        'ঝুড়ি',
        'আমার অর্ডার',
        'পছন্দের তালিকা',
        'আবার কিনুন',
        'প্রেসক্রিপশনের ওষুধ',
        'সুবিধা',
        'কুপন',
        'আমার ঠিকানা',
        'ফেরত ও টাকা',
        'সাহায্য চাই',
        'অ্যাপের মূল মেনু',
      ]) {
        expect(find.text(entry), findsOneWidget, reason: entry);
      }
    });

    testWidgets('asks a guest to sign in at the top', (tester) async {
      await openDrawer(tester, signedIn: false);
      expect(find.text('সাইন ইন করুন'), findsOneWidget);
    });
  });

  group('paging (A4, C9)', () {
    testWidgets(
      'a short first page asks for the next one and then says it ended',
      (tester) async {
        await _pumpShop(
          tester,
          const ShopListPage(query: ShopListQuery(title: 'সব')),
          source: FixtureShopSource(paged: true),
        );
        // Page 1 holds one row and page 2 the rest: the second name is only on page 2, and it
        // arrives without a scroll because the page is shorter than the screen.
        expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsWidgets);
        expect(find.text('গবাদি পশুর খনিজ মিশ্রণ'), findsWidgets);
        await _scrollTo(tester, find.text('সব পণ্য দেখা হয়ে গেছে'));
        expect(find.text('সব পণ্য দেখা হয়ে গেছে'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
