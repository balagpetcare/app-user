import 'package:material_ui/material_ui.dart';

import '../../../core/theme/semantic_roles.dart';
import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_drawer.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';
import 'shop_payment.dart';

/// One row of the S16 hub: the pale icon square, the name, the line under it.
typedef _HubEntry = ({
  IconData icon,
  String title,
  String subtitle,
  VoidCallback? onTap,
});

/// S16 — my shopping: the order that is moving right now on top, then every short cut of the design
/// in two cards. Every row is always shown; a count of zero is said in words, never as a bare "০".
class ShopMyShoppingPage extends StatefulWidget {
  const ShopMyShoppingPage({super.key});

  @override
  State<ShopMyShoppingPage> createState() => _ShopMyShoppingPageState();
}

class _ShopMyShoppingPageState extends State<ShopMyShoppingPage> {
  ShopLoad<(ShopOverview, ShopOrderSummary?)>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(_fetch)..run();
  }

  /// The counts, and the one order the top card draws. A failed order list leaves that card out
  /// instead of failing the whole hub.
  Future<(ShopOverview, ShopOrderSummary?)> _fetch() async {
    final source = ShopScope.of(context).source;
    final overview = await source.overview();
    if (overview.activeOrders == 0) return (overview, null);
    try {
      final page = await source.orders(tab: 'active');
      return (overview, page.items.isEmpty ? null : page.items.first);
    } catch (_) {
      return (overview, null);
    }
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  void _openHelp(BuildContext context) {
    final session = ShopScope.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ShopScope(
          session: session,
          child: const ShopDrawerScaffold(child: ShopHelpPage()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(
        title: Text(text('আমার কেনাকাটা', 'My shopping')),
        actions: const [ShopCartAction()],
      ),
      body: ShopLoadView<(ShopOverview, ShopOrderSummary?)>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, data) {
          final (overview, active) = data;
          return ListView(
            padding: const EdgeInsets.all(ShopSpace.gutter),
            children: [
              if (active != null) ...[
                _ActiveOrderCard(
                  order: active,
                  text: text,
                  onTap: () async {
                    await ShopNav.order(context, active.id);
                    await load.run();
                  },
                ),
                const SizedBox(height: ShopSpace.md),
              ],
              _HubCard(
                rows: [
                  (
                    icon: Icons.inventory_2_outlined,
                    title: text('আমার অর্ডার', 'My orders'),
                    subtitle: text(
                      'খবর, আবার কেনা, রসিদ',
                      'Tracking, buying again, receipts',
                    ),
                    onTap: () => ShopNav.orders(context),
                  ),
                  (
                    icon: Icons.medication_outlined,
                    title: text('প্রেসক্রিপশনের ওষুধ', 'Prescribed medicines'),
                    subtitle: text(
                      'ডাক্তার যা লিখেছেন',
                      'What the doctor wrote',
                    ),
                    onTap: () => ShopNav.prescriptions(context),
                  ),
                  (
                    icon: Icons.favorite_border,
                    title: text('পছন্দের তালিকা', 'Wishlist'),
                    subtitle: overview.wishlist > 0
                        ? text(
                            '${shopNumber(overview.wishlist)}টি পণ্য',
                            '${overview.wishlist} products',
                          )
                        : text('সেভ করা পণ্য', 'Saved products'),
                    onTap: () => ShopNav.wishlist(context),
                  ),
                  (
                    icon: Icons.local_offer_outlined,
                    title: text('কুপন', 'Coupons'),
                    subtitle: overview.coupons > 0
                        ? text(
                            '${shopNumber(overview.coupons)}টি ব্যবহার করা যাবে',
                            '${overview.coupons} usable',
                          )
                        : text('কুপন দেখুন', 'See the coupons'),
                    onTap: () => ShopNav.coupons(context),
                  ),
                ],
              ),
              _HubCard(
                rows: [
                  (
                    icon: Icons.place_outlined,
                    title: text('ঠিকানা', 'Addresses'),
                    subtitle: text('বাড়ি, খামার', 'Home, farm'),
                    onTap: () => ShopNav.addresses(context),
                  ),
                  (
                    icon: Icons.account_balance_wallet_outlined,
                    title: text('ওয়ালেট', 'Wallet'),
                    // The wallet screen belongs to the app, not to the shop, and no route to it is
                    // open from this file: the row prints the balance the shop already knows and
                    // sends the customer nowhere rather than to a dead end.
                    subtitle: overview.walletBdt > 0
                        ? shopTaka(overview.walletBdt, bengali: text.bengali)
                        : text(
                            'ফেরতের টাকা এখানে জমা হয়',
                            'Refunds land here',
                          ),
                    onTap: null,
                  ),
                  (
                    icon: Icons.assignment_return_outlined,
                    title: text('ফেরত ও অভিযোগ', 'Returns and complaints'),
                    subtitle: text('ভুল বা ভাঙা পণ্য', 'Wrong or broken items'),
                    onTap: () => ShopNav.shortcut(context, 'returns'),
                  ),
                  (
                    icon: Icons.chat_bubble_outline,
                    title: text('দোকানের সাহায্য', 'Shop help'),
                    subtitle: text(
                      'এপেই লিখে জানান',
                      'Tell us here in the app',
                    ),
                    onTap: () => _openHelp(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The dark card on top of S16: which order is moving and how far.
class _ActiveOrderCard extends StatelessWidget {
  const _ActiveOrderCard({
    required this.order,
    required this.text,
    required this.onTap,
  });

  final ShopOrderSummary order;
  final ShopText text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(ShopSpace.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text('চলমান অর্ডার', 'Active order'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onPrimary,
                      ),
                    ),
                    const SizedBox(height: ShopSpace.xs),
                    Text(
                      shopOrderStageLine(order.status, text),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: ShopSpace.xs),
                    Text(
                      text(
                        '${shopNumber(order.itemCount)}টি পণ্য'
                            ' · ${shopTaka(order.totalBdt, bengali: true)}',
                        '${order.itemCount} items'
                            ' · ${shopTaka(order.totalBdt, bengali: false)}',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white card of hub rows, divided the way S16 draws them.
class _HubCard extends StatelessWidget {
  const _HubCard({required this.rows});

  final List<_HubEntry> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: ShopSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index += 1) ...[
            if (index > 0) const Divider(height: 1, indent: 72),
            _HubRowTile(entry: rows[index]),
          ],
        ],
      ),
    );
  }
}

class _HubRowTile extends StatelessWidget {
  const _HubRowTile({required this.entry});

  final _HubEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: entry.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ShopSpace.md,
          vertical: ShopSpace.md,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              ),
              child: Icon(
                entry.icon,
                size: 22,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: ShopSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (entry.onTap != null)
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// S17 — all orders, the active ones and the finished ones. "আবার কিনুন" adds today's price and
/// names everything that is gone.
class ShopOrdersPage extends StatefulWidget {
  const ShopOrdersPage({this.tab = 'all', super.key});

  final String tab;

  @override
  State<ShopOrdersPage> createState() => _ShopOrdersPageState();
}

class _ShopOrdersPageState extends State<ShopOrdersPage> {
  late String _tab = widget.tab;
  ShopLoad<ShopOrderPage>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(() => ShopScope.of(context).source.orders(tab: _tab))
      ..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  void _select(String tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    _load!.run();
  }

  Future<void> _reorder(ShopOrderSummary order) async {
    final session = ShopScope.read(context);
    final text = session.text;
    try {
      final result = await session.source.reorder(order.id);
      for (final line in result.lines) {
        await session.cart.add(line, quantity: line.quantity);
      }
      if (!mounted) return;
      final gone = result.gone;
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              gone.isEmpty
                  ? text(
                      'আজকের দামে ঝুড়িতে যোগ হয়েছে।',
                      'Added to the basket at today’s prices.',
                    )
                  : text(
                      '${shopNumber(result.lines.length)}টি যোগ হয়েছে, '
                          '${shopNumber(gone.length)}টি আর নেই।',
                      '${result.lines.length} added, ${gone.length} no longer available.',
                    ),
            ),
            behavior: SnackBarBehavior.floating,
            // C11: two seconds, and cleared before the basket opens, so the message never sits over
            // the basket or over the checkout button.
            duration: const Duration(seconds: 2),
            action: SnackBarAction(
              label: text('ঝুড়ি দেখুন', 'View basket'),
              onPressed: () {
                messenger.hideCurrentSnackBar();
                ShopNav.cart(context);
              },
            ),
          ),
        );
      if (gone.isNotEmpty && mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(text('যা আর পাওয়া যায়নি', 'No longer available')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in gone)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ShopSpace.xs),
                    child: Text(row.code),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(text('বুঝেছি', 'Got it')),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      final failure = ShopScope.read(context).text;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failure.bengali
                ? 'আবার কিনতে পারা যায়নি। আবার চেষ্টা করুন।'
                : 'Could not start the reorder. Try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    final load = _load!;
    return AnimatedBuilder(
      animation: load,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(text('আমার অর্ডার', 'My orders')),
          actions: const [ShopCartAction()],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ShopSpace.gutter,
                ShopSpace.sm,
                ShopSpace.gutter,
                ShopSpace.xs,
              ),
              child: Row(
                children: [
                  for (final tab in const ['all', 'active', 'finished'])
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: tab == 'finished' ? 0 : ShopSpace.sm,
                        ),
                        child: _OrderTab(
                          label: switch (tab) {
                            'active' => text('চলমান', 'Active'),
                            'finished' => text('শেষ', 'Finished'),
                            _ => text('সব', 'All'),
                          },
                          selected: _tab == tab,
                          onTap: () => _select(tab),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ShopLoadView<ShopOrderPage>(
                load: load,
                text: text,
                onRefresh: load.run,
                builder: (context, page) {
                  if (page.items.isEmpty) {
                    return Center(
                      child: ShopEmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: text('কোনো অর্ডার নেই', 'No orders'),
                        body: text(
                          'অর্ডার করলে এখানে দেখা যাবে।',
                          'Your orders appear here.',
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(ShopSpace.gutter),
                    itemCount: page.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: ShopSpace.md),
                    itemBuilder: (context, index) {
                      final order = page.items[index];
                      final active = shopOrderIsActive(order.status);
                      return Card(
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            ShopSpace.cardRadius,
                          ),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () async {
                            await ShopNav.order(context, order.id);
                            await load.run();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(ShopSpace.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        shopDayMonth(
                                          order.placedAt,
                                          bengali: text.bengali,
                                        ),
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ),
                                    Flexible(
                                      child: _OrderStatusPill(
                                        status: order.status,
                                        text: text,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: ShopSpace.md),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    // Three thumbnails do not fit beside the count at 320 dp with
                                    // large text, so the strip drops to two there.
                                    final shots = constraints.maxWidth >= 240
                                        ? order.photos.take(3)
                                        : order.photos.take(2);
                                    return Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final photo in shots)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: ShopSpace.sm,
                                            ),
                                            child: ShopPhoto(
                                              photo: photo,
                                              size: 56,
                                            ),
                                          ),
                                        const Spacer(),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                text(
                                                  '${shopNumber(order.itemCount)}টি পণ্য',
                                                  '${order.itemCount} items',
                                                ),
                                                textAlign: TextAlign.end,
                                                style: theme
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                              Text(
                                                shopTaka(
                                                  order.totalBdt,
                                                  bengali: text.bengali,
                                                ),
                                                textAlign: TextAlign.end,
                                                style: theme
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: ShopSpace.md),
                                if (active)
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        await ShopNav.order(context, order.id);
                                        await load.run();
                                      },
                                      child: Text(
                                        text(
                                          'কোথায় আছে দেখুন',
                                          'Track this order',
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _reorder(order),
                                          child: Text(
                                            text('আবার কিনুন', 'Buy again'),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: ShopSpace.sm),
                                      Flexible(
                                        child: OutlinedButton(
                                          onPressed: () async {
                                            await ShopNav.order(
                                              context,
                                              order.id,
                                            );
                                            await load.run();
                                          },
                                          child: Text(
                                            text(
                                              'ফেরত বা অভিযোগ',
                                              'Return or complain',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the three tabs, drawn as a pill: filled when chosen, pale when not.
class _OrderTab extends StatelessWidget {
  const _OrderTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: SizedBox(
        height: ShopSpace.target,
        child: Material(
          color: selected ? scheme.primary : scheme.primaryContainer,
          borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? scheme.onPrimary
                      : scheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold while the order is moving, green once it has arrived, red when it was cancelled. The word is
/// always there, so the colour is never the only thing carrying the meaning.
class _OrderStatusPill extends StatelessWidget {
  const _OrderStatusPill({required this.status, required this.text});

  final String status;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = PdSemanticColors.of(context);
    final (background, foreground) = switch (status) {
      'CANCELLED' => (scheme.errorContainer, scheme.onErrorContainer),
      'DELIVERED' => (scheme.primaryContainer, scheme.onPrimaryContainer),
      _ => (roles.reproductionSurface, roles.reproduction),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        shopOrderStatusName(status, text.bengali),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// S15 — the tracking page: the real status history with its times, the items, the totals, cancel
/// while it is allowed, help through a support ticket, and a way to pay an online order again.
class ShopOrderTrackingPage extends StatefulWidget {
  const ShopOrderTrackingPage({required this.orderId, super.key});

  final String orderId;

  @override
  State<ShopOrderTrackingPage> createState() => _ShopOrderTrackingPageState();
}

class _ShopOrderTrackingPageState extends State<ShopOrderTrackingPage> {
  ShopLoad<ShopOrderDetail>? _load;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(() => ShopScope.of(context).source.order(widget.orderId))
      ..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  Future<void> _cancel(ShopOrderDetail order) async {
    final session = ShopScope.read(context);
    final text = session.text;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('অর্ডার বাতিল করবেন?', 'Cancel this order?')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: text('কারণ', 'Reason'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(text('না', 'No')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(text('বাতিল করুন', 'Cancel the order')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text('কারণটি লিখুন।', 'Write the reason.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final ok = await shopGuard(
      context,
      () => session.source.cancelOrder(order.id, reason),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) await _load!.run();
  }

  Future<void> _help(ShopOrderDetail order) async {
    final session = ShopScope.read(context);
    final text = session.text;
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('সাহায্য চাই', 'Ask for help')),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(
            hintText: text(
              'অর্ডারটি নিয়ে কী সমস্যা হচ্ছে লিখুন।',
              'Tell us what is wrong with this order.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(text('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(text('পাঠান', 'Send')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (message == null || message.length < 10 || !mounted) return;
    setState(() => _busy = true);
    final ok = await shopGuard(
      context,
      () => session.app.authApi.createOrderHelpTicket(
        orderNo: order.orderNo,
        message: message,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text(
              'অনুরোধটি পাঠানো হয়েছে। আমরা যোগাযোগ করব।',
              'Your message was sent. We will get back to you.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _payNow(ShopOrderDetail order) async {
    final session = ShopScope.read(context);
    final text = session.text;
    setState(() => _busy = true);
    try {
      final started = await session.source.payAgain(order.id);
      if (!mounted) return;
      await ShopPaymentScreen.open(context, started: started, text: text);
      if (!mounted) return;
      final status = await verifyShopPayment(session.source, order);
      if (!mounted) return;
      setState(() => _busy = false);
      await _load!.run();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(shopPaymentStatusName(status, text.bengali)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      final failure = ShopFailure.from(error);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text.bengali ? failure.bn : failure.en),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(title: Text(text('অর্ডারের খবর', 'Order tracking'))),
      body: ShopLoadView<ShopOrderDetail>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, order) => _body(context, text, order),
      ),
    );
  }

  Widget _body(BuildContext context, ShopText text, ShopOrderDetail order) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photos = [
      for (final item in order.items)
        if ((item.photo ?? '').isNotEmpty) item.photo!,
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: ShopSpace.xl),
      children: [
        _statusHeader(context, text, order),
        if (photos.isNotEmpty) _photoStrip(context, photos),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ShopSpace.gutter,
            ShopSpace.lg,
            ShopSpace.gutter,
            0,
          ),
          child: order.status == 'CANCELLED'
              ? _cancelledCard(context, text, order)
              : _stepsCard(context, text, order),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ShopSpace.gutter,
            ShopSpace.md,
            ShopSpace.gutter,
            0,
          ),
          child: _amountCard(context, text, order),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ShopSpace.gutter,
            ShopSpace.md,
            ShopSpace.gutter,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: _actionButton(
                  text('সাহায্য চাই', 'Ask for help'),
                  color: scheme.primary,
                  onPressed: _busy ? null : () => _help(order),
                ),
              ),
              if (order.canCancel) ...[
                const SizedBox(width: ShopSpace.md),
                Expanded(
                  child: _actionButton(
                    text('অর্ডার বাতিল', 'Cancel order'),
                    color: scheme.error,
                    onPressed: _busy ? null : () => _cancel(order),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (order.canPayNow)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.md,
              ShopSpace.gutter,
              0,
            ),
            child: ShopPrimaryButton(
              label: text('টাকা দিন', 'Pay now'),
              icon: Icons.payments_outlined,
              busy: _busy,
              onPressed: _busy ? null : () => _payNow(order),
            ),
          ),
        ShopSectionHeader(title: text('পণ্য', 'Items')),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              0,
              ShopSpace.gutter,
              ShopSpace.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShopProductRow(
                  photo: item.photo,
                  title: item.name,
                  pack: item.pack,
                  priceBdt: item.unitPriceBdt,
                  text: text,
                  subtitle: text(
                    '${shopNumber(item.quantity)}টি',
                    '${item.quantity} pcs',
                  ),
                  onTap: () =>
                      ShopNav.product(context, item.kind, item.catalogId),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (order.status == 'DELIVERED' && !item.reviewed)
                        TextButton(
                          onPressed: () async {
                            await ShopNav.writeReview(
                              context,
                              item: item,
                              orderNo: order.orderNo,
                            );
                            // The server now records the review, so the button must go away.
                            await _load?.run();
                          },
                          child: Text(text('মতামত দিন', 'Review')),
                        ),
                      if (order.status == 'DELIVERED' &&
                          item.returnStatus == null)
                        TextButton(
                          onPressed: () async {
                            await ShopNav.returnItem(
                              context,
                              item: item,
                              orderNo: order.orderNo,
                            );
                            await _load?.run();
                          },
                          child: Text(text('ফেরত', 'Return')),
                        ),
                      if (item.returnStatus != null)
                        Text(
                          shopReturnStatusName(
                            item.returnStatus!,
                            text.bengali,
                          ),
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
          child: Column(
            children: [
              _money(text('পণ্যের দাম', 'Items'), order.subtotalBdt, text),
              if (order.discountBdt > 0)
                _money(text('ছাড়', 'Discount'), -order.discountBdt, text),
              _money(text('ডেলিভারি', 'Delivery'), order.deliveryBdt, text),
              _money(text('মোট', 'Total'), order.totalBdt, text, strong: true),
            ],
          ),
        ),
        ShopSectionHeader(title: text('ডেলিভারির ঠিকানা', 'Delivery address')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.contactName, style: theme.textTheme.bodyMedium),
              Text(
                order.contactPhoneMasked,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                [order.addressLine, order.areaText, order.landmark]
                    .whereType<String>()
                    .where((part) => part.trim().isNotEmpty)
                    .join(', '),
                style: theme.textTheme.bodySmall,
              ),
              if (order.note != null)
                Text(order.note!, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
        if (order.cancelReason != null)
          Padding(
            padding: const EdgeInsets.all(ShopSpace.gutter),
            child: Text(
              text(
                'বাতিলের কারণ: ${order.cancelReason}',
                'Cancellation reason: ${order.cancelReason}',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }

  /// The two outlined actions at the foot of S15. The label may wrap at 320 dp with 1.3 text, so the
  /// button is given a minimum height instead of a fixed one.
  Widget _actionButton(
    String label, {
    required Color color,
    required VoidCallback? onPressed,
  }) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color, width: 1.5),
      minimumSize: const Size.fromHeight(ShopSpace.target),
      padding: const EdgeInsets.symmetric(
        horizontal: ShopSpace.md,
        vertical: ShopSpace.sm,
      ),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _money(
    String label,
    double amount,
    ShopText text, {
    bool strong = false,
  }) {
    final theme = Theme.of(context);
    return Padding(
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
            shopTaka(amount, bengali: text.bengali),
            style: strong
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// The five steps an order walks through, in the order S15 draws them.
const List<String> _orderStages = [
  'PLACED',
  'CONFIRMED',
  'PACKING',
  'ON_THE_WAY',
  'DELIVERED',
];

/// One step as the picture names it. A code the list does not know falls back to the shared words.
String _stageStepName(String stage, ShopText text) => switch (stage) {
  'PLACED' => text('অর্ডার পেয়েছি', 'Order received'),
  'CONFIRMED' => text('ফোন করে নিশ্চিত করা হয়েছে', 'Confirmed by phone'),
  'PACKING' => text('প্যাক করা হচ্ছে', 'Being packed'),
  'ON_THE_WAY' => text('পথে আছে', 'On the way'),
  'DELIVERED' => text('হাতে পেয়েছেন', 'Delivered'),
  _ => shopOrderStatusName(stage, text.bengali),
};

/// The same stage as a sentence, for the dark header of S15 and the active card of S16.
String shopOrderStageLine(String status, ShopText text) => switch (status) {
  'PLACED' => text('আপনার অর্ডার পেয়েছি', 'We have your order'),
  'CONFIRMED' => text(
    'আপনার অর্ডার নিশ্চিত করা হয়েছে',
    'Your order is confirmed',
  ),
  'PACKING' => text('আপনার পণ্য প্যাক করা হচ্ছে', 'We are packing your order'),
  'ON_THE_WAY' => text('আপনার পণ্য পথে আছে', 'Your order is on the way'),
  'DELIVERED' => text('আপনার পণ্য পৌঁছে গেছে', 'Your order has arrived'),
  'CANCELLED' => text('অর্ডারটি বাতিল করা হয়েছে', 'This order was cancelled'),
  _ => shopOrderStatusName(status, text.bengali),
};

/// "আজ সকাল ১০:১৫" for a step that happened today, the full date for an older one.
String _stageClock(DateTime at, bool bengali) {
  final today = shopDhaka(DateTime.now());
  final when = shopDhaka(at);
  final sameDay =
      today.year == when.year &&
      today.month == when.month &&
      today.day == when.day;
  final clock = shopTime(at, bengali: bengali);
  if (!sameDay) return shopDate(at, bengali: bengali, withTime: true);
  return bengali ? 'আজ $clock' : 'Today $clock';
}

/// The word S15 prints beside the amount.
String _paymentWord(String method, ShopText text) => switch (method) {
  'COD' => text('নগদ', 'cash'),
  'WALLET' => text('ওয়ালেট', 'wallet'),
  'ONLINE' => text('অনলাইনে', 'online'),
  _ => shopPaymentMethodName(method, text.bengali),
};

/// The dark band at the top of S15: the order number, then where the order stands.
Widget _statusHeader(
  BuildContext context,
  ShopText text,
  ShopOrderDetail order,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Container(
    color: scheme.primary,
    padding: const EdgeInsets.fromLTRB(20, ShopSpace.lg, 20, ShopSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text('অর্ডার নম্বর ${order.orderNo}', 'Order ${order.orderNo}'),
          style: theme.textTheme.labelMedium?.copyWith(color: scheme.onPrimary),
        ),
        const SizedBox(height: ShopSpace.sm),
        Text(
          shopOrderStageLine(order.status, text),
          style: theme.textTheme.titleLarge?.copyWith(
            color: scheme.onPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// The order's photos in one row, the way S15 shows what is in the parcel.
Widget _photoStrip(BuildContext context, List<String> photos) {
  final scheme = Theme.of(context).colorScheme;
  return Container(
    color: scheme.primaryContainer,
    padding: const EdgeInsets.symmetric(vertical: ShopSpace.lg),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
      child: Row(
        children: [
          for (final photo in photos.take(8))
            Padding(
              padding: const EdgeInsets.only(right: ShopSpace.md),
              child: ShopPhoto(
                photo: photo,
                size: 72,
                fit: BoxFit.contain,
                cacheWidth: 216,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Done, current and coming: the five steps with the times the server recorded.
Widget _stepsCard(BuildContext context, ShopText text, ShopOrderDetail order) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  // An order whose status this list does not name is still at its first step, not past every one.
  final known = _orderStages.indexOf(order.status);
  final current = known < 0 ? 0 : known;
  // A delivered order has walked every step: nothing is "happening now" any more.
  final closed = order.status == 'DELIVERED';
  return Container(
    padding: const EdgeInsets.fromLTRB(
      ShopSpace.md,
      ShopSpace.lg,
      ShopSpace.md,
      ShopSpace.sm,
    ),
    decoration: BoxDecoration(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
      border: Border.all(color: scheme.outlineVariant),
    ),
    child: Column(
      children: [
        for (var index = 0; index < _orderStages.length; index += 1)
          _Step(
            stage: _orderStages[index],
            state: index > current
                ? _StepState.coming
                : (index == current && !closed
                      ? _StepState.current
                      : _StepState.done),
            at: _stageTime(order, _orderStages[index]),
            last: index == _orderStages.length - 1,
            text: text,
          ),
      ],
    ),
  );
}

/// When the server recorded this step, if it did.
DateTime? _stageTime(ShopOrderDetail order, String stage) {
  for (final event in order.history) {
    if (event.status == stage) return event.at;
  }
  return null;
}

/// A cancelled order has no steps to walk: it says so, and why when the server sent a reason.
Widget _cancelledCard(
  BuildContext context,
  ShopText text,
  ShopOrderDetail order,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(ShopSpace.lg),
    decoration: BoxDecoration(
      color: scheme.errorContainer,
      borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          shopOrderStatusName(order.status, text.bengali),
          style: theme.textTheme.titleSmall?.copyWith(
            color: scheme.onErrorContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (order.cancelReason != null)
          Padding(
            padding: const EdgeInsets.only(top: ShopSpace.xs),
            child: Text(
              order.cancelReason!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
          ),
      ],
    ),
  );
}

/// What has to be paid, and where it goes.
Widget _amountCard(BuildContext context, ShopText text, ShopOrderDetail order) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  Widget row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ShopSpace.xs),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return Container(
    padding: const EdgeInsets.all(ShopSpace.lg),
    decoration: BoxDecoration(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
      border: Border.all(color: scheme.outlineVariant),
    ),
    child: Column(
      children: [
        row(
          text('দিতে হবে', 'To pay'),
          '${shopTaka(order.totalBdt, bengali: text.bengali)} '
          '${_paymentWord(order.paymentMethod, text)}',
        ),
        row(
          text('টাকা', 'Payment'),
          shopPaymentStatusName(order.paymentStatus, text.bengali),
        ),
        row(
          text('অবস্থা', 'Status'),
          shopOrderStatusName(order.status, text.bengali),
        ),
        if (order.areaText.trim().isNotEmpty)
          row(text('পৌঁছাবে', 'Goes to'), order.areaText),
      ],
    ),
  );
}

enum _StepState { done, current, coming }

/// One step of the timeline: a circle, a connector down to the next one, the name and its time.
class _Step extends StatelessWidget {
  const _Step({
    required this.stage,
    required this.state,
    required this.at,
    required this.last,
    required this.text,
  });

  final String stage;
  final _StepState state;
  final DateTime? at;
  final bool last;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = PdSemanticColors.of(context);
    final face = switch (state) {
      _StepState.done => scheme.primary,
      _StepState.current => roles.priceTag,
      _StepState.coming => scheme.surfaceContainerHighest,
    };
    final line = state == _StepState.done
        ? scheme.primary
        : scheme.outlineVariant;
    final note = switch (state) {
      _StepState.done => at == null ? null : _stageClock(at!, text.bengali),
      _StepState.current => text('এখন চলছে', 'Happening now'),
      _StepState.coming =>
        stage == 'ON_THE_WAY'
            ? text('বের হলে জানিয়ে দেব', 'We will tell you when it leaves')
            : null,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: ShopSpace.xl,
                height: ShopSpace.xl,
                decoration: BoxDecoration(shape: BoxShape.circle, color: face),
                child: switch (state) {
                  _StepState.done => Icon(
                    Icons.check,
                    size: 16,
                    color: scheme.onPrimary,
                  ),
                  _StepState.current => Center(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: roles.onPriceTag,
                      ),
                    ),
                  ),
                  _StepState.coming => const SizedBox.shrink(),
                },
              ),
              if (!last) Expanded(child: Container(width: 2, color: line)),
            ],
          ),
          const SizedBox(width: ShopSpace.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: 2,
                bottom: last ? ShopSpace.sm : ShopSpace.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _stageStepName(stage, text),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: state == _StepState.coming
                          ? FontWeight.w500
                          : FontWeight.w700,
                      color: state == _StepState.coming
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
