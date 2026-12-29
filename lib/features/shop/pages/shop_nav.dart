import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../main.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_drawer.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_account_pages.dart';
import 'shop_addresses_page.dart';
import 'shop_cart_page.dart';
import 'shop_checkout_page.dart';
import 'shop_departments_page.dart';
import 'shop_list_page.dart';
import 'shop_order_pages.dart';
import 'shop_prescription_page.dart';
import 'shop_product_page.dart';
import 'shop_search_page.dart';

/// Every way one shop screen opens another. One place, so a route is never half-wired.
abstract final class ShopNav {
  /// The session is read under the screen that opens the route, because a route builder's own
  /// context sits above that screen's `ShopScope` and would not find it. D3: every page the shop
  /// opens is its own route under the same drawer, except checkout and payment.
  static Future<void> _push(
    BuildContext context,
    Widget page, {
    bool drawer = true,
  }) {
    final session = ShopScope.of(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScope(
          session: session,
          child: drawer ? ShopDrawerScaffold(child: page) : page,
        ),
      ),
    );
  }

  /// The pushed page keeps the session of the screen that opened it.
  static Future<void> search(BuildContext context) =>
      _push(context, const ShopSearchPage());

  static Future<void> departments(BuildContext context) =>
      _push(context, const ShopDepartmentsPage());

  static Future<void> animal(BuildContext context, String animal) =>
      _push(context, ShopAnimalPage(animal: animal));

  static Future<void> departmentList(
    BuildContext context,
    String department,
    String title, {
    String? sub,
    String? animal,
  }) => _push(
    context,
    ShopListPage(
      query: ShopListQuery(
        department: department,
        sub: sub,
        animal: animal,
        title: title,
      ),
    ),
  );

  static Future<void> list(
    BuildContext context, {
    String? title,
    ShopListQuery? query,
  }) =>
      _push(context, ShopListPage(query: query ?? ShopListQuery(title: title)));

  static Future<void> product(BuildContext context, String kind, String id) =>
      _push(context, ShopProductPage(kind: kind, id: id));

  static Future<void> reviews(BuildContext context, ShopProduct product) =>
      _push(context, ShopReviewsPage(product: product));

  /// C11: the "added to your basket" message belongs to the page it was raised on and never follows
  /// the customer into the basket or the checkout.
  static Future<void> cart(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    return _push(context, const ShopCartPage());
  }

  static Future<void> checkout(
    BuildContext context, {
    required ShopQuote quote,
    String? couponCode,
  }) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    return _push(
      context,
      ShopCheckoutPage(quote: quote, couponCode: couponCode),
      // D3: an order in progress has no drawer, so nothing leads away from the payment.
      drawer: false,
    );
  }

  static Future<void> addresses(BuildContext context) =>
      _push(context, const ShopAddressesPage(pickOnly: false));

  static Future<String?> pickAddress(BuildContext context) {
    final session = ShopScope.of(context);
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ShopScope(
          session: session,
          child: const ShopAddressesPage(pickOnly: true),
        ),
      ),
    );
  }

  static Future<void> myShopping(BuildContext context) =>
      _push(context, const ShopMyShoppingPage());

  static Future<void> orders(BuildContext context, {String tab = 'all'}) =>
      _push(context, ShopOrdersPage(tab: tab));

  static Future<void> order(BuildContext context, String id) =>
      _push(context, ShopOrderTrackingPage(orderId: id));

  static Future<void> wishlist(BuildContext context) =>
      _push(context, const ShopWishlistPage());

  static Future<void> coupons(BuildContext context, {double subtotal = 0}) =>
      _push(context, ShopCouponsPage(subtotal: subtotal));

  static Future<void> prescription(BuildContext context, String id) =>
      _push(context, ShopPrescriptionPage(prescriptionId: id));

  /// D2: "প্রেসক্রিপশনের ওষুধ" — the prescriptions a doctor issued. With only one, that page opens
  /// straight away.
  static Future<void> prescriptions(BuildContext context) =>
      _push(context, const ShopPrescriptionsListPage());

  static Future<void> writeReview(
    BuildContext context, {
    required ShopOrderItem item,
    required String orderNo,
  }) => _push(context, ShopWriteReviewPage(item: item, orderNo: orderNo));

  static Future<void> returnItem(
    BuildContext context, {
    required ShopOrderItem item,
    required String orderNo,
  }) => _push(context, ShopReturnPage(item: item, orderNo: orderNo));

  /// The short cuts on S01 and S16.
  static Future<void> shortcut(BuildContext context, String key) =>
      switch (key) {
        'orders' => orders(context),
        'reorder' => orders(context, tab: 'finished'),
        'wishlist' => wishlist(context),
        'coupons' => coupons(context),
        'returns' => _push(context, const ShopReturnsListPage()),
        'addresses' => addresses(context),
        _ => myShopping(context),
      };

  /// Sign-in is asked where it is needed, and the customer comes back to the same screen.
  static Future<bool> requireSignIn(BuildContext context) async {
    final session = ShopScope.read(context);
    if (session.signedIn) return true;
    final navigator = Navigator.of(context);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => AuthScreen(controller: session.app),
      ),
    );
    // The controller is the live session, so its user is read after the screen closes.
    return session.app.user != null;
  }

  /// One tap from a list or a sheet: quantity goes to the phone's cart and the toast says so.
  static Future<void> addToCart(
    BuildContext context, {
    required ShopItem item,
    int quantity = 1,
  }) async {
    final session = ShopScope.read(context);
    final text = session.text;
    await session.cart.put(
      kind: item.kind,
      variantId: item.variantId,
      quantity: session.cart.quantityOf(item.kind, item.variantId) + quantity,
      name: item.name,
      pack: item.pack,
      photo: item.photo,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text('ঝুড়িতে যোগ হয়েছে', 'Added to your basket')),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          action: SnackBarAction(
            label: text('ঝুড়ি দেখুন', 'View basket'),
            onPressed: () => cart(context),
          ),
        ),
      );
  }

  /// The stepper on a card: `0` takes the line out of the basket.
  static Future<void> setCartQuantity(
    BuildContext context, {
    required ShopItem item,
    required int quantity,
  }) => ShopScope.read(context).cart.put(
    kind: item.kind,
    variantId: item.variantId,
    quantity: quantity,
    name: item.name,
    pack: item.pack,
    photo: item.photo,
  );

  /// C5: a guest is asked to sign in, and the item is saved once they are.
  static Future<void> toggleWishlist(
    BuildContext context, {
    required ShopItem item,
  }) async {
    final session = ShopScope.read(context);
    if (!session.signedIn && !await requireSignIn(context)) return;
    if (!context.mounted) return;
    await shopGuard(
      context,
      () => session.wishlist.toggleSaved(item.kind, item.variantId),
    );
    if (!context.mounted || !session.signedIn) return;
    if (session.wishlist.isSaved(item.kind, item.variantId)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              session.text(
                'পছন্দের তালিকায় রাখা হলো',
                'Saved to your wishlist',
              ),
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  /// C6: "এলে জানাবেন". Works for a row without our price too, which is the whole point.
  static Future<void> notifyMe(
    BuildContext context, {
    required ShopItem item,
  }) async {
    final session = ShopScope.read(context);
    if (!session.signedIn && !await requireSignIn(context)) return;
    if (!context.mounted) return;
    final done = await shopGuard(
      context,
      () => session.wishlist.setAlert(item.kind, item.variantId),
    );
    if (!done || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            session.text(
              'পণ্যটি এলে জানানো হবে',
              'We will tell you when it is here',
            ),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  /// C4: the one card, fully wired. Every grid, shelf and wishlist row calls this, so the heart, the
  /// button and the quantity all behave the same on every screen.
  static Widget productCard(
    BuildContext context,
    ShopItem item, {
    double? savingsBdt,
    VoidCallback? onChooseVariant,
    VoidCallback? onPrescription,
  }) {
    final session = ShopScope.of(context);
    if (session.signedIn && !session.wishlist.loaded) {
      unawaited(session.wishlist.load());
    }
    return AnimatedBuilder(
      animation: Listenable.merge([session.cart, session.wishlist]),
      builder: (context, _) => ShopProductTile(
        item: item,
        text: session.text,
        saved: session.wishlist.isSaved(item.kind, item.variantId),
        notified: session.wishlist.isAlerted(item.kind, item.variantId),
        quantity: session.cart.quantityOf(item.kind, item.variantId),
        savingsBdt: savingsBdt,
        onTap: () => product(context, item.kind, item.id),
        onAdd: () => addToCart(context, item: item),
        onQuantity: (quantity) =>
            setCartQuantity(context, item: item, quantity: quantity),
        onWishlist: () => toggleWishlist(context, item: item),
        onNotify: () => notifyMe(context, item: item),
        onChooseVariant:
            onChooseVariant ?? () => product(context, item.kind, item.id),
        onPrescription:
            onPrescription ?? () => product(context, item.kind, item.id),
      ),
    );
  }
}

/// Re-provides the session to a pushed route, which is built outside the page that opened it.
/// The bag with its count, for any screen's app bar.
class ShopCartAction extends StatelessWidget {
  const ShopCartAction({super.key});

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final count = session.cart.count;
    return IconButton(
      onPressed: () => ShopNav.cart(context),
      tooltip: session.text('ঝুড়ি', 'Basket'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(shopNumber(count, bengali: session.text.bengali)),
        child: const Icon(Icons.shopping_bag_outlined),
      ),
    );
  }
}
