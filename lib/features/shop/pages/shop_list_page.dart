import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// One choice on S05's filter sheet and chip row, kept here so the sheet and the chips agree.
@immutable
class ShopListQuery {
  const ShopListQuery({
    this.department,
    this.sub,
    this.title,
    this.query,
    this.animal,
    this.brand,
    this.minPrice,
    this.maxPrice,
    this.inStockOnly = false,
    this.sort = 'relevance',
  });

  final String? department;
  final String? sub;
  final String? title;
  final String? query;
  final String? animal;
  final String? brand;
  final double? minPrice;
  final double? maxPrice;
  final bool inStockOnly;
  final String sort;

  bool get hasFilters =>
      animal != null ||
      brand != null ||
      (minPrice ?? 0) > 0 ||
      (maxPrice ?? 0) > 0 ||
      inStockOnly;

  int get filterCount => [
    animal,
    brand,
    (minPrice ?? 0) > 0 ? minPrice : null,
    (maxPrice ?? 0) > 0 ? maxPrice : null,
    inStockOnly ? '' : null,
  ].where((value) => value != null).length;

  /// An empty string means "not chosen", the same as null, so a removed chip never re-appears.
  static String? _clean(String? value) =>
      value == null || value.isEmpty ? null : value;

  ShopListQuery copyWith({
    String? brand,
    double? minPrice,
    double? maxPrice,
    bool? inStockOnly,
    String? animal,
    String? sort,
    String? sub,
    bool clearFilters = false,
    bool clearSub = false,
  }) => ShopListQuery(
    department: department,
    sub: clearSub ? null : _clean(sub ?? this.sub),
    title: title,
    query: query,
    // A cleared filter row drops the animal too, unless the caller names the one it keeps.
    animal: clearFilters ? _clean(animal) : _clean(animal ?? this.animal),
    brand: clearFilters ? null : _clean(brand ?? this.brand),
    minPrice: clearFilters
        ? null
        : ((minPrice ?? this.minPrice ?? 0) > 0
              ? minPrice ?? this.minPrice
              : null),
    maxPrice: clearFilters
        ? null
        : ((maxPrice ?? this.maxPrice ?? 0) > 0
              ? maxPrice ?? this.maxPrice
              : null),
    inStockOnly: clearFilters ? false : (inStockOnly ?? this.inStockOnly),
    sort: sort ?? this.sort,
  );

  String get heading =>
      title ??
      (query != null
          ? query!
          : department != null
          ? department!
          : '');
}

/// R2 — one department (or one animal) as a full page: photo banner, sub-department chips, sort and
/// "ছাঁকনি", the product count and then the endless two-column grid of the one product card. Under
/// "সব" a short row per sub-department that has products sits before the grid. An empty department
/// still opens this page with its picture, its sub-departments and a note that products are coming.
class ShopListPage extends StatefulWidget {
  const ShopListPage({required this.query, super.key});

  final ShopListQuery query;

  @override
  State<ShopListPage> createState() => _ShopListPageState();
}

class _ShopListPageState extends State<ShopListPage> {
  ShopListQuery? _query;
  ShopLoad<ShopPage>? _page;
  ShopLoad<ShopFilters>? _filters;
  ShopLoad<ShopDepartment>? _department;
  final List<ShopItem> _rows = [];
  final ScrollController _scroll = ScrollController();
  int _currentPage = 1;
  bool _more = false;
  bool _loadingMore = false;
  bool _moreFailed = false;

  /// Bumped on every filter change; an answer carrying an older number is thrown away.
  int _token = 0;

  /// One short row of products per sub-department, fetched once for the "সব" view.
  Map<String, List<ShopItem>> _sections = const {};
  bool _sectionsLoading = false;
  int _sectionsToken = 0;

  ShopListQuery get query => _query!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_query != null) return;
    _query = widget.query;
    _page = ShopLoad(_fetchFirst);
    _filters = ShopLoad(_fetchFilters);
    if (query.department != null) {
      _department = ShopLoad(_fetchDepartment)..run();
    }
    _page!.run();
    _filters!.run();
  }

  @override
  void dispose() {
    _page?.dispose();
    _filters?.dispose();
    _department?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<ShopSubDepartment> get _subs {
    final department = _department?.value;
    if (department != null && department.subs.isNotEmpty) {
      return department.subs;
    }
    return _filters?.value?.subs ?? const [];
  }

  String? get _bannerAsset {
    final department = _department?.value;
    if (department != null) return department.asset;
    final animal = widget.query.animal;
    if (animal != null) {
      for (final row in ShopSession.fallbackAnimals) {
        if (row.key == animal) return row.asset;
      }
    }
    return null;
  }

  Future<ShopPage> _products(int page) {
    final q = query;
    return ShopScope.read(context).source.products(
      department: q.department,
      sub: q.sub,
      query: q.query,
      animal: q.animal,
      brand: q.brand,
      minPrice: q.minPrice,
      maxPrice: q.maxPrice,
      inStockOnly: q.inStockOnly,
      sort: q.sort,
      page: page,
    );
  }

  Future<ShopFilters> _fetchFilters() {
    final q = query;
    return ShopScope.read(context).source.filters(
      department: q.department,
      sub: q.sub,
      query: q.query,
      animal: q.animal,
      brand: q.brand,
      minPrice: q.minPrice,
      maxPrice: q.maxPrice,
      inStockOnly: q.inStockOnly,
    );
  }

  Future<ShopDepartment> _fetchDepartment() async {
    final department = await ShopScope.read(context).source
        .department(query.department!);
    _startSections(department);
    return department;
  }

  Future<ShopPage> _fetchFirst() async {
    final token = _token;
    final page = await _products(1);
    // A late answer for an older filter must not put its rows over the newer ones.
    if (token != _token) return page;
    _rows
      ..clear()
      ..addAll(page.items);
    _currentPage = 1;
    _more = page.hasMore;
    _moreFailed = false;
    return page;
  }

  /// C8: under "সব", one short row per sub-department that has products.
  void _startSections(ShopDepartment department) {
    final subs = department.subs
        .where((sub) => sub.count > 0)
        .toList(growable: false);
    if (subs.isEmpty || !mounted) return;
    final token = ++_sectionsToken;
    final key = department.key;
    setState(() => _sectionsLoading = true);
    unawaited(() async {
      final source = ShopScope.read(context).source;
      final rows = await Future.wait(
        subs.map((sub) async {
          try {
            final page = await source.products(
              department: key,
              sub: sub.key,
              page: 1,
            );
            return MapEntry(sub.key, page.items.take(8).toList());
          } catch (_) {
            // One sub-department that fails leaves the rest of the page alone.
            return MapEntry(sub.key, const <ShopItem>[]);
          }
        }),
      );
      if (!mounted || token != _sectionsToken) return;
      setState(() {
        _sections = Map.fromEntries(rows);
        _sectionsLoading = false;
      });
    }());
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_more) return;
    final token = _token;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    try {
      final next = await _products(_currentPage + 1);
      if (!mounted || token != _token) return;
      setState(() {
        _rows.addAll(next.items);
        _currentPage += 1;
        _more = next.hasMore;
      });
    } catch (_) {
      if (mounted && token == _token) setState(() => _moreFailed = true);
    } finally {
      if (mounted && token == _token) {
        setState(() => _loadingMore = false);
      }
    }
  }

  void _apply(ShopListQuery next) {
    setState(() {
      _query = next;
      _more = false;
      _loadingMore = false;
      _moreFailed = false;
    });
    _token += 1;
    // A call may still be in flight for the previous choice: wait for it, then run this one.
    _page!.runAfterBusy();
    _filters!.runAfterBusy();
  }

  Future<void> _openFilters() async {
    final filters = _filters?.value;
    if (filters == null) return;
    final session = ShopScope.read(context);
    final next = await showModalBottomSheet<ShopListQuery>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // A modal sheet is built in the root navigator's overlay, which sits above the shop tab and
      // therefore outside its ShopScope; re-providing it here keeps the sheet's lookups working.
      builder: (context) => ShopScope(
        session: session,
        child: ShopFilterSheet(current: query, filters: filters),
      ),
    );
    if (next != null) _apply(next);
  }

  /// The animal that belongs to the page itself, not one picked in the filter sheet.
  bool get _animalIsContext =>
      widget.query.animal != null && query.animal == widget.query.animal;

  bool get _canClear =>
      query.sub != null ||
      query.brand != null ||
      (query.minPrice ?? 0) > 0 ||
      (query.maxPrice ?? 0) > 0 ||
      query.inStockOnly ||
      (query.animal != null && !_animalIsContext);

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final loads = Listenable.merge([_page!, _filters!, ?_department]);
    return AnimatedBuilder(
      animation: loads,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(
            query.title ??
                (query.query != null
                    ? text('খোঁজা', 'Search results')
                    : text('পণ্য', 'Products')),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              onPressed: () => ShopNav.search(context),
              tooltip: text('পণ্য খুঁজুন', 'Search products'),
              icon: const Icon(Icons.search),
            ),
            const ShopCartAction(),
          ],
        ),
        body: ShopLoadView<ShopPage>(
          load: _page!,
          text: text,
          onRefresh: _page!.run,
          builder: (context, _) => _content(context, text),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ShopText text) {
    final banner = _bannerAsset;
    final subs = _subs;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 400) _loadMore();
        return false;
      },
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          if (banner != null)
            SliverToBoxAdapter(child: _bannerView(context, banner)),
          if (subs.isNotEmpty)
            SliverToBoxAdapter(child: _subChips(context, text, subs)),
          SliverToBoxAdapter(child: _bar(context, text)),
          if (_rows.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: _empty(text))
          else ...[
            if (query.sub == null && query.department != null)
              SliverToBoxAdapter(child: _sectionsView(context, text, subs)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
              sliver: SliverGrid(
                gridDelegate: shopTwoColumnGrid(context),
                delegate: SliverChildBuilderDelegate(
                  (context, index) =>
                      ShopNav.productCard(context, _rows[index]),
                  childCount: _rows.length,
                ),
              ),
            ),
            SliverToBoxAdapter(child: _footer(context, text)),
          ],
        ],
      ),
    );
  }

  Widget _bannerView(BuildContext context, String asset) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 2.5,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => ColoredBox(
          color: scheme.surfaceContainerLow,
          child: Icon(Icons.category_outlined, size: 48, color: scheme.primary),
        ),
      ),
    );
  }

  Widget _subChips(
    BuildContext context,
    ShopText text,
    List<ShopSubDepartment> subs,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text('কোন ধরনের?', 'Which kind?'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ShopSpace.sm),
          Wrap(
            spacing: ShopSpace.sm,
            runSpacing: ShopSpace.sm,
            children: [
              _choiceChip(
                context,
                text('সব', 'All'),
                query.sub == null,
                () => _apply(query.copyWith(clearSub: true)),
              ),
              for (final sub in subs)
                _choiceChip(
                  context,
                  sub.name(text.bengali),
                  query.sub == sub.key,
                  () => _apply(query.copyWith(sub: sub.key)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _choiceChip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: scheme.primary,
      backgroundColor: scheme.surface,
      side: BorderSide(
        color: selected ? scheme.primary : scheme.outlineVariant,
      ),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? scheme.onPrimary : scheme.onSurface,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShopSpace.md),
      ),
    );
  }

  Widget _bar(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = _page!.value?.total ?? _rows.length;
    final count = query.filterCount;
    final active = <Widget>[
      if (query.animal != null && !_animalIsContext)
        _chip(
          context,
          shopAnimalName(query.animal!, text.bengali),
          () => _apply(query.copyWith(animal: '')),
        ),
      if (query.brand != null)
        _chip(context, query.brand!, () => _apply(query.copyWith(brand: ''))),
      if ((query.minPrice ?? 0) > 0 || (query.maxPrice ?? 0) > 0)
        _chip(
          context,
          '${shopTaka(query.minPrice ?? 0, bengali: text.bengali)} – '
          '${shopTaka(query.maxPrice ?? 0, bengali: text.bengali)}',
          () => _apply(query.copyWith(minPrice: 0, maxPrice: 0)),
        ),
      if (query.inStockOnly)
        _chip(
          context,
          text('শুধু মজুদ থাকা', 'In stock only'),
          () => _apply(query.copyWith(inStockOnly: false)),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ShopSpace.sm,
            runSpacing: ShopSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                text(
                  '${shopNumber(total, bengali: text.bengali)}টি পণ্য',
                  '${shopNumber(total, bengali: false)} products',
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (sort) => _apply(query.copyWith(sort: sort)),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'relevance',
                    child: Text(text('আগে যেগুলো আছে', 'Available first')),
                  ),
                  PopupMenuItem(
                    value: 'newest',
                    child: Text(text('নতুন আগে', 'Newest')),
                  ),
                  PopupMenuItem(
                    value: 'price_asc',
                    child: Text(text('দাম কম থেকে', 'Price low to high')),
                  ),
                  PopupMenuItem(
                    value: 'price_desc',
                    child: Text(text('দাম বেশি থেকে', 'Price high to low')),
                  ),
                ],
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: ShopSpace.md),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(
                      ShopSpace.controlRadius,
                    ),
                  ),
                  child: Text(switch (query.sort) {
                    'newest' => text('নতুন আগে', 'Newest'),
                    'price_asc' => text('দাম কম থেকে', 'Low to high'),
                    'price_desc' => text('দাম বেশি থেকে', 'High to low'),
                    _ => text('আগে যেগুলো আছে', 'Available first'),
                  }, style: theme.textTheme.labelLarge),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _openFilters,
                icon: const Icon(Icons.tune, size: 18),
                label: Text(
                  count > 0
                      ? text(
                          'ছাঁকনি (${shopNumber(count, bengali: text.bengali)})',
                          'Filters ($count)',
                        )
                      : text('ছাঁকনি', 'Filters'),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: scheme.surface,
                  side: BorderSide(color: scheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ShopSpace.controlRadius,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (active.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: ShopSpace.sm),
              child: Wrap(
                spacing: ShopSpace.sm,
                runSpacing: ShopSpace.sm,
                children: active,
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, VoidCallback onRemove) =>
      InputChip(
        label: Text(label),
        onDeleted: onRemove,
        deleteIcon: const Icon(Icons.close, size: 16),
        deleteButtonTooltipMessage: ShopScope.of(context)
            .text('সরান', 'Remove'),
      );

  Widget _sectionsView(
    BuildContext context,
    ShopText text,
    List<ShopSubDepartment> subs,
  ) {
    final withRows = subs.where((sub) => sub.count > 0).toList(growable: false);
    if (withRows.isEmpty) return const SizedBox.shrink();
    final cardWidth =
        (MediaQuery.sizeOf(context).width -
            ShopSpace.gutter * 2 -
            ShopSpace.md) /
        2;
    final rowHeight = shopCardRowHeight(context, cardWidth);
    if (_sectionsLoading && _sections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          ShopSpace.gutter,
          ShopSpace.lg,
          ShopSpace.gutter,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShopSkeleton(height: 18, width: 140),
            const SizedBox(height: ShopSpace.md),
            SizedBox(
              height: rowHeight,
              child: Row(
                children: [
                  Expanded(
                    child: ShopSkeleton(
                      height: rowHeight,
                      radius: ShopSpace.cardRadius,
                    ),
                  ),
                  const SizedBox(width: ShopSpace.md),
                  Expanded(
                    child: ShopSkeleton(
                      height: rowHeight,
                      radius: ShopSpace.cardRadius,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sub in withRows)
          if ((_sections[sub.key] ?? const <ShopItem>[]).isNotEmpty) ...[
            ShopSectionHeader(
              title: sub.name(text.bengali),
              actionLabel: text('সব দেখুন', 'See all'),
              onAction: () => _apply(query.copyWith(sub: sub.key)),
            ),
            SizedBox(
              height: rowHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: ShopSpace.gutter,
                ),
                itemCount: _sections[sub.key]!.length,
                separatorBuilder: (_, _) => const SizedBox(width: ShopSpace.md),
                itemBuilder: (context, index) => SizedBox(
                  width: cardWidth,
                  child: ShopNav.productCard(
                    context,
                    _sections[sub.key]![index],
                  ),
                ),
              ),
            ),
          ],
      ],
    );
  }

  Widget _footer(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_moreFailed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          ShopSpace.gutter,
          ShopSpace.lg,
          ShopSpace.gutter,
          ShopSpace.xl,
        ),
        child: Column(
          children: [
            Text(
              text('আরও পণ্য আনা যায়নি।', 'Could not load more products.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: ShopSpace.sm),
            TextButton.icon(
              onPressed: _loadMore,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(text('আবার চেষ্টা করুন', 'Try again')),
            ),
          ],
        ),
      );
    }
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        ShopSpace.xl,
      ),
      child: Column(
        children: [
          if (_more) ...[
            if (_loadingMore) ...[
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(height: ShopSpace.sm),
            ],
            Text(
              text(
                'নিচে নামলে আরও পণ্য নিজে থেকে আসবে',
                'More products load as you scroll',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ] else
            Text(
              text('সব পণ্য দেখা হয়ে গেছে', 'That is every product'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    // A first page shorter than the screen has nothing to scroll, so the footer itself asks for the
    // next page the moment it is built.
    if (!_more) return content;
    return _LoadMoreSentinel(onShow: _loadMore, child: content);
  }

  Widget _empty(ShopText text) {
    final comingSoon = !_canClear && query.department != null;
    return ShopEmptyState(
      icon: _canClear ? Icons.search_off : Icons.inventory_2_outlined,
      title: comingSoon
          ? text(
              'এই বিভাগের পণ্য শিগগির আসছে',
              'Products in this department are coming soon',
            )
          : text('কিছু পাওয়া যায়নি', 'Nothing found'),
      body: _canClear
          ? text(
              'ছাঁকনি সরিয়ে আবার দেখুন।',
              'Clear the filters and look again.',
            )
          : comingSoon
          ? text(
              'নতুন পণ্য এলে এখানেই দেখা যাবে।',
              'New products will appear here.',
            )
          : text('এখানে এখন কোনো পণ্য নেই।', 'There are no products here yet.'),
      actionLabel: _canClear ? text('ছাঁকনি সরান', 'Clear filters') : null,
      onAction: _canClear
          ? () => _apply(
              query.copyWith(
                clearFilters: true,
                clearSub: true,
                animal: widget.query.animal ?? '',
              ),
            )
          : null,
    );
  }
}

/// S06 — animal, price, brand and stock. Only the values that exist in the current result are
/// offered, and the button says how many rows the choices leave.
class ShopFilterSheet extends StatefulWidget {
  const ShopFilterSheet({
    required this.current,
    required this.filters,
    super.key,
  });

  final ShopListQuery current;
  final ShopFilters filters;

  @override
  State<ShopFilterSheet> createState() => _ShopFilterSheetState();
}

class _ShopFilterSheetState extends State<ShopFilterSheet> {
  late ShopListQuery _draft = widget.current;
  late final TextEditingController _min = TextEditingController(
    text: widget.current.minPrice == null
        ? ''
        : widget.current.minPrice!.toStringAsFixed(0),
  );
  late final TextEditingController _max = TextEditingController(
    text: widget.current.maxPrice == null
        ? ''
        : widget.current.maxPrice!.toStringAsFixed(0),
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    final range = widget.filters.priceRange;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  ShopSpace.gutter,
                  0,
                  ShopSpace.gutter,
                  ShopSpace.md,
                ),
                children: [
                  if (widget.filters.animals.isNotEmpty) ...[
                    _label(text('প্রাণী', 'Animal'), theme),
                    Wrap(
                      spacing: ShopSpace.sm,
                      runSpacing: ShopSpace.sm,
                      children: [
                        for (final animal in widget.filters.animals)
                          ChoiceChip(
                            label: Text(
                              '${shopAnimalName(animal.key, text.bengali)} '
                              '(${shopNumber(animal.count, bengali: text.bengali)})',
                            ),
                            selected: _draft.animal == animal.key,
                            onSelected: (on) => setState(
                              () => _draft = on
                                  ? _draft.copyWith(animal: animal.key)
                                  : _draft.copyWith(animal: ''),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (range != null && range.max > range.min) ...[
                    _label(text('দাম', 'Price'), theme),
                    Text(
                      text(
                        '${shopTaka(range.min, bengali: text.bengali)} থেকে '
                            '${shopTaka(range.max, bengali: text.bengali)}',
                        '${shopTaka(range.min, bengali: false)} to '
                            '${shopTaka(range.max, bengali: false)}',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: ShopSpace.sm),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _min,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: text('সর্বনিম্ন', 'Lowest'),
                              isDense: true,
                            ),
                            onChanged: _readPrice,
                          ),
                        ),
                        const SizedBox(width: ShopSpace.md),
                        Expanded(
                          child: TextField(
                            controller: _max,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: text('সর্বোচ্চ', 'Highest'),
                              isDense: true,
                            ),
                            onChanged: _readPrice,
                          ),
                        ),
                      ],
                    ),
                    RangeSlider(
                      values: RangeValues(
                        (_draft.minPrice ?? range.min).clamp(
                          range.min,
                          range.max,
                        ),
                        (_draft.maxPrice ?? range.max).clamp(
                          range.min,
                          range.max,
                        ),
                      ),
                      min: range.min,
                      max: range.max,
                      divisions: range.max > range.min
                          ? ((range.max - range.min) / 10).ceil().clamp(1, 60)
                          : null,
                      labels: RangeLabels(
                        shopTaka(
                          _draft.minPrice ?? range.min,
                          bengali: text.bengali,
                        ),
                        shopTaka(
                          _draft.maxPrice ?? range.max,
                          bengali: text.bengali,
                        ),
                      ),
                      onChanged: (values) => setState(() {
                        _draft = _draft.copyWith(
                          minPrice: values.start.roundToDouble(),
                          maxPrice: values.end.roundToDouble(),
                        );
                        _min.text = values.start.toStringAsFixed(0);
                        _max.text = values.end.toStringAsFixed(0);
                      }),
                    ),
                  ],
                  if (widget.filters.brands.isNotEmpty) ...[
                    _label(text('ব্র্যান্ড', 'Brand'), theme),
                    Wrap(
                      spacing: ShopSpace.sm,
                      runSpacing: ShopSpace.sm,
                      children: [
                        for (final brand in widget.filters.brands)
                          FilterChip(
                            label: Text(brand),
                            selected: _draft.brand == brand,
                            onSelected: (on) => setState(
                              () => _draft = on
                                  ? _draft.copyWith(brand: brand)
                                  : _draft.copyWith(brand: ''),
                            ),
                          ),
                      ],
                    ),
                  ],
                  _label(text('অন্য', 'Other'), theme),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _draft.inStockOnly,
                    onChanged: (on) => setState(
                      () => _draft = _draft.copyWith(inStockOnly: on),
                    ),
                    title: Text(text('শুধু মজুদ থাকা', 'In stock only')),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ShopSpace.gutter,
                0,
                ShopSpace.gutter,
                ShopSpace.md,
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _draft = _draft.copyWith(clearFilters: true);
                      _min.clear();
                      _max.clear();
                    }),
                    child: Text(text('সব সরান', 'Clear all')),
                  ),
                  const SizedBox(width: ShopSpace.md),
                  Expanded(
                    child: ShopPrimaryButton(
                      label: text(
                        '${shopNumber(widget.filters.total)}টি ফলাফল',
                        '${widget.filters.total} results',
                      ),
                      onPressed: () => Navigator.of(context).pop(_draft),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _readPrice(String _) {
    setState(() {
      _draft = _draft.copyWith(
        minPrice: double.tryParse(_min.text.trim()),
        maxPrice: double.tryParse(_max.text.trim()),
      );
    });
  }

  Widget _label(String value, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(top: ShopSpace.lg, bottom: ShopSpace.sm),
    child: Text(
      value,
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// C9: asks for the next page once the footer is really on screen, which is the only nudge a first
/// page shorter than the phone gives.
class _LoadMoreSentinel extends StatefulWidget {
  const _LoadMoreSentinel({required this.onShow, required this.child});

  final VoidCallback onShow;
  final Widget child;

  @override
  State<_LoadMoreSentinel> createState() => _LoadMoreSentinelState();
}

class _LoadMoreSentinelState extends State<_LoadMoreSentinel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShow();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
