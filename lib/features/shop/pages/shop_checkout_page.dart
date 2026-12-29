import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart';
import '../data/shop_api.dart';
import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';
import 'shop_order_pages.dart';
import 'shop_payment.dart';

/// S13 — address, note, payment method and the total the server will charge. The main button is
/// disabled while the order is being sent, and an uncertain result is resolved with the same
/// idempotency key before anything is retried.
class ShopCheckoutPage extends StatefulWidget {
  const ShopCheckoutPage({required this.quote, this.couponCode, super.key});

  final ShopQuote quote;
  final String? couponCode;

  @override
  State<ShopCheckoutPage> createState() => _ShopCheckoutPageState();
}

class _ShopCheckoutPageState extends State<ShopCheckoutPage> {
  /// One key for this screen, so a retry after a dropped reply returns the same order.
  final String _idempotencyKey =
      'shop-${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(Object())}';
  final TextEditingController _note = TextEditingController();
  ShopLoad<List<ShopAddress>>? _addresses;
  String? _addressId;
  String? _method;
  bool _sending = false;
  String? _error;
  bool _uncertain = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_addresses != null) return;
    _addresses = ShopLoad(() async {
      final rows = await ShopScope.of(context).source.addresses();
      if (rows.isNotEmpty) {
        _addressId ??= rows
            .firstWhere((row) => row.isDefault, orElse: () => rows.first)
            .id;
      }
      return rows;
    })..run();
    // The bottom bar sits outside the body's builder, so the loaded address has to rebuild the page
    // itself or "Place the order" stays disabled with an address already on screen.
    _addresses!.addListener(_onAddressesChanged);
    _method = widget.quote.paymentMethods.isEmpty
        ? null
        : widget.quote.paymentMethods.first;
  }

  void _onAddressesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _note.dispose();
    _addresses?.removeListener(_onAddressesChanged);
    _addresses?.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    final session = ShopScope.read(context);
    final text = session.text;
    final addressId = _addressId;
    final method = _method;
    if (addressId == null || method == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final placed = await session.source.placeOrder(
        lines: session.cart.lines,
        addressId: addressId,
        paymentMethod: method,
        idempotencyKey: _idempotencyKey,
        couponCode: widget.couponCode,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        expectedTotalBdt: widget.quote.totalBdt,
      );
      await session.cart.clear();
      if (!mounted) return;
      setState(() => _sending = false);
      if (placed.paymentMethod == 'ONLINE' &&
          placed.redirectUrl != null &&
          placed.merchantTransactionId != null) {
        await ShopPaymentScreen.open(
          context,
          started: ShopPaymentStarted(
            redirectUrl: placed.redirectUrl,
            merchantTransactionId: placed.merchantTransactionId!,
          ),
          text: text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ShopScope(
            session: session,
            child: ShopOrderTrackingPage(orderId: placed.orderId),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'PRICE_CHANGED') {
        setState(() => _sending = false);
        await _confirmNewTotal(error);
        return;
      }
      setState(() {
        _sending = false;
        _uncertain = error.statusCode == null || error.statusCode! >= 500;
        _error = text.bengali
            ? (error.message.isEmpty
                  ? 'অর্ডারটি সম্পন্ন হয়নি।'
                  : error.message)
            : 'The order did not go through.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _uncertain = true;
        _error = text(
          'সংযোগ বিঘ্নিত হয়েছে। আবার চেষ্টা করলে একই অর্ডার হবে।',
          'The connection dropped. Trying again will keep the same order.',
        );
      });
    }
  }

  Future<void> _confirmNewTotal(ApiException error) async {
    final text = ShopScope.read(context).text;
    final current = error.details?['currentTotalBdt'];
    final now = current is num ? current.toDouble() : null;
    final goOn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('দাম বদলেছে', 'The price changed')),
        content: Text(
          now == null
              ? text(
                  'ঝুড়ির দাম বদলে গেছে। আবার দেখে নিন।',
                  'The basket total changed. Please review it.',
                )
              : text(
                  'আগে ছিল ${shopTaka(widget.quote.totalBdt, bengali: true)}, '
                      'এখন ${shopTaka(now, bengali: true)}।',
                  'It was ${shopTaka(widget.quote.totalBdt, bengali: false)}, '
                      'now ${shopTaka(now, bengali: false)}.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text('ফিরে যান', 'Go back')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text('ঝুড়ি দেখুন', 'Review the cart')),
          ),
        ],
      ),
    );
    if (goOn == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _pickAddress() async {
    final id = await ShopNav.pickAddress(context);
    if (!mounted) return;
    if (id != null) setState(() => _addressId = id);
    // The picker can also create the address; reloading is what makes the new one visible here and
    // enables "Place the order" even when nothing was picked.
    await _addresses?.run();
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _addresses!;
    return Scaffold(
      appBar: AppBar(
        title: Text(text('অর্ডার নিশ্চিত করুন', 'Confirm the order')),
      ),
      body: AnimatedBuilder(
        animation: load,
        builder: (context, _) {
          if (load.showsSkeleton) return ShopSkeletonPage(text: text);
          final rows = load.value ?? const <ShopAddress>[];
          ShopAddress? chosen;
          for (final row in rows) {
            if (row.id == _addressId) chosen = row;
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: ShopSpace.xl),
            children: [
              ShopSectionHeader(
                title: text('ডেলিভারির ঠিকানা', 'Delivery address'),
                actionLabel: text('বদলান', 'Change'),
                onAction: _pickAddress,
              ),
              if (chosen == null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShopSpace.gutter,
                  ),
                  child: OutlinedButton.icon(
                    onPressed: _pickAddress,
                    icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                    label: Text(text('ঠিকানা যোগ করুন', 'Add an address')),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShopSpace.gutter,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(ShopSpace.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        ShopSpace.controlRadius,
                      ),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                chosen.recipientName,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            Text(
                              chosen.phoneMasked,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        Text(
                          chosen.fullLine,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (chosen.label != null)
                          Text(
                            chosen.label!,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ),
                ),
              ShopSectionHeader(title: text('পেমেন্ট', 'Payment')),
              for (final method in widget.quote.paymentMethods)
                ListTile(
                  onTap: () => setState(() => _method = method),
                  leading: Icon(
                    method == _method
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(shopPaymentMethodName(method, text.bengali)),
                  subtitle: method == 'COD'
                      ? Text(
                          text(
                            'পণ্য হাতে পেয়ে টাকা দেবেন।',
                            'Pay when the order reaches you.',
                          ),
                        )
                      : null,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ShopSpace.gutter,
                  ShopSpace.md,
                  ShopSpace.gutter,
                  0,
                ),
                child: TextField(
                  controller: _note,
                  maxLines: 2,
                  maxLength: 200,
                  decoration: InputDecoration(
                    labelText: text('কিছু বলার আছে?', 'Anything to tell us?'),
                    border: const OutlineInputBorder(),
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
                child: _totals(context, text),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ShopSpace.gutter,
                    ShopSpace.md,
                    ShopSpace.gutter,
                    0,
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: ShopBottomBar(
        text: text,
        total: widget.quote.totalBdt,
        totalLabel: text('দিতে হবে', 'To pay'),
        children: [
          const SizedBox(width: ShopSpace.md),
          Expanded(
            child: ShopPrimaryButton(
              label: _uncertain
                  ? text('আবার চেষ্টা করুন', 'Try again')
                  : text('অর্ডার করুন', 'Place the order'),
              busy: _sending,
              onPressed: _addressId == null || _method == null || _sending
                  ? null
                  : _place,
            ),
          ),
        ],
      ),
    );
  }

  Widget _totals(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final quote = widget.quote;
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: ShopSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(value, style: theme.textTheme.bodySmall),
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
            text('ছাড়', 'Discount'),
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
        ),
      ],
    );
  }
}
