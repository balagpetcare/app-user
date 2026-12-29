import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/shop/state/shop_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ShopCart> _cart([Map<String, Object> seed = const {}]) async {
  SharedPreferences.setMockInitialValues(seed);
  final preferences = await SharedPreferences.getInstance();
  final cart = ShopCart(preferences);
  await cart.load();
  return cart;
}

void main() {
  test('an added line is stored and counted', () async {
    final cart = await _cart();
    await cart.put(
      kind: 'PRODUCT',
      variantId: 'p1-v1',
      quantity: 2,
      name: 'পণ্য',
      pack: '১ কেজি',
    );
    expect(cart.count, 2);
    expect(cart.quantityOf('PRODUCT', 'p1-v1'), 2);
    expect(cart.lines.single.name, 'পণ্য');
  });

  test('putting the same variant again replaces the quantity', () async {
    final cart = await _cart();
    await cart.put(kind: 'PRODUCT', variantId: 'v1', quantity: 1);
    await cart.put(kind: 'PRODUCT', variantId: 'v1', quantity: 5);
    expect(cart.lines, hasLength(1));
    expect(cart.count, 5);
  });

  test('product and medicine with the same id are two lines', () async {
    final cart = await _cart();
    await cart.put(kind: 'PRODUCT', variantId: 'x', quantity: 1);
    await cart.put(kind: 'MEDICINE', variantId: 'x', quantity: 1);
    expect(cart.lines, hasLength(2));
  });

  test('a quantity over the cap is clamped, and zero drops the line', () async {
    final cart = await _cart();
    await cart.put(kind: 'PRODUCT', variantId: 'v1', quantity: 99);
    expect(cart.count, ShopCart.maxQuantity);
    await cart.put(kind: 'PRODUCT', variantId: 'v1', quantity: 0);
    expect(cart.isEmpty, isTrue);
  });

  test('removing hands back the line and restore puts it back', () async {
    final cart = await _cart();
    await cart.put(
      kind: 'PRODUCT',
      variantId: 'v1',
      quantity: 3,
      name: 'পণ্য',
      pack: '৫০০ গ্রাম',
    );
    final removed = await cart.remove(cart.lines.single);
    expect(removed, isNotNull);
    expect(cart.isEmpty, isTrue);
    await cart.restore(removed!);
    expect(cart.count, 3);
    expect(cart.lines.single.pack, '৫০০ গ্রাম');
  });

  test('the cart survives a restart of the phone', () async {
    final first = await _cart();
    await first.put(kind: 'MEDICINE', variantId: 'm1-v1', quantity: 2);
    final saved = await SharedPreferences.getInstance();
    final second = ShopCart(saved);
    await second.load();
    expect(second.quantityOf('MEDICINE', 'm1-v1'), 2);
  });

  test('a cart written by an older build is dropped, not crashed on', () async {
    final cart = await _cart({'shop.cart.v1': 'not json at all'});
    expect(cart.isEmpty, isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('shop.cart.v1'), isNull);
  });

  test('a stored line without a variant id is ignored', () async {
    final cart = await _cart({
      'shop.cart.v1':
          '[{"kind":"PRODUCT","variantId":"","quantity":2},'
          '{"kind":"PRODUCT","variantId":"v2","quantity":1}]',
    });
    expect(cart.lines, hasLength(1));
    expect(cart.lines.single.variantId, 'v2');
  });
}
