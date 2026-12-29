import 'package:material_ui/material_ui.dart';

import '../../../main.dart';
import '../pages/shop_nav.dart';
import '../state/shop_state.dart';
import 'shop_format.dart';
import 'shop_ui.dart';

/// D4: the entry whose page is on top. Kept beside the drawer rather than inside it, because the
/// drawer is thrown away every time it closes and the page it opened is not.
String? _topEntry;

/// D1, D2: the shop's own drawer. It hangs off the right edge of the shell, so the menu button sits
/// at the right end of the header, and the app's own drawer is one entry away at the bottom.
class ShopDrawer extends StatefulWidget {
  const ShopDrawer({this.selected = 'home', super.key});

  /// The entry whose page is behind the drawer, marked the way R7 marks the shop's front page.
  final String? selected;

  /// D4: "অ্যাপের মূল মেনু" opens the shell's own left drawer. The shop's pages are routes above
  /// that scaffold, so they cannot reach it with `Scaffold.of`; the shell hands its opener in once.
  static VoidCallback? openAppMenu;

  @override
  State<ShopDrawer> createState() => _ShopDrawerState();
}

class _ShopDrawerState extends State<ShopDrawer> {
  /// D4: the entries that hold the customer's own data. A guest is asked to sign in for these and
  /// for nothing else; the basket lives on the phone and the catalogue is open to everyone.
  static const Set<String> _personal = {
    'orders',
    'wishlist',
    'reorder',
    'prescriptions',
    'coupons',
    'addresses',
    'returns',
  };

  int? _saved;

  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    final session = ShopScope.of(context);
    if (session.signedIn) _countSaved(session);
  }

  /// The wishlist count. `ShopWishlist` answers one item at a time, so the number comes from the
  /// list the server already returns; without it the badge is simply left off.
  Future<void> _countSaved(ShopSession session) async {
    try {
      final rows = await session.source.wishlist();
      if (mounted) setState(() => _saved = rows.length);
    } catch (_) {
      // The drawer still works; the wishlist page reports the failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cart = session.cart.count;
    final saved = _saved ?? 0;
    final bengali = text.bengali;
    final user = session.user;

    return Drawer(
      width: (MediaQuery.sizeOf(context).width * 0.82)
          .clamp(264.0, 380.0)
          .toDouble(),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Material(
            color: scheme.primary,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 4, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _profile(context, session),
                        borderRadius: BorderRadius.circular(ShopSpace.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: ShopSpace.sm,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text('দোকান', 'Shop'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user == null
                                    ? text('সাইন ইন করুন', 'Sign in')
                                    : user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onPrimary.withValues(
                                    alpha: 0.88,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: text('বন্ধ করুন', 'Close'),
                      onPressed: () => Scaffold.of(context).closeEndDrawer(),
                      icon: Icon(Icons.close, color: scheme.onPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: session.cart,
              builder: (context, _) => ListView(
                padding: const EdgeInsets.only(bottom: ShopSpace.xl),
                children: [
                  _Entry(
                    icon: Icons.home_outlined,
                    label: text('দোকানের প্রথম পাতা', 'Shop home'),
                    selected: widget.selected == 'home',
                    onTap: () => _shopHome(context),
                  ),
                  _Entry(
                    icon: Icons.grid_view_outlined,
                    label: text('সব বিভাগ', 'All departments'),
                    onTap: () => _open(
                      context,
                      'departments',
                      () => ShopNav.departments(context),
                    ),
                  ),
                  _Entry(
                    icon: Icons.search,
                    label: text('পণ্য খুঁজুন', 'Search products'),
                    onTap: () =>
                        _open(context, 'search', () => ShopNav.search(context)),
                  ),
                  const _Separator(),
                  _GroupLabel(text('আমার কেনাকাটা', 'My shopping')),
                  _Entry(
                    icon: Icons.shopping_bag_outlined,
                    label: text('ঝুড়ি', 'Basket'),
                    badge: cart > 0 ? shopNumber(cart, bengali: bengali) : null,
                    onTap: () =>
                        _open(context, 'cart', () => ShopNav.cart(context)),
                  ),
                  _Entry(
                    icon: Icons.inventory_2_outlined,
                    label: text('আমার অর্ডার', 'My orders'),
                    onTap: () =>
                        _open(context, 'orders', () => ShopNav.orders(context)),
                  ),
                  _Entry(
                    icon: Icons.favorite_border,
                    label: text('পছন্দের তালিকা', 'Wishlist'),
                    badge: saved > 0
                        ? shopNumber(saved, bengali: bengali)
                        : null,
                    onTap: () => _open(
                      context,
                      'wishlist',
                      () => ShopNav.wishlist(context),
                    ),
                  ),
                  _Entry(
                    icon: Icons.history,
                    label: text('আবার কিনুন', 'Buy again'),
                    onTap: () => _open(
                      context,
                      'reorder',
                      () => ShopNav.shortcut(context, 'reorder'),
                    ),
                  ),
                  _Entry(
                    icon: Icons.description_outlined,
                    label: text('প্রেসক্রিপশনের ওষুধ', 'Prescribed medicines'),
                    onTap: () => _open(
                      context,
                      'prescriptions',
                      () => ShopNav.prescriptions(context),
                    ),
                  ),
                  const _Separator(),
                  _GroupLabel(text('সুবিধা', 'Services')),
                  _Entry(
                    icon: Icons.local_offer_outlined,
                    label: text('কুপন', 'Coupons'),
                    onTap: () => _open(
                      context,
                      'coupons',
                      () => ShopNav.coupons(context),
                    ),
                  ),
                  _Entry(
                    icon: Icons.place_outlined,
                    label: text('আমার ঠিকানা', 'My addresses'),
                    onTap: () => _open(
                      context,
                      'addresses',
                      () => ShopNav.addresses(context),
                    ),
                  ),
                  _Entry(
                    icon: Icons.assignment_return_outlined,
                    label: text('ফেরত ও টাকা', 'Returns & refunds'),
                    onTap: () => _open(
                      context,
                      'returns',
                      () => ShopNav.shortcut(context, 'returns'),
                    ),
                  ),
                  _Entry(
                    icon: Icons.help_outline,
                    label: text('সাহায্য চাই', 'Get help'),
                    onTap: () => _open(context, 'help', () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => ShopScope(
                            session: session,
                            child: const ShopDrawerScaffold(
                              child: ShopHelpPage(),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const _Separator(),
                  _Entry(
                    icon: Icons.menu,
                    label: text('অ্যাপের মূল মেনু', 'Main app menu'),
                    onTap: () => _appMenu(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The shop's front page is behind this drawer, or below the pages pushed from it.
  void _shopHome(BuildContext context) {
    final navigator = Navigator.of(context);
    Scaffold.of(context).closeEndDrawer();
    navigator.popUntil((route) => route.isFirst);
  }

  void _appMenu(BuildContext context) {
    final navigator = Navigator.of(context);
    Scaffold.of(context).closeEndDrawer();
    navigator.popUntil((route) => route.isFirst);
    ShopDrawer.openAppMenu?.call();
  }

  /// D1: the profile lives at the top of this drawer, not in the header.
  void _profile(BuildContext context, ShopSession session) {
    final navigator = Navigator.of(context);
    Scaffold.of(context).closeEndDrawer();
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => session.signedIn
            ? ProfileScreen(controller: session.app)
            : AuthScreen(controller: session.app),
      ),
    );
  }

  /// D4: one entry at a time, the drawer closes before the page opens, and the page already on top
  /// is not stacked again. A guest is asked to sign in only for the entries that hold their own data.
  Future<void> _open(
    BuildContext context,
    String entry,
    Future<void> Function() open,
  ) async {
    if (_topEntry == entry) return;
    if (_personal.contains(entry) && !ShopScope.read(context).signedIn) {
      if (!await ShopNav.requireSignIn(context)) return;
      if (!context.mounted) return;
    }
    Scaffold.of(context).closeEndDrawer();
    _topEntry = entry;
    try {
      await open();
    } finally {
      if (_topEntry == entry) _topEntry = null;
    }
  }
}

/// D3: the pages the shop opens are their own routes, so each of them gets the same drawer through
/// this one scaffold. Their own app bar keeps the back button on the left; a page that also wants a
/// menu button adds [ShopDrawerButton] to that app bar.
class ShopDrawerScaffold extends StatelessWidget {
  const ShopDrawerScaffold({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    endDrawer: const ShopDrawer(selected: null),
    // The page inside has its own scaffold and lifts itself above the keyboard; letting this one
    // shrink as well would take the inset off twice.
    resizeToAvoidBottomInset: false,
    // The page's own app bar sits under its own scaffold, so the opener is handed down here where
    // this scaffold is the nearest one.
    body: Builder(
      builder: (context) => _DrawerOpener(
        open: () => Scaffold.of(context).openEndDrawer(),
        child: child,
      ),
    ),
  );
}

/// The drawer button for a pushed shop page's app bar: one line where that page is written.
class ShopDrawerButton extends StatelessWidget {
  const ShopDrawerButton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    return IconButton(
      tooltip: text('মেনু', 'Menu'),
      onPressed:
          _DrawerOpener.maybeOf(context) ??
          () => Scaffold.of(context).openEndDrawer(),
      icon: const Icon(Icons.menu),
    );
  }
}

class _DrawerOpener extends InheritedWidget {
  const _DrawerOpener({required this.open, required super.child});

  final VoidCallback open;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DrawerOpener>()?.open;

  @override
  bool updateShouldNotify(_DrawerOpener oldWidget) => open != oldWidget.open;
}

/// D2: "সাহায্য চাই". The app has no help screen, so this one keeps to what already exists: the
/// order list, where each order carries its own "সাহায্য চাই" message, the return request and the
/// address book. No phone number or promise is invented here.
class ShopHelpPage extends StatelessWidget {
  const ShopHelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(text('সাহায্য চাই', 'Get help'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: ShopSpace.lg),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.gutter,
              ShopSpace.gutter,
              ShopSpace.sm,
            ),
            child: Text(
              text(
                'অর্ডার খুলে "সাহায্য চাই" চাপলে আপনার কথা আমাদের কাছে পৌঁছাবে। '
                    'টাকা ফেরত, ঠিকানা বা অর্ডারের অবস্থা নিচের পাতা থেকেই দেখা যায়।',
                'Open an order and tap "Ask for help" to send us a message. '
                    'Refunds, addresses and the state of an order are on the pages below.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          _Entry(
            icon: Icons.inventory_2_outlined,
            label: text('আমার অর্ডার', 'My orders'),
            onTap: () => ShopNav.orders(context),
          ),
          _Entry(
            icon: Icons.assignment_return_outlined,
            label: text('ফেরত ও টাকা', 'Returns & refunds'),
            onTap: () => ShopNav.shortcut(context, 'returns'),
          ),
          _Entry(
            icon: Icons.place_outlined,
            label: text('আমার ঠিকানা', 'My addresses'),
            onTap: () => ShopNav.addresses(context),
          ),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = selected ? scheme.onPrimaryContainer : scheme.primary;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 56,
        color: selected ? scheme.primaryContainer : null,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Icon(icon, size: 24, color: ink),
            const SizedBox(width: ShopSpace.gutter),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
            ),
            if (badge != null)
              Container(
                constraints: const BoxConstraints(minWidth: 30),
                padding: const EdgeInsets.symmetric(
                  horizontal: ShopSpace.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondary,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  badge!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, ShopSpace.lg, 20, ShopSpace.sm),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}
