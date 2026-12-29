import 'package:material_ui/material_ui.dart';

import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// S12 — the basket. Quantities, remove with undo, a coupon, and every figure from the server's
/// quote rather than from the phone.
class ShopCartPage extends StatefulWidget {
  const ShopCartPage({super.key});

  @override
  State<ShopCartPage> createState() => _ShopCartPageState();
}

class _ShopCartPageState extends State<ShopCartPage> {
  ShopLoad<ShopQuote>? _quote;
  String? _couponCode;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_quote != null) return;
    _quote = ShopLoad(_fetch);
    _reload();
  }

  Future<ShopQuote> _fetch() {
    final session = ShopScope.read(context);
    final cart = session.cart;
    if (cart.isEmpty) {
      return Future.value(
        const ShopQuote(
          lines: [],
          subtotalBdt: 0,
          discountBdt: 0,
          deliveryBdt: 0,
          totalBdt: 0,
          coupon: null,
          deliveryFeeBdt: null,
          freeDeliveryOverBdt: null,
          freeDeliveryApplied: false,
          paymentMethods: [],
          blocked: [],
        ),
      );
    }
    return session.source.quote(cart.lines, couponCode: _couponCode);
  }

  Future<void> _reload() async {
    setState(() => _busy = true);
    await _quote!.run();
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _quote?.dispose();
    super.dispose();
  }

  Future<void> _remove(ShopCartLine line) async {
    final session = ShopScope.read(context);
    final text = session.text;
    final removed = await session.cart.remove(line);
    await _reload();
    if (removed == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            text('${removed.name ?? 'পণ্যটি'} সরানো হয়েছে।', 'Removed.'),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: text('ফিরিয়ে আনুন', 'Undo'),
            onPressed: () async {
              await session.cart.restore(removed);
              await _reload();
            },
          ),
        ),
      );
  }

  Future<void> _applyCoupon() async {
    final session = ShopScope.read(context);
    final text = session.text;
    final controller = TextEditingController(text: _couponCode ?? '');
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('কুপন কোড', 'Coupon code')),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: text('কোড লিখুন', 'Enter the code'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: Text(text('সরান', 'Remove')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(text('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(text('লাগান', 'Apply')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return;
    setState(() => _couponCode = code.isEmpty ? null : code);
    await _reload();
    if (!mounted) return;
    final failure = _quote?.failure;
    if (failure != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text.bengali ? failure.bn : failure.en),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (_quote?.value?.coupon != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text('কুপন লাগানো হয়েছে।', 'Coupon applied.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final cart = session.cart;
    return AnimatedBuilder(
      animation: Listenable.merge([cart, _quote!]),
      builder: (context, _) {
        final quote = _quote!.value;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              cart.isEmpty
                  ? text('ঝুড়ি', 'Basket')
                  : text(
                      'ঝুড়ি (${shopNumber(cart.count)})',
                      'Basket (${cart.count})',
                    ),
            ),
          ),
          body: cart.isEmpty
              ? _empty(context, text)
              : _body(context, text, quote),
          bottomNavigationBar: cart.isEmpty || quote == null
              ? null
              : _bottom(context, text, quote),
        );
      },
    );
  }

  Widget _empty(BuildContext context, ShopText text) => Center(
    child: ShopEmptyState(
      icon: Icons.shopping_basket_outlined,
      title: text('ঝুড়ি খালি', 'Your basket is empty'),
      body: text('দোকান থেকে পণ্য বেছে নিন।', 'Pick something from the shop.'),
      actionLabel: text('দোকানে যান', 'Go to shop'),
      onAction: () => Navigator.of(context).pop(),
    ),
  );

  Widget _body(BuildContext context, ShopText text, ShopQuote? quote) {
    final theme = Theme.of(context);
    final session = ShopScope.of(context);
    final lines = quote?.lines ?? const <ShopQuoteLine>[];
    if (_quote!.showsSkeleton || quote == null) {
      return const Padding(
        padding: EdgeInsets.all(ShopSpace.gutter),
        child: Column(
          children: [
            ShopSkeleton(height: 88),
            SizedBox(height: ShopSpace.md),
            ShopSkeleton(height: 88),
            SizedBox(height: ShopSpace.md),
            ShopSkeleton(height: 180),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.only(bottom: ShopSpace.xl),
        children: [
          for (final line in lines)
            _CartRow(
              line: line,
              text: text,
              onQuantity: (value) async {
                await session.cart.setQuantity(
                  session.cart.lines.firstWhere(
                    (row) =>
                        row.kind == line.kind &&
                        row.variantId == line.variantId,
                  ),
                  value,
                );
                await _reload();
              },
              onRemove: () => _remove(
                session.cart.lines.firstWhere(
                  (row) =>
                      row.kind == line.kind && row.variantId == line.variantId,
                ),
              ),
              onOpen: line.catalogId.isEmpty
                  ? null
                  : () => ShopNav.product(context, line.kind, line.catalogId),
            ),
          for (final reason in quote.blocked)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ShopSpace.gutter,
                0,
                ShopSpace.gutter,
                ShopSpace.sm,
              ),
              child: Container(
                padding: const EdgeInsets.all(ShopSpace.md),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: ShopSpace.sm),
                    Expanded(
                      child: Text(
                        shopBlockedText(reason, text),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.md,
              ShopSpace.gutter,
              0,
            ),
            child: InkWell(
              onTap: _applyCoupon,
              borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              child: Container(
                padding: const EdgeInsets.all(ShopSpace.md),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_offer_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: ShopSpace.sm),
                    Expanded(
                      child: Text(
                        quote.coupon?.code ?? text('কুপন কোড', 'Coupon code'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.lg,
              ShopSpace.gutter,
              0,
            ),
            child: _totals(context, text, quote),
          ),
        ],
      ),
    );
  }

  Widget _totals(BuildContext context, ShopText text, ShopQuote quote) {
    final theme = Theme.of(context);
    Widget row(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: ShopSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          Text(
            value,
            style: strong
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
    return Column(
      children: [
        row(
          text('পণ্যের দাম', 'Items'),
          shopTaka(quote.subtotalBdt, bengali: text.bengali),
        ),
        if (quote.discountBdt > 0)
          row(
            quote.coupon?.code ?? text('ছাড়', 'Discount'),
            '-${shopTaka(quote.discountBdt, bengali: text.bengali)}',
          ),
        row(
          quote.freeDeliveryApplied
              ? text('ডেলিভারি (ফ্রি)', 'Delivery (free)')
              : text('ডেলিভারি', 'Delivery'),
          quote.freeDeliveryApplied
              ? shopTaka(0, bengali: text.bengali)
              : shopTaka(quote.deliveryBdt, bengali: text.bengali),
        ),
        const Divider(),
        row(
          text('মোট', 'Total'),
          shopTaka(quote.totalBdt, bengali: text.bengali),
          strong: true,
        ),
      ],
    );
  }

  Widget _bottom(BuildContext context, ShopText text, ShopQuote quote) {
    final blocked = quote.blocked.where(
      (reason) => reason.code != 'PRESCRIPTION_REQUIRED',
    );
    final canPay = blocked.isEmpty && quote.lines.isNotEmpty;
    return ShopBottomBar(
      text: text,
      total: quote.totalBdt,
      totalLabel: text('মোট', 'Total'),
      children: [
        const SizedBox(width: ShopSpace.md),
        Expanded(
          child: ShopPrimaryButton(
            label: _busy
                ? text('হিসাব হচ্ছে…', 'Calculating…')
                : text('এগিয়ে যান', 'Continue'),
            busy: _busy,
            onPressed: canPay
                ? () async {
                    await ShopNav.checkout(
                      context,
                      quote: quote,
                      couponCode: _couponCode,
                    );
                    if (mounted) await _reload();
                  }
                : null,
          ),
        ),
      ],
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({
    required this.line,
    required this.text,
    required this.onQuantity,
    required this.onRemove,
    required this.onOpen,
  });

  final ShopQuoteLine line;
  final ShopText text;
  final ValueChanged<int> onQuantity;
  final VoidCallback onRemove;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.md,
        ShopSpace.gutter,
        0,
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: onOpen,
                child: ShopPhoto(photo: line.photo, size: 72),
              ),
              const SizedBox(width: ShopSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
                    ),
                    if (line.pack != null)
                      Text(
                        line.pack!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (!line.available)
                      Text(
                        shopStockText(line.stock, text),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                    const SizedBox(height: ShopSpace.xs),
                    Row(
                      children: [
                        ShopPriceTag(priceBdt: line.unitPriceBdt, text: text),
                        const Spacer(),
                        Text(
                          shopTaka(line.lineTotalBdt, bengali: text.bengali),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              ShopQuantityStepper(
                quantity: line.quantity,
                onChanged: onQuantity,
                max: 20,
                text: text,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(text('সরান', 'Remove')),
              ),
            ],
          ),
          const Divider(height: ShopSpace.lg),
        ],
      ),
    );
  }
}
