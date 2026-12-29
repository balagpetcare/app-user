import 'package:material_ui/material_ui.dart';

import '../../../core/theme/semantic_roles.dart';
import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// S07 and S10 — one product. A medicine is the same page with the facts a medicine has.
///
/// E5 order: gallery, brand, name, rating, price and stock, variants, comparison, delivery,
/// prescription note, পণ্যের বিস্তারিত, বর্ণনা, উপাদান, ব্যবহারের নিয়ম, সতর্কতা, মতামত, প্রশ্ন,
/// একই রকম পণ্য. A section without data is left out, except মতামত and প্রশ্ন.
class ShopProductPage extends StatefulWidget {
  const ShopProductPage({required this.kind, required this.id, super.key});

  final String kind;
  final String id;

  @override
  State<ShopProductPage> createState() => _ShopProductPageState();
}

class _ShopProductPageState extends State<ShopProductPage> {
  ShopLoad<ShopProduct>? _load;
  ShopLoad<ShopQuote>? _quote;
  ShopLoad<List<ShopAddress>>? _addresses;

  final PageController _pages = PageController();
  final List<GlobalKey> _thumbKeys = [];

  String? _variantId;
  int _quantity = 1;
  int _photo = 0;
  bool _wishlisted = false;
  bool _alertOn = false;
  bool _sending = false;
  bool _descriptionOpen = false;

  ShopProduct? get _product => _load?.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_load != null) return;
    final session = ShopScope.of(context);
    _load = ShopLoad(() async {
      final detail = await session.source.product(
        widget.kind,
        widget.id,
        variantId: _variantId,
      );
      _wishlisted = detail.wishlistedVariantId != null;
      _alertOn = detail.alertVariantId != null;
      return detail;
    });
    _load!.run();
    // E4: the basket value behind "আর ৳ ৫৬০ কিনলে ডেলিভারি ফ্রি" is only known by the server,
    // because the phone never stores a price. An empty basket needs no call.
    if (!session.cart.isEmpty) {
      _quote = ShopLoad(() => session.source.quote(session.cart.lines))..run();
    }
    if (session.signedIn) {
      _addresses = ShopLoad(session.source.addresses)..run();
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _load?.dispose();
    _quote?.dispose();
    _addresses?.dispose();
    super.dispose();
  }

  ShopVariant? get _selectedVariant {
    final product = _product;
    if (product == null || product.variants.isEmpty) return null;
    return product.variants.firstWhere(
      (variant) => variant.id == _variantId,
      orElse: () => product.variants.first,
    );
  }

  String? get _currentVariantId =>
      _variantId ??
      (_product?.variants.isNotEmpty ?? false
          ? _product!.variants.first.id
          : null);

  /// AVAILABLE, OUT_OF_STOCK or NOT_FOR_SALE for the variant on screen. Without a variant there is
  /// nothing of ours to sell.
  String get _availability =>
      _selectedVariant?.availability ?? shopAvailabilityNotForSale;

  bool get _buyable =>
      _availability == shopAvailabilityAvailable &&
      (_selectedVariant?.priceBdt ?? 0) > 0;

  Future<void> _chooseVariant(ShopVariant variant) async {
    setState(() {
      _variantId = variant.id;
      _quantity = 1;
    });
    await _load!.run();
  }

  Future<void> _toggleWishlist() async {
    final session = ShopScope.read(context);
    if (!await ShopNav.requireSignIn(context)) return;
    final variantId = _currentVariantId;
    if (variantId == null || !mounted) return;
    setState(() => _sending = true);
    final ok = await shopGuard(context, () async {
      if (_wishlisted) {
        await session.source.removeWishlist(widget.kind, variantId);
      } else {
        await session.source.addWishlist(widget.kind, variantId);
      }
    });
    if (mounted) {
      setState(() {
        _sending = false;
        if (ok) _wishlisted = !_wishlisted;
      });
    }
  }

  Future<void> _toggleAlert() async {
    final session = ShopScope.read(context);
    if (!await ShopNav.requireSignIn(context)) return;
    final variantId = _currentVariantId;
    if (variantId == null || !mounted) return;
    setState(() => _sending = true);
    final ok = await shopGuard(context, () async {
      if (_alertOn) {
        await session.source.removeStockAlert(widget.kind, variantId);
      } else {
        await session.source.addStockAlert(widget.kind, variantId);
      }
    });
    if (mounted) {
      setState(() {
        _sending = false;
        if (ok) _alertOn = !_alertOn;
      });
    }
  }

  Future<void> _addToCart({int? quantity}) async {
    final product = _product;
    final variant = _selectedVariant;
    if (product == null || variant == null) return;
    await ShopScope.read(context).cart.put(
      kind: product.kind,
      variantId: variant.id,
      quantity: quantity ?? _quantity,
      name: product.name,
      pack: variant.pack,
      photo: product.photos.isEmpty ? null : product.photos.first,
    );
    if (!mounted) return;
    final text = ShopScope.read(context).text;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text('ঝুড়িতে যোগ হয়েছে', 'Added to your basket')),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          action: SnackBarAction(
            label: text('ঝুড়ি দেখুন', 'View basket'),
            onPressed: () => ShopNav.cart(context),
          ),
        ),
      );
  }

  /// E2: the full-screen viewer, opened at the photo that was tapped, and the page keeps the photo
  /// the customer last saw.
  Future<void> _openViewer(ShopText text, ShopProduct product) async {
    if (product.photos.isEmpty) return;
    final session = ShopScope.read(context);
    final last = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => ShopScope(
          session: session,
          child: _ShopPhotoViewerPage(
            photos: product.photos,
            initial: _photo.clamp(0, product.photos.length - 1),
            name: product.name,
            footer: _viewerFooter(text, product),
          ),
        ),
      ),
    );
    if (!mounted || last == null || last == _photo) return;
    _selectPhoto(last);
  }

  void _selectPhoto(int index) {
    final product = _product;
    if (product == null || product.photos.isEmpty) return;
    final target = index.clamp(0, product.photos.length - 1);
    setState(() => _photo = target);
    if (_pages.hasClients && (_pages.page?.round() ?? 0) != target) {
      _pages.animateToPage(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
    // E1: the marked thumbnail is brought into view, so a gallery of eight never hides it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final thumb = target < _thumbKeys.length
          ? _thumbKeys[target].currentContext
          : null;
      if (thumb == null) return;
      Scrollable.ensureVisible(
        thumb,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _changeAddress() async {
    await ShopNav.addresses(context);
    if (!mounted) return;
    if (_addresses == null && ShopScope.read(context).signedIn) {
      _addresses = ShopLoad(ShopScope.read(context).source.addresses)..run();
      setState(() {});
      return;
    }
    await _addresses?.run();
  }

  Future<void> _askQuestion() async {
    final text = ShopScope.read(context).text;
    final controller = TextEditingController();
    final question = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('প্রশ্ন করুন', 'Ask a question')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          maxLength: 500,
          decoration: InputDecoration(
            hintText: text(
              'এই পণ্য নিয়ে যা জানতে চান লিখুন।',
              'Write what you want to know about this product.',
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
    if (question == null || question.isEmpty || !mounted) return;
    final session = ShopScope.read(context);
    if (!await ShopNav.requireSignIn(context)) return;
    if (!mounted) return;
    await shopGuard(
      context,
      () => session.source.askQuestion(widget.kind, widget.id, question),
    );
    await _load?.run();
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    return AnimatedBuilder(
      animation: _load!,
      builder: (context, _) {
        final load = _load!;
        final product = load.value;
        return Scaffold(
          appBar: AppBar(
            // The design puts no title here: the name is the first thing under the photo.
            // E7: no share button, because the app has no share channel on Android.
            actions: [
              if (product != null)
                IconButton(
                  onPressed: _sending ? null : _toggleWishlist,
                  tooltip: _wishlisted
                      ? text('পছন্দের তালিকা থেকে সরান', 'Remove from wishlist')
                      : text('পছন্দের তালিকায় রাখুন', 'Save to wishlist'),
                  icon: Icon(
                    _wishlisted ? Icons.favorite : Icons.favorite_border,
                    color: _wishlisted
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
              const ShopCartAction(),
            ],
          ),
          body: _body(context, text, load),
          bottomNavigationBar: product == null
              ? null
              : _bottomBar(context, text, product),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    ShopText text,
    ShopLoad<ShopProduct> load,
  ) {
    final product = load.value;
    if (product == null) {
      if (load.showsSkeleton) return ShopSkeletonPage(text: text);
      final failure = load.failure;
      return ShopErrorView(
        message: failure == null
            ? text('পণ্যটি পাওয়া যায়নি।', 'This product was not found.')
            : (text.bengali ? failure.bn : failure.en),
        offline: failure?.recovery == ShopRecovery.offline,
        onRetry: load.run,
        retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = PdSemanticColors.of(context);
    final variant = _selectedVariant;
    final price = variant?.priceBdt;
    final facts = product.facts;
    final ingredients = _longFact(facts, const ['উপাদান', 'উপাদানসমূহ']);
    final howToUse = _longFact(facts, const [
      'ব্যবহারের নিয়ম',
      'যেভাবে ব্যবহার',
    ]);
    final warnings = _longFact(facts, const ['সতর্কতা']);
    final detailFacts = facts
        .where(
          (fact) => !const [
            'উপাদান',
            'উপাদানসমূহ',
            'ব্যবহারের নিয়ম',
            'যেভাবে ব্যবহার',
            'সতর্কতা',
          ].contains(fact.labelBn),
        )
        .toList(growable: false);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _gallery(context, text, product),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ShopSpace.gutter,
            ShopSpace.lg,
            ShopSpace.gutter,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (product.brand != null)
                Text(
                  product.brand!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              Text(
                product.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              if (product.reviews.count > 0)
                Padding(
                  padding: const EdgeInsets.only(top: ShopSpace.xs),
                  child: InkWell(
                    onTap: () => ShopNav.reviews(context, product),
                    child: ShopRatingStars(
                      rating: ShopRating(
                        average: product.reviews.average,
                        count: product.reviews.count,
                      ),
                      text: text,
                    ),
                  ),
                ),
              const SizedBox(height: ShopSpace.md),
              Row(
                children: [
                  if (price != null)
                    ShopPriceTag(priceBdt: price, text: text, large: true),
                  if (price != null) const SizedBox(width: ShopSpace.md),
                  Expanded(
                    child: Text(
                      _stockLine(text),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: _availability == shopAvailabilityAvailable
                            ? shopStockColor(
                                variant?.stock ?? 'UNKNOWN',
                                scheme,
                                roles,
                              )
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              if (product.hasChooser) ...[
                const SizedBox(height: ShopSpace.lg),
                Text(
                  text('কোনটি নেবেন?', 'Which one?'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: ShopSpace.sm),
                ShopVariantChips(
                  variants: product.variants,
                  selectedId: variant?.id,
                  onSelected: _chooseVariant,
                  text: text,
                ),
              ],
            ],
          ),
        ),
        if (price != null) _comparisonWidget(context, text, product, price),
        if (product.deliveryFeeBdt != null) _delivery(context, text, product),
        if (product.needsPrescription)
          _ShopPanel(
            child: Row(
              children: [
                Icon(Icons.description_outlined, size: 18, color: roles.info),
                const SizedBox(width: ShopSpace.sm),
                Expanded(
                  child: Text(
                    text(
                      'এই ওষুধটি প্রেসক্রিপশন ছাড়া দেওয়া হয় না।',
                      'This medicine is not dispensed without a prescription.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: roles.info,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (detailFacts.isNotEmpty)
          _ShopPanel(
            title: text('পণ্যের বিস্তারিত', 'Product details'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final fact in detailFacts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ShopSpace.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 132,
                          child: Text(
                            fact.label(text.bengali),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            fact.value,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (product.description != null)
          _ShopPanel(
            title: text('বর্ণনা', 'Description'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.description!,
                  maxLines: _descriptionOpen ? null : 6,
                  overflow: _descriptionOpen
                      ? TextOverflow.clip
                      : TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                ),
                if (!_descriptionOpen)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () => setState(() => _descriptionOpen = true),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, ShopSpace.target),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(text('পুরোটা পড়ুন', 'Read it all')),
                    ),
                  ),
              ],
            ),
          ),
        if (ingredients != null)
          _textPanel(context, text('উপাদান', 'Ingredients'), ingredients),
        if (howToUse != null)
          _textPanel(context, text('ব্যবহারের নিয়ম', 'How to use'), howToUse),
        if (warnings != null)
          _textPanel(context, text('সতর্কতা', 'Warnings'), warnings),
        _ShopPanel(
          title: text('মতামত', 'Reviews'),
          action: product.reviews.count > 0
              ? TextButton(
                  onPressed: () => ShopNav.reviews(context, product),
                  child: Text(
                    text(
                      'সব দেখুন (${shopNumber(product.reviews.count)})',
                      'See all (${product.reviews.count})',
                    ),
                  ),
                )
              : null,
          child: product.reviews.count > 0
              ? ShopRatingStars(
                  rating: ShopRating(
                    average: product.reviews.average,
                    count: product.reviews.count,
                  ),
                  text: text,
                  showCount: false,
                )
              : Text(
                  text('এখনো কোনো মতামত নেই।', 'No reviews yet.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
        ),
        _ShopPanel(
          title: text('প্রশ্ন', 'Questions'),
          action: TextButton(
            onPressed: _askQuestion,
            child: Text(text('প্রশ্ন করুন', 'Ask')),
          ),
          child: product.questions.isEmpty
              ? Text(
                  text('এখনো কোনো প্রশ্ন নেই।', 'No questions yet.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final question in product.questions.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: ShopSpace.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              question.question,
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (question.answer != null)
                              Text(
                                question.answer!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        if (product.related.isNotEmpty) _related(context, text, product),
        const SizedBox(height: ShopSpace.xl),
      ],
    );
  }

  String _stockLine(ShopText text) => switch (_availability) {
    shopAvailabilityAvailable => shopStockText(
      _selectedVariant?.stock ?? 'UNKNOWN',
      text,
    ),
    shopAvailabilityOutOfStock => text('মজুদ নেই', 'Out of stock'),
    _ => text('এখন পাওয়া যাচ্ছে না', 'Not for sale yet'),
  };

  String? _longFact(List<ShopFact> facts, List<String> labels) {
    for (final fact in facts) {
      if (labels.contains(fact.labelBn) && fact.value.trim().isNotEmpty) {
        return fact.value;
      }
    }
    return null;
  }

  Widget _textPanel(BuildContext context, String title, String body) =>
      _ShopPanel(
        title: title,
        child: Text(
          body,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5),
        ),
      );

  /// E1: a fixed-height gallery that fills the width, the photo never cut off, a counter, and a
  /// thumbnail strip where the marked one is kept in view.
  Widget _gallery(BuildContext context, ShopText text, ShopProduct product) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photos = product.photos;
    final height = (MediaQuery.sizeOf(context).width * 0.9).clamp(240.0, 380.0);
    while (_thumbKeys.length < photos.length) {
      _thumbKeys.add(GlobalKey());
    }
    final count = shopNumber(
      _photo.clamp(0, photos.isEmpty ? 0 : photos.length - 1) + 1,
    );
    return Container(
      height: height,
      color: scheme.surfaceContainerHighest,
      child: photos.isEmpty
          ? Center(
              child: Icon(
                Icons.image_outlined,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _pages,
                        itemCount: photos.length,
                        onPageChanged: (index) =>
                            setState(() => _photo = index),
                        itemBuilder: (context, index) => GestureDetector(
                          onTap: () => _openViewer(text, product),
                          child: Padding(
                            padding: const EdgeInsets.all(ShopSpace.sm),
                            child: ShopPhoto(
                              photo: photos[index],
                              radius: 0,
                              fit: BoxFit.contain,
                              width: double.infinity,
                              height: double.infinity,
                              cacheWidth: 1080,
                              semanticLabel: product.name,
                              fallbackAsset: product.department == null
                                  ? null
                                  : 'assets/images/shop/departments/'
                                        '${_drawingFor(product.department!.key)}',
                            ),
                          ),
                        ),
                      ),
                      if (product.needsPrescription)
                        const PositionedDirectional(
                          start: ShopSpace.md,
                          top: ShopSpace.md,
                          child: ShopPrescriptionBadge(),
                        ),
                      if (photos.length > 1)
                        PositionedDirectional(
                          end: ShopSpace.md,
                          bottom: ShopSpace.md,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: ShopSpace.sm,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$count / ${shopNumber(photos.length, bengali: text.bengali)}',
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (photos.length > 1)
                  SizedBox(
                    height: 60,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(
                        ShopSpace.gutter,
                        0,
                        ShopSpace.gutter,
                        ShopSpace.sm,
                      ),
                      itemCount: photos.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: ShopSpace.sm),
                      itemBuilder: (context, index) => Semantics(
                        button: true,
                        selected: index == _photo,
                        label: text(
                          'ছবি ${shopNumber(index + 1)}',
                          'Photo ${index + 1}',
                        ),
                        child: InkWell(
                          key: _thumbKeys[index],
                          onTap: () => _selectPhoto(index),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 52,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                width: 2,
                                color: index == _photo
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                              ),
                            ),
                            child: ShopPhoto(
                              photo: photos[index],
                              radius: 6,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  /// E3: our price against each believable site price, in one white card. A row within three times
  /// our price either way is the only kind drawn, and without a price of ours there is no card.
  Widget _comparisonWidget(
    BuildContext context,
    ShopText text,
    ShopProduct product,
    double ourPriceBdt,
  ) {
    final comparison = product.comparison;
    if (comparison == null) return const SizedBox.shrink();
    final rows = comparison.rows
        .where(
          (row) =>
              row.priceBdt > 0 &&
              row.priceBdt <= ourPriceBdt * 3 &&
              row.priceBdt >= ourPriceBdt / 3,
        )
        .toList(growable: false);
    if (rows.isEmpty) return const SizedBox.shrink();
    final believable = ShopComparison(
      variantId: comparison.variantId,
      rows: rows,
      oursIsCheapest: rows.every((row) => row.priceBdt > ourPriceBdt),
    );
    final session = ShopScope.of(context);
    return _ShopPanel(
      title: text('দামের তুলনা', 'Price comparison'),
      child: _ComparisonBody(
        comparison: believable,
        ourPriceBdt: ourPriceBdt,
        text: text,
        showSiteNames: session.showOtherSiteNames,
        onFullComparison: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ShopScope(
              session: session,
              child: _ShopComparePage(
                name: product.name,
                comparison: believable,
                ourPriceBdt: ourPriceBdt,
                text: text,
              ),
            ),
          ),
        ),
        onWrongPrice: () => _reportPrice(context, text, _selectedVariant),
      ),
    );
  }

  /// E4: where it goes, how far the basket is from free delivery, what it costs, how it can be
  /// paid and that it can be returned. Every figure is the server's.
  Widget _delivery(BuildContext context, ShopText text, ShopProduct product) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([_quote, _addresses]),
      builder: (context, _) {
        final quote = _quote?.value;
        final address = _defaultAddress();
        final fee = product.deliveryFeeBdt;
        final freeOver = product.freeDeliveryOverBdt;
        final ourTotal = (_selectedVariant?.priceBdt ?? 0) * _quantity;
        final basket = quote?.subtotalBdt ?? 0;
        final spent = basket + ourTotal;
        final remaining = freeOver == null
            ? 0.0
            : (freeOver - spent).clamp(0.0, 1e9);
        final methods = quote?.paymentMethods ?? const <String>[];
        return _ShopPanel(
          title: text('ডেলিভারি', 'Delivery'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: ShopSpace.xs),
                  Expanded(
                    child: Text(
                      address == null
                          ? text(
                              'ডেলিভারির ঠিকানা দিন',
                              'Add a delivery address',
                            )
                          : address.fullLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _changeAddress,
                    child: Text(text('বদলান', 'Change')),
                  ),
                ],
              ),
              if (freeOver != null && freeOver > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            remaining <= 0
                                ? text(
                                    'ডেলিভারি ফ্রি হয়ে গেছে',
                                    'Delivery is free',
                                  )
                                : text(
                                    'আর ${shopTaka(remaining, bengali: text.bengali)} কিনলে ডেলিভারি ফ্রি',
                                    'Spend ${shopTaka(remaining, bengali: false)} more for free delivery',
                                  ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        if (fee != null)
                          Text(
                            shopTaka(fee, bengali: text.bengali),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: remaining <= 0
                            ? 1
                            : (spent / freeOver).clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: scheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: ShopSpace.md),
              _DeliveryRow(
                icon: Icons.local_shipping_outlined,
                title: text(
                  'ডেলিভারি খরচ ${shopTaka(fee, bengali: text.bengali)}',
                  'Delivery ${shopTaka(fee, bengali: false)}',
                ),
                body: freeOver == null
                    ? null
                    : text(
                        '${shopTaka(freeOver, bengali: text.bengali)} এর বেশি কিনলে ফ্রি',
                        'Free over ${shopTaka(freeOver, bengali: false)}',
                      ),
              ),
              if (methods.isNotEmpty)
                _DeliveryRow(
                  icon: Icons.payments_outlined,
                  title: _payTitle(methods, text),
                  body: _payBody(methods, text),
                ),
              _DeliveryRow(
                icon: Icons.assignment_return_outlined,
                title: text('ফেরতের সুযোগ', 'Returns'),
                body: text(
                  'সমস্যা হলে অর্ডার থেকে ফেরত চাইতে পারবেন',
                  'Ask for a return from the order if something is wrong',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  ShopAddress? _defaultAddress() {
    final rows = _addresses?.value;
    if (rows == null || rows.isEmpty) return null;
    for (final row in rows) {
      if (row.isDefault) return row;
    }
    return rows.first;
  }

  String _payTitle(List<String> methods, ShopText text) {
    if (methods.contains('COD')) {
      return text('হাতে পেলে টাকা নিতে পারবেন', 'Pay when it arrives');
    }
    return text('টাকা দেওয়ার উপায়', 'How to pay');
  }

  String? _payBody(List<String> methods, ShopText text) {
    final others = [
      if (methods.contains('WALLET')) text('মোবাইল ওয়ালেট', 'mobile wallet'),
      if (methods.contains('ONLINE')) text('অনলাইন পেমেন্ট', 'online payment'),
    ];
    if (others.isEmpty) return null;
    return text(
      'অনলাইনে বা ওয়ালেটে টেকেও দেওয়া যায়',
      'Or by ${others.join(' or ')}',
    );
  }

  Widget _related(BuildContext context, ShopText text, ShopProduct product) {
    final rows = product.related.take(4).toList(growable: false);
    final width =
        (MediaQuery.sizeOf(context).width -
            ShopSpace.gutter * 2 -
            ShopSpace.md) /
        2;
    final cardHeight = shopCardHeight(context, width);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShopSectionHeader(title: text('একই রকম পণ্য', 'Similar products')),
        for (var start = 0; start < rows.length; start += 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              0,
              ShopSpace.gutter,
              ShopSpace.md,
            ),
            child: SizedBox(
              height: cardHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: ShopNav.productCard(context, rows[start])),
                  const SizedBox(width: ShopSpace.md),
                  Expanded(
                    child: start + 1 < rows.length
                        ? ShopNav.productCard(context, rows[start + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _bottomBar(BuildContext context, ShopText text, ShopProduct product) {
    final variant = _selectedVariant;
    if (product.needsPrescription) {
      return ShopBottomBar(
        text: text,
        children: [
          Expanded(
            child: ShopPrimaryButton(
              label: text(
                'প্রেসক্রিপশন দিয়ে কিনুন',
                'Buy with a prescription',
              ),
              icon: Icons.description_outlined,
              onPressed: () => ShopNav.shortcut(context, 'prescriptions'),
            ),
          ),
        ],
      );
    }
    // E6: no price of ours or no stock, the whole width offers one thing only.
    if (!_buyable) return _notifyBar(context, text);
    final total = (variant?.priceBdt ?? 0) * _quantity;
    return ShopBottomBar(
      text: text,
      children: [
        ShopQuantityStepper(
          quantity: _quantity,
          onChanged: (value) => setState(() => _quantity = value),
          max: ShopCartLimits.maxQuantity,
          text: text,
        ),
        const SizedBox(width: ShopSpace.sm),
        Expanded(
          child: ShopPrimaryButton(
            label: text(
              'ঝুড়িতে নিন · ${shopTaka(total)}',
              'Add to basket · ${shopTaka(total, bengali: false)}',
            ),
            icon: Icons.shopping_basket_outlined,
            onPressed: _addToCart,
          ),
        ),
      ],
    );
  }

  Widget _notifyBar(BuildContext context, ShopText text) {
    final variant = _selectedVariant;
    return ShopBottomBar(
      text: text,
      children: [
        Expanded(
          child: ShopPrimaryButton(
            label: _alertOn
                ? text('জানানো হবে', 'We will tell you')
                : text('এলে জানাবেন', 'Tell me when it is here'),
            icon: _alertOn
                ? Icons.notifications_active
                : Icons.notifications_none,
            onPressed: _alertOn || variant == null || _sending
                ? null
                : _toggleAlert,
          ),
        ),
      ],
    );
  }

  /// E2: the strip under the photo in the viewer — the name was above it, here our price and the
  /// same states the bottom bar has, one tap away from the basket.
  Widget _viewerFooter(ShopText text, ShopProduct product) {
    final variant = _selectedVariant;
    final price = variant?.priceBdt;
    if (product.needsPrescription) {
      return ShopPrimaryButton(
        label: text('প্রেসক্রিপশন দিয়ে কিনুন', 'Buy with a prescription'),
        icon: Icons.description_outlined,
        onPressed: () {
          Navigator.of(context).pop();
          ShopNav.shortcut(context, 'prescriptions');
        },
      );
    }
    if (!_buyable) {
      return ShopPrimaryButton(
        label: _alertOn
            ? text('জানানো হবে', 'We will tell you')
            : text('এলে জানাবেন', 'Tell me when it is here'),
        icon: _alertOn ? Icons.notifications_active : Icons.notifications_none,
        onPressed: _alertOn || variant == null ? null : _toggleAlert,
      );
    }
    return Row(
      children: [
        Text(
          shopTaka(price, bengali: text.bengali),
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: ShopSpace.md),
        Expanded(
          child: ShopPrimaryButton(
            label: text('ঝুড়িতে নিন', 'Add to basket'),
            icon: Icons.shopping_basket_outlined,
            onPressed: () => _addToCart(quantity: 1),
          ),
        ),
      ],
    );
  }

  Future<void> _reportPrice(
    BuildContext context,
    ShopText text,
    ShopVariant? variant,
  ) async {
    if (variant == null) return;
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('দাম ভুল? জানান', 'Wrong price? Tell us')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 300,
          decoration: InputDecoration(
            hintText: text(
              'কোথায় এই দাম দেখেছেন লিখুন।',
              'Tell us where you saw this price.',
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
    if (!context.mounted) return;
    if (note == null || note.isEmpty) return;
    final session = ShopScope.read(context);
    final ok = await shopGuard(
      context,
      () => session.source.reportPrice(
        kind: widget.kind,
        variantId: variant.id,
        note: note,
      ),
    );
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text('জানানোর জন্য ধন্যবাদ।', 'Thank you for telling us.'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _drawingFor(String departmentKey) => switch (departmentKey) {
    'medicine' => 'medicine.png',
    'vitamin-mineral' => 'vitamin-mineral.png',
    'cattle-feed' => 'cattle-feed.png',
    'poultry-feed' => 'poultry-feed.png',
    'pet-food' => 'pet-food.png',
    'poultry-equipment' => 'poultry-equipment.png',
    'dairy-equipment' => 'dairy-equipment.png',
    'disinfectant-cleaning' => 'disinfectant-cleaning.png',
    'clinical-supplies' => 'clinical-supplies.png',
    'coat-skin-care' => 'coat-skin-care.png',
    'collar-belt-rope' => 'collar-belt-rope.png',
    'toys' => 'toys.png',
    _ => 'medicine.png',
  };
}

/// One white 16 dp card, the shape every block on the page has in R3.
class _ShopPanel extends StatelessWidget {
  const _ShopPanel({required this.child, this.title, this.action});

  final String? title;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.gutter,
        0,
      ),
      padding: const EdgeInsets.all(ShopSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?action,
              ],
            ),
          if (title != null) const SizedBox(height: ShopSpace.sm),
          child,
        ],
      ),
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  const _DeliveryRow({required this.icon, required this.title, this.body});

  final IconData icon;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ShopSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: ShopSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (body != null)
                  Text(
                    body!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The strip, the bars, the difference and the two ways out. Shared by the page card and the
/// comparison route, so both always say the same thing.
class _ComparisonBody extends StatelessWidget {
  const _ComparisonBody({
    required this.comparison,
    required this.ourPriceBdt,
    required this.text,
    required this.showSiteNames,
    this.onFullComparison,
    this.onWrongPrice,
  });

  final ShopComparison comparison;
  final double ourPriceBdt;
  final ShopText text;
  final bool showSiteNames;
  final VoidCallback? onFullComparison;
  final VoidCallback? onWrongPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = comparison.rows;
    final cheapest = rows
        .map((row) => row.priceBdt)
        .reduce((a, b) => a < b ? a : b);
    final difference = cheapest - ourPriceBdt;
    final cheaper = difference > 0;
    final same = difference.abs() < 0.5;
    final strip = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: ShopSpace.sm,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: cheaper
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        same
            ? text('অন্য সাইটেও একই দাম', 'The same price elsewhere')
            : cheaper
            ? text(
                'অন্য সাইটের চেয়ে ${shopTaka(difference, bengali: true)} কম',
                '${shopTaka(difference, bengali: false)} less than another site',
              )
            : text(
                'অন্য সাইটে ${shopTaka(-difference, bengali: true)} কম',
                'Another site is ${shopTaka(-difference, bengali: false)} cheaper',
              ),
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: cheaper ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        strip,
        const SizedBox(height: ShopSpace.md),
        ShopComparisonBars(
          comparison: comparison,
          ourPriceBdt: ourPriceBdt,
          text: text,
          showSiteNames: showSiteNames,
        ),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 13, color: scheme.onSurfaceVariant),
                const SizedBox(width: ShopSpace.xs),
                Expanded(
                  child: Text(
                    [
                      if (showSiteNames && rows.length > 1) row.siteName,
                      row.priceBdt > ourPriceBdt
                          ? text(
                              '${shopTaka(row.priceBdt - ourPriceBdt, bengali: true)} বেশি',
                              '${shopTaka(row.priceBdt - ourPriceBdt, bengali: false)} more',
                            )
                          : text(
                              '${shopTaka(ourPriceBdt - row.priceBdt, bengali: true)} কম',
                              '${shopTaka(ourPriceBdt - row.priceBdt, bengali: false)} less',
                            ),
                      text(
                        '${shopAgo(row.lastSeenAt)} দেখা',
                        'seen ${shopAgo(row.lastSeenAt, bengali: false)}',
                      ),
                    ].join(', '),
                    maxLines: 2,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (onFullComparison != null || onWrongPrice != null)
          Row(
            children: [
              if (onFullComparison != null)
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: onFullComparison,
                      child: Text(
                        text(
                          'দামের পুরো তুলনা দেখুন',
                          'See the full comparison',
                        ),
                      ),
                    ),
                  ),
                ),
              if (onWrongPrice != null)
                TextButton(
                  onPressed: onWrongPrice,
                  child: Text(text('দাম ভুল? জানান', 'Wrong price? Tell us')),
                ),
            ],
          ),
      ],
    );
  }
}

/// S08 — the whole comparison on its own page, reached from the product card.
class _ShopComparePage extends StatelessWidget {
  const _ShopComparePage({
    required this.name,
    required this.comparison,
    required this.ourPriceBdt,
    required this.text,
  });

  final String name;
  final ShopComparison comparison;
  final double ourPriceBdt;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showNames = ShopScope.of(context).showOtherSiteNames;
    return Scaffold(
      appBar: AppBar(title: Text(text('দামের পুরো তুলনা', 'Price comparison'))),
      body: ListView(
        padding: const EdgeInsets.all(ShopSpace.gutter),
        children: [
          Text(name, style: theme.textTheme.titleSmall),
          const SizedBox(height: ShopSpace.md),
          _ComparisonBody(
            comparison: comparison,
            ourPriceBdt: ourPriceBdt,
            text: text,
            showSiteNames: showNames,
          ),
          const Divider(height: ShopSpace.xl),
          for (final row in comparison.rows)
            Padding(
              padding: const EdgeInsets.only(bottom: ShopSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          showNames
                              ? row.siteName
                              : text('অন্য একটি সাইট', 'Another site'),
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          text(
                            '${shopAgo(row.lastSeenAt)} দেখা হয়েছে',
                            'checked ${shopAgo(row.lastSeenAt, bengali: false)}',
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    shopTaka(row.priceBdt, bengali: text.bengali),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// E2 — the photo, full screen: swipe, arrows, thumbnails, pinch and double-tap zoom, and under it
/// the product's price and basket button. Returns the photo last seen.
class _ShopPhotoViewerPage extends StatefulWidget {
  const _ShopPhotoViewerPage({
    required this.photos,
    required this.initial,
    required this.name,
    required this.footer,
  });

  final List<String> photos;
  final int initial;
  final String name;
  final Widget footer;

  @override
  State<_ShopPhotoViewerPage> createState() => _ShopPhotoViewerPageState();
}

class _ShopPhotoViewerPageState extends State<_ShopPhotoViewerPage> {
  late final PageController _pages = PageController(
    initialPage: widget.initial,
  );
  late int _index = widget.initial;
  final Set<int> _zoomed = <int>{};

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int index) {
    if (index < 0 || index >= widget.photos.length) return;
    setState(() => _index = index);
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bengali = ShopScope.of(context).bengali;
    final text = ShopText(bengali);
    final count = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  if (count > 1)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: ShopSpace.gutter,
                      ),
                      child: Text(
                        '${shopNumber(_index + 1, bengali: bengali)} / '
                        '${shopNumber(count, bengali: bengali)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(_index),
                    tooltip: text('বন্ধ করুন', 'Close'),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pages,
                    // While a photo is zoomed in, a drag pans the photo instead of turning the page.
                    physics: _zoomed.isEmpty
                        ? const PageScrollPhysics()
                        : const NeverScrollableScrollPhysics(),
                    itemCount: count,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (context, index) => _ZoomablePhoto(
                      url: widget.photos[index],
                      label: widget.name,
                      onZoomChanged: (zoomed) => setState(() {
                        if (zoomed) {
                          _zoomed.add(index);
                        } else {
                          _zoomed.remove(index);
                        }
                      }),
                    ),
                  ),
                  if (count > 1) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _ArrowButton(
                        icon: Icons.chevron_left,
                        label: text('আগের ছবি', 'Previous photo'),
                        onPressed: _index > 0 ? () => _go(_index - 1) : null,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _ArrowButton(
                        icon: Icons.chevron_right,
                        label: text('পরের ছবি', 'Next photo'),
                        onPressed: _index < count - 1
                            ? () => _go(_index + 1)
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (count > 1)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShopSpace.gutter,
                    vertical: ShopSpace.sm,
                  ),
                  itemCount: count,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: ShopSpace.sm),
                  itemBuilder: (context, index) => Semantics(
                    button: true,
                    selected: index == _index,
                    label: text(
                      'ছবি ${shopNumber(index + 1)}',
                      'Photo ${index + 1}',
                    ),
                    child: InkWell(
                      onTap: () => _go(index),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 58,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            width: 2,
                            color: index == _index
                                ? scheme.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: ShopPhoto(
                          photo: widget.photos[index],
                          radius: 6,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ShopSpace.cardRadius),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ShopSpace.gutter,
                    ShopSpace.md,
                    ShopSpace.gutter,
                    ShopSpace.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: ShopSpace.sm),
                      widget.footer,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(ShopSpace.md),
    child: Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, color: Colors.white),
      ),
    ),
  );
}

/// One photo that can be pinched and double-tapped, and that tells the page whether it is zoomed.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    required this.url,
    required this.label,
    required this.onZoomChanged,
  });

  final String url;
  final String label;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final TransformationController _transform = TransformationController();
  TapDownDetails? _doubleTap;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_report);
  }

  void _report() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed == _zoomed) return;
    _zoomed = zoomed;
    widget.onZoomChanged(zoomed);
  }

  @override
  void dispose() {
    _transform
      ..removeListener(_report)
      ..dispose();
    super.dispose();
  }

  void _doubleTapZoom() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    final position = _doubleTap?.localPosition ?? Offset.zero;
    const scale = 2.5;
    _transform.value = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, -position.dx * (scale - 1))
      ..setEntry(1, 3, -position.dy * (scale - 1));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (details) => _doubleTap = details,
    onDoubleTap: _doubleTapZoom,
    child: InteractiveViewer(
      transformationController: _transform,
      minScale: 1,
      maxScale: 4,
      child: Center(
        child: ShopPhoto(
          photo: widget.url,
          radius: 0,
          fit: BoxFit.contain,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: 1440,
          semanticLabel: widget.label,
        ),
      ),
    ),
  );
}

/// S09 — every review, the average, the distribution and the photos customers sent.
class ShopReviewsPage extends StatefulWidget {
  const ShopReviewsPage({required this.product, super.key});

  final ShopProduct product;

  @override
  State<ShopReviewsPage> createState() => _ShopReviewsPageState();
}

class _ShopReviewsPageState extends State<ShopReviewsPage> {
  ShopLoad<List<ShopReview>>? _load;
  int _page = 1;
  final List<ShopReview> _rows = [];
  bool _more = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(_fetch)..run();
  }

  Future<List<ShopReview>> _fetch() async {
    final rows = await ShopScope.of(context).source
        .reviews(widget.product.kind, widget.product.id);
    _rows
      ..clear()
      ..addAll(rows);
    _page = 1;
    _more = rows.length >= 20;
    return rows;
  }

  Future<void> _loadMore() async {
    if (!_more) return;
    final next = await ShopScope.read(context).source
        .reviews(widget.product.kind, widget.product.id, page: _page + 1);
    if (next.isEmpty) {
      setState(() => _more = false);
      return;
    }
    setState(() {
      _rows.addAll(next);
      _page += 1;
      _more = next.length >= 20;
    });
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    final summary = widget.product.reviews;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(title: Text(text('মতামত', 'Reviews'))),
      body: ShopLoadView<List<ShopReview>>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, _) {
          if (_rows.isEmpty) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.rate_review_outlined,
                title: text('এখনো কোনো মতামত নেই', 'No reviews yet'),
                body: text(
                  'পণ্যটি হাতে পাওয়ার পর মতামত দিতে পারবেন।',
                  'You can review it after it is delivered.',
                ),
              ),
            );
          }
          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter < 400) _loadMore();
              return false;
            },
            child: ListView(
              padding: const EdgeInsets.all(ShopSpace.gutter),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shopRating(summary.average, bengali: text.bengali),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        ShopRatingStars(
                          rating: ShopRating(
                            average: summary.average,
                            count: summary.count,
                          ),
                          text: text,
                        ),
                      ],
                    ),
                    const SizedBox(width: ShopSpace.xl),
                    Expanded(
                      child: Column(
                        children: [
                          for (var star = 5; star >= 1; star -= 1)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 16,
                                    child: Text(
                                      shopNumber(star, bengali: text.bengali),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ),
                                  const SizedBox(width: ShopSpace.xs),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(3),
                                      child: LinearProgressIndicator(
                                        value: summary.count == 0
                                            ? 0
                                            : (summary.distribution[star] ??
                                                      0) /
                                                  summary.count,
                                        minHeight: 6,
                                        backgroundColor: theme
                                            .colorScheme
                                            .surfaceContainerHighest,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: ShopSpace.xs),
                                  SizedBox(
                                    width: 28,
                                    child: Text(
                                      shopNumber(
                                        summary.distribution[star] ?? 0,
                                        bengali: text.bengali,
                                      ),
                                      textAlign: TextAlign.end,
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: ShopSpace.xl),
                for (final review in _rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ShopSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShopRatingStars(
                          rating: ShopRating(
                            average: review.rating.toDouble(),
                            count: 1,
                          ),
                          text: text,
                          showCount: false,
                        ),
                        if (review.createdAt != null)
                          Text(
                            shopDate(review.createdAt, bengali: text.bengali),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        if (review.body != null)
                          Padding(
                            padding: const EdgeInsets.only(top: ShopSpace.xs),
                            child: Text(
                              review.body!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.45,
                              ),
                            ),
                          ),
                        if (review.photos.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: ShopSpace.sm),
                            child: Row(
                              children: [
                                for (final photo in review.photos.take(3))
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      right: ShopSpace.sm,
                                    ),
                                    child: ShopPhoto(photo: photo, size: 64),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
