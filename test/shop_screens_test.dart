import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/shop_fixtures.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/shop/shop.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences _preferences;

/// The fixture source waits on purpose, so a screen really draws its skeleton first. A load started
/// by the last layout pass (a card asking for the wishlist, a page asking for its next page) still
/// needs its delay walked through, so the pump is repeated until the tree stops asking.
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }
}

/// A page is a long lazy scroll, so a section below the fold is only built once it is scrolled to.
/// The first [Scrollable] is the page's own; a side-scrolling row is a descendant of it.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<Widget> _host(
  Widget page, {
  bool signedIn = true,
  ShopCart? cart,
  FixtureShopSource? source,
  double textScale = 1,
  Size size = const Size(393, 900),
}) async {
  final controller = AppController(_preferences);
  if (signedIn) {
    controller.user = const AuthUser(
      id: 'preview',
      name: 'প্রিভিউ ব্যবহারকারী',
      phone: '01700000000',
    );
  }
  final session = ShopSession(
    source: source ?? FixtureShopSource(),
    app: controller,
    cart: cart ?? ShopCart(_preferences),
  );
  return MediaQuery(
    data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: PraniDoctorUserApp.themeFor(Brightness.light),
      home: ShopScope(session: session, child: page),
    ),
  );
}

/// A phone's height, so a sliver below the fold is not what a test fails on.
Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  bool signedIn = true,
  ShopCart? cart,
  FixtureShopSource? source,
  double textScale = 1,
  Size size = const Size(393, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    await _host(
      page,
      signedIn: signedIn,
      cart: cart,
      source: source,
      textScale: textScale,
      size: size,
    ),
  );
  await _settle(tester);
}

Future<ShopCart> _seededCart({int quantity = 2}) async {
  final cart = ShopCart(_preferences);
  await cart.load();
  await cart.put(
    kind: 'PRODUCT',
    variantId: 'p1-v1',
    quantity: quantity,
    name: 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
    pack: '১ কেজি',
  );
  return cart;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });

  testWidgets(
    'S01 home draws a skeleton, then the departments and the shelves',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await _host(const ShopHomePage()));
      expect(find.byType(ShopSkeleton), findsWidgets);
      await _settle(tester);
      expect(find.text('কোন বিভাগে খুঁজবেন?'), findsOneWidget);
      expect(find.text('ওষুধ'), findsOneWidget);
      // The page is a long lazy scroll: a shelf is built when it comes into view.
      await _scrollTo(tester, find.text('নতুন এসেছে'));
      expect(find.text('নতুন এসেছে'), findsOneWidget);
      expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('S01 home without rows still draws the questions and no shelf', (
    tester,
  ) async {
    await _pump(
      tester,
      const ShopHomePage(),
      source: FixtureShopSource(empty: true),
    );
    expect(find.text('কোন প্রাণীর জন্য?'), findsOneWidget);
    expect(find.text('নতুন এসেছে'), findsNothing);
    expect(find.text('আমার কেনাকাটা'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'S01 the basket button beside the search field opens the basket',
    (tester) async {
      await _pump(tester, const ShopHomePage());
      await tester.tap(find.bySemanticsLabel('ঝুড়ি'));
      await _settle(tester);
      expect(find.text('ঝুড়ি খালি'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('S01 "সব দেখুন" beside a shelf opens the list behind it', (
    tester,
  ) async {
    await _pump(tester, const ShopHomePage());
    await _scrollTo(tester, find.text('সব দেখুন').first);
    final action = find.text('সব দেখুন').first;
    await tester.ensureVisible(action);
    await _settle(tester);
    await tester.tap(action);
    await _settle(tester);
    expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S01 home shows a retry when the connection is gone', (
    tester,
  ) async {
    await _pump(
      tester,
      const ShopHomePage(),
      source: FixtureShopSource(failure: 'offline'),
    );
    expect(find.text('ইন্টারনেট সংযোগ নেই।'), findsOneWidget);
    expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S02 departments lists a sub-department and opens it', (
    tester,
  ) async {
    await _pump(tester, const ShopDepartmentsPage());
    expect(find.text('অ্যান্টিবায়োটিক'), findsOneWidget);
    await tester.tap(find.text('অ্যান্টিবায়োটিক'));
    await _settle(tester);
    expect(find.text('ছাঁকনি'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S04 search says how short a query may be', (tester) async {
    await _pump(
      tester,
      const ShopSearchPage(),
      source: FixtureShopSource(empty: true),
    );
    expect(find.text('কী খুঁজছেন?'), findsOneWidget);
    expect(find.text('অন্তত দুই অক্ষর লিখুন।'), findsOneWidget);
  });

  testWidgets('S04 search still asks the server after a one-letter pause', (
    tester,
  ) async {
    await _pump(tester, const ShopSearchPage());
    await tester.enterText(find.byType(TextField), 'ভি');
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'ভিটামিন');
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsOneWidget);
  });

  testWidgets('S05 list draws every row, priced or not, with its own stock', (
    tester,
  ) async {
    await _pump(
      tester,
      const ShopListPage(
        query: ShopListQuery(
          title: 'পোষা প্রাণীর খাবার',
          department: 'pet-food',
        ),
      ),
    );
    expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsWidgets);
    expect(find.text('৳\u00A0৪২০'), findsWidgets);
    // A1/A2: a row we do not sell is listed and said so, never priced at ০.
    await _scrollTo(tester, find.text('বিড়ালের ঝুঁটি'));
    expect(find.text('বিড়ালের ঝুঁটি'), findsWidgets);
    expect(find.text('এখন পাওয়া যাচ্ছে না'), findsWidgets);
    expect(find.text('৳\u00A0০'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S07 product switches variant, price and comparison together', (
    tester,
  ) async {
    await _pump(tester, const ShopProductPage(kind: 'PRODUCT', id: 'p1'));
    expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsOneWidget);
    expect(find.text('৳\u00A0৪২০'), findsWidgets);
    await tester.tap(find.text('৫ কেজি'));
    await _settle(tester);
    expect(find.text('৳\u00A0১,৮৫০'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S08 comparison names the other site and offers a report', (
    tester,
  ) async {
    await _pump(tester, const ShopProductPage(kind: 'PRODUCT', id: 'p1'));
    await _scrollTo(tester, find.text('দামের তুলনা'));
    expect(find.text('দামের তুলনা'), findsOneWidget);
    expect(find.text('অন্য সাইট'), findsOneWidget);
    expect(find.text('দাম ভুল? জানান'), findsWidgets);
  });

  testWidgets('S07 add to basket puts the chosen variant in the basket', (
    tester,
  ) async {
    final cart = ShopCart(_preferences);
    await _pump(
      tester,
      const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
      cart: cart,
    );
    await tester.tap(find.text('ঝুড়িতে নিন · ৳\u00A0৪২০'));
    await _settle(tester);
    expect(cart.quantityOf('PRODUCT', 'p1-v1'), 1);
    expect(cart.lines.single.name, 'রাইস ব্র্যান ভিটামিন প্রিমিক্স');
    expect(find.text('ঝুড়িতে যোগ হয়েছে'), findsOneWidget);
  });

  testWidgets(
    'S10 medicine asks for a prescription and offers no basket button',
    (tester) async {
      await _pump(tester, const ShopProductPage(kind: 'MEDICINE', id: 'm1'));
      expect(find.text('প্রেসক্রিপশন দিয়ে কিনুন'), findsWidgets);
      expect(find.text('ঝুড়িতে নিন'), findsNothing);
      await _scrollTo(
        tester,
        find.text('এই ওষুধটি প্রেসক্রিপশন ছাড়া দেওয়া হয় না।'),
      );
      expect(
        find.text('এই ওষুধটি প্রেসক্রিপশন ছাড়া দেওয়া হয় না।'),
        findsOneWidget,
      );
    },
  );

  testWidgets('S09 reviews prints the average and the customer words', (
    tester,
  ) async {
    final source = FixtureShopSource();
    await _pump(
      tester,
      ShopReviewsPage(product: source.productSync('PRODUCT', 'p1')),
    );
    expect(find.text('৪.৬'), findsWidgets);
    expect(find.text('প্যাকেট ভালো ছিল, দামও ঠিক।'), findsOneWidget);
  });

  testWidgets('S11 a prescription reaches the medicines a doctor wrote', (
    tester,
  ) async {
    await _pump(tester, const ShopPrescriptionsListPage());
    expect(find.text('ডা. প্রিভিউ'), findsOneWidget);
    expect(find.text('অ্যান্টিবায়োটিক ইনজেকশন'), findsOneWidget);
    expect(
      find.text(
        'ডাক্তারের লেখা কিছু ওষুধ আমাদের তালিকায় নেই। সেগুলোর বদলে অন্য কিছু দেওয়া হয় না।',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'S11 a withdrawn prescription says so instead of a generic error',
    (tester) async {
      await _pump(
        tester,
        const ShopPrescriptionPage(prescriptionId: 'gone'),
        source: FixtureShopSource(empty: true),
      );
      expect(find.text('প্রেসক্রিপশনটি পাওয়া যায়নি।'), findsOneWidget);
    },
  );

  testWidgets('S12 cart shows the server total and removes with an undo', (
    tester,
  ) async {
    final cart = await _seededCart();
    await _pump(tester, const ShopCartPage(), cart: cart);
    // 2 × 420 = 840, under the free-delivery line, so 60 is added.
    expect(find.text('৳\u00A0৯০০'), findsWidgets);
    await tester.tap(find.text('সরান'));
    await _settle(tester);
    expect(cart.isEmpty, isTrue);
    expect(find.text('ফিরিয়ে আনুন'), findsOneWidget);
    await tester.tap(find.text('ফিরিয়ে আনুন'));
    await _settle(tester);
    expect(cart.count, 2);
  });

  testWidgets('S12 an empty basket says so', (tester) async {
    await _pump(tester, const ShopCartPage());
    expect(find.text('ঝুড়ি খালি'), findsOneWidget);
  });

  testWidgets('S13 checkout places the order and empties the cart', (
    tester,
  ) async {
    final cart = await _seededCart(quantity: 1);
    final source = FixtureShopSource();
    await _pump(
      tester,
      ShopCheckoutPage(quote: source.quoteSync(cart.lines)),
      cart: cart,
    );
    expect(find.text('হাতে পেয়ে টাকা'), findsOneWidget);
    await tester.tap(find.text('অর্ডার করুন'));
    await _settle(tester);
    expect(cart.isEmpty, isTrue);
    // The payment hands over to the tracking page, whose header carries the order number.
    expect(find.textContaining('SH-PREVIEW-0000'), findsWidgets);
  });

  testWidgets('S14 an address is offered before an order can be placed', (
    tester,
  ) async {
    final source = FixtureShopSource(empty: true);
    await _pump(
      tester,
      ShopCheckoutPage(quote: source.quoteSync(const [])),
      source: source,
    );
    expect(find.text('ঠিকানা যোগ করুন'), findsOneWidget);
  });

  testWidgets('S15 order page never prints a full phone number', (
    tester,
  ) async {
    await _pump(tester, const ShopOrderTrackingPage(orderId: 'o2'));
    // The address block with the masked number sits below the timeline.
    await _scrollTo(tester, find.text('01712••••78'));
    expect(find.text('01712••••78'), findsWidgets);
    expect(find.textContaining('01700000000'), findsNothing);
    expect(find.text('পৌঁছে দেওয়া হয়েছে'), findsWidgets);
    // Payment events are worded, never printed as the server's code.
    expect(find.text('টাকা দেওয়া হয়েছে'), findsWidgets);
    expect(find.textContaining('PAYMENT_'), findsNothing);
  });

  testWidgets('S16 my shopping counts what is behind each short cut', (
    tester,
  ) async {
    await _pump(tester, const ShopMyShoppingPage());
    expect(find.text('চলমান অর্ডার'), findsOneWidget);
    expect(find.text('পছন্দের তালিকা'), findsOneWidget);
    expect(find.text('৳\u00A0২৫০'), findsOneWidget);
  });

  testWidgets('S17 orders list switches between all and finished', (
    tester,
  ) async {
    await _pump(tester, const ShopOrdersPage());
    // The active order offers tracking, the delivered one offers buying again.
    expect(find.text('কোথায় আছে দেখুন'), findsOneWidget);
    expect(find.text('আবার কিনুন'), findsOneWidget);
    await tester.tap(find.text('শেষ'));
    await _settle(tester);
    expect(find.text('কোথায় আছে দেখুন'), findsNothing);
    expect(find.text('আবার কিনুন'), findsOneWidget);
  });

  testWidgets('S18 wishlist asks for a sign-in before it asks the server', (
    tester,
  ) async {
    await _pump(tester, const ShopWishlistPage(), signedIn: false);
    expect(find.text('আগে ঢুকুন'), findsOneWidget);
  });

  testWidgets('S18 wishlist keeps an item we no longer sell, and says so', (
    tester,
  ) async {
    await _pump(tester, const ShopWishlistPage());
    expect(find.text('রাইস ব্র্যান ভিটামিন প্রিমিক্স'), findsOneWidget);
    await _scrollTo(
      tester,
      find.text(
        'যেগুলো এখন পাওয়া যাচ্ছে না সেগুলোও এই তালিকায় আছে। শুধু পাওয়া যাওয়া পণ্যই ঝুড়িতে নেওয়া যায়।',
      ),
    );
    expect(
      find.text(
        'যেগুলো এখন পাওয়া যাচ্ছে না সেগুলোও এই তালিকায় আছে। শুধু পাওয়া যাওয়া পণ্যই ঝুড়িতে নেওয়া যায়।',
      ),
      findsOneWidget,
    );
  });

  testWidgets('S19 coupons separate the usable from the dead', (tester) async {
    await _pump(tester, const ShopCouponsPage(subtotal: 420));
    expect(find.text('PREVIEW50'), findsOneWidget);
    expect(find.text('OLD100'), findsOneWidget);
    expect(find.text('আর চলে না'), findsOneWidget);
    expect(find.text('মেয়াদ শেষ হয়েছে।'), findsOneWidget);
  });

  testWidgets('S20 a review needs a star before it can be sent', (
    tester,
  ) async {
    final source = FixtureShopSource();
    await _pump(
      tester,
      ShopWriteReviewPage(
        item: source.sampleDeliveredItem,
        orderNo: 'SH-PREVIEW-0000',
      ),
    );
    // With no star the send is refused in words rather than silently.
    await tester.tap(find.text('মতামত জমা দিন'));
    await _settle(tester);
    expect(find.text('কত তারা দেবেন বেছে নিন।'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);

    await tester.tap(find.byTooltip('৫ তারা'));
    await _settle(tester);
    expect(find.byIcon(Icons.star), findsNWidgets(5));
  });

  testWidgets('S21 return offers only the reasons the server takes', (
    tester,
  ) async {
    final source = FixtureShopSource();
    await _pump(
      tester,
      ShopReturnPage(
        item: source.sampleDeliveredItem,
        orderNo: 'SH-PREVIEW-0000',
      ),
    );
    for (final reason in shopReturnReasons) {
      expect(
        find.text(shopReturnReasonName(reason, true)),
        findsOneWidget,
        reason: '$reason is not offered',
      );
    }
  });

  testWidgets('S22 the returns list prints the decision and the reason', (
    tester,
  ) async {
    await _pump(tester, const ShopReturnsListPage());
    expect(find.text('ভাঙা বা নষ্ট'), findsOneWidget);
    expect(find.text('আবেদন জমা হয়েছে'), findsOneWidget);
  });

  test('server status codes are never printed to the customer', () {
    // PENDING is what the server really stores for a fresh return request.
    for (final code in ['PENDING', 'REQUESTED', 'APPROVED', 'REJECTED']) {
      expect(shopReturnStatusName(code, true), isNot(code));
      expect(shopReturnStatusName(code, false), isNot(code));
    }
    for (final code in ['PAYMENT_PAID', 'PAYMENT_FAILED', 'REFUNDED']) {
      expect(shopOrderStatusName(code, true), isNot(code));
    }
  });

  for (final width in [320.0, 360.0, 393.0, 480.0]) {
    final pages = <String, Widget Function()>{
      'S01 home': () => const ShopHomePage(),
      'S05 list': () => const ShopListPage(query: ShopListQuery(title: 'সব')),
      'S07 product': () => const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
      'S12 cart': () => const ShopCartPage(),
      'S17 orders': () => const ShopOrdersPage(),
    };
    for (final entry in pages.entries) {
      testWidgets('${entry.key} fits at ${width.toInt()} dp with 1.3 text', (
        tester,
      ) async {
        await _pump(
          tester,
          entry.value(),
          cart: await _seededCart(),
          textScale: 1.3,
          size: Size(width, 900),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
