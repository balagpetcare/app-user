import 'package:material_ui/material_ui.dart';

import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_list_page.dart';
import 'shop_nav.dart';

/// S01 — the shop's front door, in the order R1 draws it (C7): search and basket, the delivery
/// place, all the departments, the eight animals, the prescription card when the server sent one,
/// the three shelves as side-scrolling rows of the one product card, then "সব পণ্য" as an endless
/// two-column list. "আমার কেনাকাটা" is gone from here; it lives in the shop drawer.
class ShopHomePage extends StatefulWidget {
  const ShopHomePage({this.onOpenSearch, super.key});

  final VoidCallback? onOpenSearch;

  @override
  State<ShopHomePage> createState() => _ShopHomePageState();
}

class _ShopHomePageState extends State<ShopHomePage> {
  final ScrollController _scroll = ScrollController();

  ShopLoad<ShopHome>? _home;
  ShopLoad<List<ShopAddress>>? _addresses;
  String? _areaText;
  bool _signedInLoaded = false;

  /// "সব পণ্য": the rows pulled so far, and how the next page is doing.
  final List<ShopItem> _rows = <ShopItem>[];
  int _pageNo = 0;
  bool _more = true;
  bool _rowsBusy = false;
  bool _moreFailed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = ShopScope.of(context);
    if (_home == null) {
      _home = ShopLoad(session.source.home)..run();
      _rowsBusy = true;
      _fetchNext();
    }
    // On a cold start the first request can go out before the saved session is restored, and the
    // answered home then carries no address or order summary. Load them once signed in.
    if (session.signedIn && !_signedInLoaded) {
      _signedInLoaded = true;
      _addresses = ShopLoad(session.source.addresses)..addListener(_pickArea);
      _addresses!.run();
      _home?.runAfterBusy();
    }
  }

  void _pickArea() {
    final rows = _addresses?.value;
    if (rows == null || rows.isEmpty) return;
    final chosen = rows.firstWhere(
      (row) => row.isDefault,
      orElse: () => rows.first,
    );
    setState(() {
      _areaText = chosen.areaText;
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _addresses?.removeListener(_pickArea);
    _home?.dispose();
    _addresses?.dispose();
    super.dispose();
  }

  /// The page is long, so the next page of "সব পণ্য" is asked for before the last row is reached.
  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 700) _loadMore();
  }

  Future<void> _loadMore({bool retry = false}) async {
    if (_rowsBusy) return;
    if (!retry && (!_more || _moreFailed)) return;
    setState(() {
      _rowsBusy = true;
      if (retry) _moreFailed = false;
    });
    await _fetchNext();
  }

  Future<void> _fetchNext() async {
    try {
      final page = await ShopScope.read(context).source
          .products(page: _pageNo + 1);
      if (!mounted) return;
      setState(() {
        _rows.addAll(page.items);
        _pageNo += 1;
        _more = page.hasMore;
        _rowsBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _rowsBusy = false;
        _moreFailed = true;
      });
    }
  }

  Future<void> _reloadProducts() async {
    if (_rowsBusy) return;
    setState(() {
      _rows.clear();
      _pageNo = 0;
      _more = true;
      _moreFailed = false;
    });
    await _loadMore();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _home?.run() ?? Future<void>.value(),
      _reloadProducts(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _home;
    if (load == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Listenable.merge([load, session.cart]),
      builder: (context, _) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(child: _searchRow(context, session, text)),
                SliverToBoxAdapter(child: _deliveryRow(context, session, text)),
                ..._body(context, session, text),
                // Room for the bottom navigation bar of the app shell.
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// C1 and C2: the field and the basket, side by side and the same height. The header above them
  /// belongs to the app shell and carries the shop drawer.
  Widget _searchRow(BuildContext context, ShopSession session, ShopText text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.sm,
        ShopSpace.gutter,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: ShopSearchField(
              text: text,
              onTap: widget.onOpenSearch ?? () => ShopNav.search(context),
            ),
          ),
          const SizedBox(width: ShopSpace.md),
          ShopBasketButton(
            count: session.cart.count,
            text: text,
            onTap: () => ShopNav.cart(context),
          ),
        ],
      ),
    );
  }

  Widget _deliveryRow(
    BuildContext context,
    ShopSession session,
    ShopText text,
  ) {
    final theme = Theme.of(context);
    final value = _home?.value;
    final area = _areaText;
    final fee = value?.deliveryFeeBdt;
    final free = value?.freeDeliveryOverBdt;
    final String detail;
    if (area != null && area.isNotEmpty) {
      detail = area;
    } else if (fee != null) {
      detail = free == null || free <= 0
          ? text(
              'ডেলিভারি খরচ ${shopTaka(fee, bengali: text.bengali)}',
              'Delivery ${shopTaka(fee, bengali: text.bengali)}',
            )
          : text(
              'ডেলিভারি ${shopTaka(fee, bengali: text.bengali)} · '
                  '${shopTaka(free, bengali: text.bengali)}-এর বেশি হলে ফ্রি',
              'Delivery ${shopTaka(fee, bengali: text.bengali)} · '
                  'free over ${shopTaka(free, bengali: text.bengali)}',
            );
    } else {
      detail = text('ডেলিভারি খরচ মোটে যোগ হবে', 'Delivery added at checkout');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.md,
        ShopSpace.sm,
        0,
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: ShopSpace.xs),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${text('পৌঁছাবে:', 'Deliver to:')} ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  TextSpan(
                    text: detail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () async {
              await ShopNav.addresses(context);
              // The customer may have changed the main address there.
              if (mounted) _addresses?.run();
            },
            child: Text(text('বদলান', 'Change')),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, ShopSession session, ShopText text) {
    final load = _home!;
    final home = load.value;
    if (home == null) {
      final failure = load.failure;
      if (failure != null && !load.busy) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ShopErrorView(
              message: text.bengali ? failure.bn : failure.en,
              offline: failure.recovery == ShopRecovery.offline,
              onRetry: () => load.run(),
              retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
            ),
          ),
        ];
      }
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(ShopSpace.gutter),
            child: ShopSkeleton(height: 300, radius: 16),
          ),
        ),
      ];
    }

    final departments = home.departments;
    final animals = home.animals.isEmpty
        ? ShopSession.fallbackAnimals
        : home.animals;
    final shelves = _shelves(home, text);
    return [
      if (departments.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: ShopSectionHeader(
            title: text('কোন বিভাগে খুঁজবেন?', 'Which department?'),
            actionLabel: text('সব বিভাগ', 'All departments'),
            onAction: () => ShopNav.departments(context),
          ),
        ),
        _departmentGrid(context, departments, text),
      ],
      SliverToBoxAdapter(
        child: ShopSectionHeader(
          title: text('কোন প্রাণীর জন্য?', 'For which animal?'),
        ),
      ),
      _animalGrid(context, animals, text),
      if (home.prescription != null)
        SliverToBoxAdapter(
          child: _PrescriptionCard(
            prescription: home.prescription!,
            text: text,
            onTap: () => ShopNav.prescription(context, home.prescription!.id),
          ),
        ),
      for (final shelf in shelves)
        SliverToBoxAdapter(child: _shelfRow(context, text, shelf)),
      if (shelves.isNotEmpty)
        SliverToBoxAdapter(child: _moreBelow(context, text)),
      SliverToBoxAdapter(
        child: ShopSectionHeader(title: text('সব পণ্য', 'All products')),
      ),
      ..._productSlivers(context, text),
    ];
  }

  /// The three shelves C7 names, in that order, whatever else the reply carries.
  List<({String key, String title, List<ShopItem> rows})> _shelves(
    ShopHome home,
    ShopText text,
  ) {
    const order = [
      ('new', 'নতুন এসেছে', 'New arrivals'),
      ('cheap', 'কম দামে', 'Low price'),
      ('medicine', 'ওষুধ ও ভিটামিন', 'Medicine and vitamins'),
    ];
    final byKey = <String, ShopHomeShelf>{
      for (final shelf in home.shelves) shelf.key: shelf,
    };
    return [
      for (final (key, bn, en) in order)
        if ((byKey[key]?.rows ?? const <ShopItem>[]).isNotEmpty)
          (key: key, title: text(bn, en), rows: byKey[key]!.rows),
    ];
  }

  /// Three to a row, two only when a large text scale meets a 320 dp screen (C3). The tile is the
  /// photo plus a name strip of the same height on every tile, so no row is ragged.
  Widget _departmentGrid(
    BuildContext context,
    List<ShopDepartment> departments,
    ShopText text,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final largeText = scaler.scale(100) / 100 > 1.2;
    final columns = width < 340 && largeText ? 2 : 3;
    final gap = ShopSpace.md;
    final nameHeight = scaler.scale(12) * 1.2 * 2 + 12;
    final tileWidth =
        (width - ShopSpace.gutter * 2 - gap * (columns - 1)) / columns;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          mainAxisExtent: tileWidth + nameHeight,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final department = departments[index];
          return ShopDepartmentCard(
            department: department,
            text: text,
            nameHeight: nameHeight,
            onTap: () => ShopNav.departmentList(
              context,
              department.key,
              department.name(text.bengali),
            ),
          );
        }, childCount: departments.length),
      ),
    );
  }

  /// B4: all eight animals, four to a row, with their photos.
  Widget _animalGrid(
    BuildContext context,
    List<ShopAnimal> animals,
    ShopText text,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width;
    const columns = 4;
    const gap = ShopSpace.sm;
    final nameHeight = scaler.scale(12) * 1.2 + 10;
    final tileWidth =
        (width - ShopSpace.gutter * 2 - gap * (columns - 1)) / columns;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          mainAxisExtent: tileWidth + nameHeight,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final animal = animals[index];
          return ShopAnimalCard(
            animal: animal,
            text: text,
            nameHeight: nameHeight,
            onTap: () => ShopNav.animal(context, animal.key),
          );
        }, childCount: animals.length),
      ),
    );
  }

  Widget _shelfRow(
    BuildContext context,
    ShopText text,
    ({String key, String title, List<ShopItem> rows}) shelf,
  ) {
    final cardWidth =
        (MediaQuery.sizeOf(context).width -
            ShopSpace.gutter * 2 -
            ShopSpace.md) /
        2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShopSectionHeader(
          title: shelf.title,
          actionLabel: text('সব দেখুন', 'See all'),
          onAction: () => _seeAll(context, shelf.key, shelf.title),
        ),
        SizedBox(
          height: shopCardRowHeight(context, cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
            itemCount: shelf.rows.length,
            separatorBuilder: (_, _) => const SizedBox(width: ShopSpace.md),
            itemBuilder: (context, index) => SizedBox(
              width: cardWidth,
              child: ShopNav.productCard(context, shelf.rows[index]),
            ),
          ),
        ),
      ],
    );
  }

  /// "সব দেখুন" opens the same list the shelf came from: newest, cheapest, or the medicine
  /// department, never an unfiltered list under a shelf's name.
  void _seeAll(BuildContext context, String key, String title) => switch (key) {
    'new' => ShopNav.list(
      context,
      title: title,
      query: ShopListQuery(title: title, sort: 'newest'),
    ),
    'cheap' => ShopNav.list(
      context,
      title: title,
      query: ShopListQuery(title: title, sort: 'price_asc'),
    ),
    _ => ShopNav.departmentList(context, 'medicine', title),
  };

  Widget _moreBelow(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        0,
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: ShopSpace.md),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          text('আরও পণ্য আসছে, নিচে নামুন', 'More products below, scroll down'),
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(color: scheme.primary),
        ),
      ),
    );
  }

  List<Widget> _productSlivers(BuildContext context, ShopText text) {
    if (_rows.isEmpty) {
      if (_rowsBusy) {
        return const [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(ShopSpace.gutter),
              child: ShopSkeleton(height: 260, radius: 16),
            ),
          ),
        ];
      }
      if (_moreFailed) {
        return [
          SliverToBoxAdapter(
            child: ShopErrorView(
              message: text(
                'পণ্যের তালিকা আনা যায়নি।',
                'Could not load the products.',
              ),
              onRetry: () => _loadMore(retry: true),
              retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
            ),
          ),
        ];
      }
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
        sliver: SliverGrid(
          gridDelegate: shopTwoColumnGrid(context),
          delegate: SliverChildBuilderDelegate(
            (context, index) => ShopNav.productCard(context, _rows[index]),
            childCount: _rows.length,
          ),
        ),
      ),
      SliverToBoxAdapter(child: _listFooter(context, text)),
    ];
  }

  Widget _listFooter(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        ShopSpace.xl,
      ),
      child: Column(
        children: [
          if (_moreFailed) ...[
            Text(
              text('আরও পণ্য আনা যায়নি।', 'Could not load more products.'),
              textAlign: TextAlign.center,
              style: muted,
            ),
            const SizedBox(height: ShopSpace.sm),
            TextButton.icon(
              onPressed: () => _loadMore(retry: true),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(text('আবার চেষ্টা করুন', 'Try again')),
            ),
          ] else if (_more) ...[
            if (_rowsBusy)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            if (_rowsBusy) const SizedBox(height: ShopSpace.sm),
            Text(
              text(
                'নিচে নামলে আরও পণ্য নিজে থেকে আসবে',
                'More products load as you scroll',
              ),
              textAlign: TextAlign.center,
              style: muted,
            ),
          ] else
            Text(
              text('সব পণ্য দেখা হয়ে গেছে', 'That is every product'),
              textAlign: TextAlign.center,
              style: muted,
            ),
        ],
      ),
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard({
    required this.prescription,
    required this.text,
    required this.onTap,
  });

  final ShopPrescription prescription;
  final ShopText text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = prescription.medicines.where((m) => m.buyable).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        0,
      ),
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(ShopSpace.lg),
            child: Row(
              children: [
                Icon(
                  Icons.description_outlined,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: ShopSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text(
                          'প্রেসক্রিপশনের ওষুধ কিনুন',
                          'Buy the prescribed medicines',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text(
                          '${shopNumber(count)}টি ওষুধ পাওয়া গেছে',
                          '$count medicines available',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      if (prescription.doctorName != null)
                        Text(
                          prescription.doctorName!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: ShopSpace.sm),
                Text(
                  text('দেখুন', 'See'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
