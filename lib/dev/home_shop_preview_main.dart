import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/auth/auth_models.dart';
import '../features/shop/pages/shop_account_pages.dart';
import '../features/shop/pages/shop_addresses_page.dart';
import '../features/shop/pages/shop_cart_page.dart';
import '../features/shop/pages/shop_checkout_page.dart';
import '../features/shop/pages/shop_departments_page.dart';
import '../features/shop/pages/shop_home_page.dart';
import '../features/shop/pages/shop_list_page.dart';
import '../features/shop/pages/shop_order_pages.dart';
import '../features/shop/pages/shop_prescription_page.dart';
import '../features/shop/pages/shop_product_page.dart';
import '../features/shop/pages/shop_search_page.dart';
import '../features/shop/state/shop_state.dart';
import '../main.dart';
import 'shop_fixtures.dart';

/// The shop without a backend: every screen, drawn from `FixtureShopSource`.
///
/// ```text
/// flutter run -t lib/dev/home_shop_preview_main.dart
/// flutter run -t lib/dev/home_shop_preview_main.dart --dart-define=SCENE=12-cart:empty
/// flutter run -t lib/dev/home_shop_preview_main.dart --dart-define=SCENE=01-home:offline
/// ```
///
/// The suffix is `empty` (no rows), `offline` (no connection) or `server` (a 500). No argument
/// shows the index of every screen.
const _sceneArg = String.fromEnvironment('SCENE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final controller = AppController(preferences);
  controller.user = const AuthUser(
    id: 'preview',
    name: 'প্রিভিউ ব্যবহারকারী',
    phone: '01700000000',
  );
  final cart = ShopCart(preferences);
  await cart.load();
  if (cart.isEmpty) {
    await cart.put(
      kind: 'PRODUCT',
      variantId: 'p1-v1',
      quantity: 2,
      name: 'রাইস ব্র্যান ভিটামিন প্রিমিক্স',
      pack: '১ কেজি',
    );
  }
  runApp(_ShopPreviewApp(controller: controller, cart: cart, scene: _sceneArg));
}

class _ShopPreviewApp extends StatelessWidget {
  const _ShopPreviewApp({
    required this.controller,
    required this.cart,
    required this.scene,
  });

  final AppController controller;
  final ShopCart cart;
  final String scene;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Shop preview',
    theme: PraniDoctorUserApp.themeFor(Brightness.light),
    darkTheme: PraniDoctorUserApp.themeFor(Brightness.dark),
    home: scene.isEmpty
        ? _SceneIndex(controller: controller, cart: cart)
        : _Scene(controller: controller, cart: cart, scene: scene),
  );
}

/// One row per screen, so nothing is reachable only by a tap chain.
const Map<String, String> _screens = {
  '01-home': 'S01 Home & shop',
  '02-departments': 'S02 Departments',
  '03-animal': 'S03 Animal',
  '04-search': 'S04 Search',
  '05-list': 'S05 Department list',
  '06-filters': 'S06 Filters (via S05)',
  '07-product': 'S07 Product',
  '08-compare': 'S08 Comparison (in S07)',
  '09-reviews': 'S09 Reviews',
  '10-medicine': 'S10 Medicine',
  '11-prescription': 'S11 Prescription',
  '11-prescriptions': 'S11 Prescription list',
  '12-cart': 'S12 Cart',
  '13-checkout': 'S13 Checkout',
  '14-addresses': 'S14 Addresses',
  '15-order': 'S15 Order tracking',
  '16-myshopping': 'S16 My shopping',
  '17-orders': 'S17 My orders',
  '18-wishlist': 'S18 Wishlist',
  '19-coupons': 'S19 Coupons',
  '20-review': 'S20 Write a review',
  '21-return': 'S21 Ask to return',
  '22-returns': 'Returns list',
};

const _variants = ['default', 'empty', 'offline', 'server'];

class _SceneIndex extends StatelessWidget {
  const _SceneIndex({required this.controller, required this.cart});

  final AppController controller;
  final ShopCart cart;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shop scenes')),
    body: ListView(
      children: [
        for (final entry in _screens.entries)
          for (final variant in _variants)
            ListTile(
              dense: true,
              title: Text(
                variant == 'default'
                    ? '${entry.key} · ${entry.value}'
                    : '${entry.key}:$variant',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _Scene(
                    controller: controller,
                    cart: cart,
                    scene: variant == 'default'
                        ? entry.key
                        : '${entry.key}:$variant',
                  ),
                ),
              ),
            ),
      ],
    ),
  );
}

class _Scene extends StatelessWidget {
  const _Scene({
    required this.controller,
    required this.cart,
    required this.scene,
  });

  final AppController controller;
  final ShopCart cart;
  final String scene;

  @override
  Widget build(BuildContext context) {
    final parts = scene.split(':');
    final id = parts.first;
    final variant = parts.length > 1 ? parts[1] : 'default';
    final source = FixtureShopSource(
      empty: variant == 'empty',
      failure: variant == 'offline' || variant == 'server' ? variant : null,
    );
    return ShopScope(
      session: ShopSession(source: source, app: controller, cart: cart),
      child: _page(id, source),
    );
  }

  Widget _page(String id, FixtureShopSource source) => switch (id) {
    '01-home' => const ShopHomePage(),
    '02-departments' => const ShopDepartmentsPage(),
    '03-animal' => const ShopAnimalPage(animal: 'pet'),
    '04-search' => const ShopSearchPage(),
    '05-list' => const ShopListPage(
      query: ShopListQuery(title: 'পোষা প্রাণীর খাবার', department: 'pet-food'),
    ),
    '06-filters' => const ShopListPage(query: ShopListQuery(title: 'সব পণ্য')),
    '07-product' => const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
    '08-compare' => const ShopProductPage(kind: 'PRODUCT', id: 'p1'),
    '09-reviews' => ShopReviewsPage(
      product: source.productSync('PRODUCT', 'p1'),
    ),
    '10-medicine' => const ShopProductPage(kind: 'MEDICINE', id: 'm1'),
    '11-prescription' => const ShopPrescriptionPage(prescriptionId: 'rx1'),
    '11-prescriptions' => const ShopPrescriptionsListPage(),
    '12-cart' => const ShopCartPage(),
    '13-checkout' => ShopCheckoutPage(quote: source.quoteSync(cart.lines)),
    '14-addresses' => const ShopAddressesPage(),
    '15-order' => const ShopOrderTrackingPage(orderId: 'o2'),
    '16-myshopping' => const ShopMyShoppingPage(),
    '17-orders' => const ShopOrdersPage(),
    '18-wishlist' => const ShopWishlistPage(),
    '19-coupons' => ShopCouponsPage(subtotal: 420),
    '20-review' => ShopWriteReviewPage(
      item: source.sampleDeliveredItem,
      orderNo: 'SH-PREVIEW-0000',
    ),
    '21-return' => ShopReturnPage(
      item: source.sampleDeliveredItem,
      orderNo: 'SH-PREVIEW-0000',
    ),
    '22-returns' => const ShopReturnsListPage(),
    _ => Scaffold(
      appBar: AppBar(title: const Text('Unknown scene')),
      body: Center(child: Text('No screen called $id')),
    ),
  };
}
