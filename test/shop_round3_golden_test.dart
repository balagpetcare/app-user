/// H3: the round-3 pictures, one run. Every target picture R1 to R7 is rendered at 390 dp in light
/// Bengali, plus the basket, the checkout and H01, and R1 and R3 again at 320 dp with 1.3 text.
///
/// The files land in `app-user/home-shop/screenshots/round3/`. Run once with
/// `flutter test test/shop_round3_golden_test.dart --update-goldens`; after that the same command
/// without `--update-goldens` fails if a screen drifts away from its picture.
@Tags(['golden'])
library;

import 'dart:io';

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

const _dir = '../home-shop/screenshots/round3';

/// The Material icons font lives beside the test runner, not in the app bundle.
File _materialFont() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    for (final suffix in [
      'material_fonts/materialicons-regular.otf',
      'artifacts/material_fonts/materialicons-regular.otf',
    ]) {
      final file = File('${dir.path}/$suffix');
      if (file.existsSync()) return file;
    }
    if (dir.parent.path == dir.path) throw StateError('Material font missing');
    dir = dir.parent;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }
}

Future<ShopSession> _session({bool signedIn = true, ShopCart? cart}) async {
  final controller = AppController(_preferences);
  if (signedIn) {
    controller.user = const AuthUser(
      id: 'preview',
      name: 'প্রিভিউ ব্যবহারকারী',
      phone: '01700000000',
    );
  }
  return ShopSession(
    source: FixtureShopSource(),
    app: controller,
    cart: cart ?? ShopCart(_preferences),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future<ByteData>.value(
            ByteData.sublistView(_materialFont().readAsBytesSync()),
          ),
        ))
        .load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });

  Future<void> shot(
    WidgetTester tester,
    Widget page,
    String name, {
    double width = 390,
    double height = 844,
    double textScale = 1,
    bool signedIn = true,
    ShopCart? cart,
    Future<void> Function(WidgetTester)? after,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await _session(signedIn: signedIn, cart: cart);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
        ),
        // The boundary sits above the MaterialApp, so a route pushed on top (the photo viewer) is
        // inside the picture as well.
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: PraniDoctorUserApp.themeFor(Brightness.light),
            home: ShopScope(session: session, child: page),
          ),
        ),
      ),
    );
    await _settle(tester);
    if (after != null) await after(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(boundary),
      matchesGoldenFile('$_dir/$name.png'),
    );
  }

  testWidgets('R1 the shop front page', (tester) async {
    await shot(tester, const ShopHomePage(), 'R1-shop-home-390-light-bn');
  });

  testWidgets('R1 at 320 dp with 1.3 text', (tester) async {
    await shot(
      tester,
      const ShopHomePage(),
      'R1-shop-home-320-light-bn-1.3',
      width: 320,
      textScale: 1.3,
    );
  });

  testWidgets('R2 a department page', (tester) async {
    await shot(
      tester,
      const ShopListPage(
        query: ShopListQuery(title: 'ওষুধ', department: 'medicine'),
      ),
      'R2-department-390-light-bn',
    );
  });

  testWidgets('R3 one product', (tester) async {
    await shot(
      tester,
      const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
      'R3-product-390-light-bn',
    );
  });

  testWidgets('R3 at 320 dp with 1.3 text', (tester) async {
    await shot(
      tester,
      const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
      'R3-product-320-light-bn-1.3',
      width: 320,
      textScale: 1.3,
    );
  });

  testWidgets('R4 the full-screen viewer', (tester) async {
    await shot(
      tester,
      const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
      'R4-photo-viewer-390-light-bn',
      after: (tester) async {
        await tester.tap(find.byType(PageView).first);
        await _settle(tester);
      },
    );
  });

  testWidgets('R5 a new address', (tester) async {
    await shot(tester, const ShopAddressFormPage(), 'R5-address-390-light-bn');
  });

  testWidgets('R6 the same address with the Dhaka city and ward', (
    tester,
  ) async {
    await shot(
      tester,
      const ShopAddressFormPage(),
      'R6-address-dhaka-city-390-light-bn',
      after: (tester) async {
        await tester.tap(find.text('বিভাগ'));
        await _settle(tester);
        await tester.tap(find.text('ঢাকা').last);
        await _settle(tester);
        await tester.tap(find.text('জেলা'));
        await _settle(tester);
        await tester.tap(find.text('ঢাকা').last);
        await _settle(tester);
        await tester.tap(find.text('উপজেলা'));
        await _settle(tester);
        await tester.tap(find.text('ঢাকা উত্তর সিটি'));
        await _settle(tester);
      },
    );
  });

  testWidgets('R7 the shop drawer', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await _session();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: PraniDoctorUserApp.themeFor(Brightness.light),
          home: RepaintBoundary(
            key: boundary,
            child: ShopScope(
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
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(boundary),
      matchesGoldenFile('$_dir/R7-shop-drawer-390-light-bn.png'),
    );
  });

  testWidgets('the basket', (tester) async {
    final cart = ShopCart(_preferences);
    await cart.load();
    await cart.put(
      kind: 'PRODUCT',
      variantId: 'p1-v1',
      quantity: 2,
      name: 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
      pack: '১ কেজি',
    );
    await shot(tester, const ShopCartPage(), 'basket-390-light-bn', cart: cart);
  });

  testWidgets('the checkout', (tester) async {
    final cart = ShopCart(_preferences);
    await cart.load();
    await cart.put(
      kind: 'PRODUCT',
      variantId: 'p1-v1',
      quantity: 1,
      name: 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
      pack: '১ কেজি',
    );
    final quote = FixtureShopSource().quoteSync(cart.lines);
    await shot(
      tester,
      ShopCheckoutPage(quote: quote),
      'checkout-390-light-bn',
      cart: cart,
    );
  });
}
