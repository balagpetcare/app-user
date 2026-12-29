import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/semantic_roles.dart';
import '../data/shop_api.dart';
import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// S18 — the saved items, drawn with the one product card (C4, C5). An item we cannot sell yet is
/// kept and shown as "এখন পাওয়া যাচ্ছে না" instead of being hidden, and the page says so.
class ShopWishlistPage extends StatefulWidget {
  const ShopWishlistPage({super.key});

  @override
  State<ShopWishlistPage> createState() => _ShopWishlistPageState();
}

class _ShopWishlistPageState extends State<ShopWishlistPage> {
  ShopLoad<List<ShopSavedItem>>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(_fetch)..run();
  }

  Future<List<ShopSavedItem>> _fetch() =>
      ShopScope.of(context).source.wishlist();

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  /// A saved row as the card reads it. A row without a price of ours keeps `null` and is therefore
  /// never offered as buyable.
  static ShopItem _asItem(ShopSavedItem row) => ShopItem(
    kind: row.kind,
    id: row.catalogId,
    variantId: row.variantId,
    name: row.name,
    brand: null,
    pack: row.pack,
    priceBdt: row.priceNowBdt,
    priceFromBdt: null,
    variantCount: 1,
    availability: row.availability,
    photo: row.photo,
    stock: row.stock,
    needsPrescription: row.needsPrescription,
    rating: null,
  );

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(title: Text(text('পছন্দের তালিকা', 'Wishlist'))),
      body: AnimatedBuilder(
        animation: Listenable.merge([load, session.wishlist]),
        builder: (context, _) {
          if (!session.signedIn) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.lock_outline,
                title: text('আগে ঢুকুন', 'Sign in first'),
                body: text(
                  'পছন্দের তালিকা দেখতে ঢুকতে হবে।',
                  'Sign in to see your saved items.',
                ),
                actionLabel: text('ঢুকুন', 'Sign in'),
                onAction: () async {
                  if (await ShopNav.requireSignIn(context)) await load.run();
                },
              ),
            );
          }
          return ShopLoadView<List<ShopSavedItem>>(
            load: load,
            text: text,
            onRefresh: load.run,
            builder: (context, rows) {
              // A heart tapped on a card takes its row out at once, so the page never disagrees
              // with the card that was just tapped.
              final shown = rows
                  .where(
                    (row) =>
                        !session.wishlist.loaded ||
                        session.wishlist.isSaved(row.kind, row.variantId),
                  )
                  .toList(growable: false);
              if (shown.isEmpty) {
                return Center(
                  child: ShopEmptyState(
                    icon: Icons.favorite_border,
                    title: text('তালিকা খালি', 'Nothing saved'),
                    body: text(
                      'পছন্দের পণ্যে হার্ট চাপলে এখানে জমা হবে।',
                      'Tap the heart on a product and it lands here.',
                    ),
                  ),
                );
              }
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _note(context, text)),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ShopSpace.gutter,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: shopTwoColumnGrid(context),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            ShopNav.productCard(context, _asItem(shown[index])),
                        childCount: shown.length,
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: ShopSpace.xl),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// C5: the list keeps what we cannot sell right now, and says so before the cards.
  Widget _note(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.md,
        ShopSpace.gutter,
        ShopSpace.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: ShopSpace.sm),
          Expanded(
            child: Text(
              text(
                'যেগুলো এখন পাওয়া যাচ্ছে না সেগুলোও এই তালিকায় আছে। শুধু পাওয়া যাওয়া পণ্যই ঝুড়িতে নেওয়া যায়।',
                'Items we cannot sell yet stay in this list too. Only the ones on sale can go into the basket.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// S19 — the coupons that can be used and the ones that have run out, each saying why it cannot be
/// used rather than hiding the reason.
class ShopCouponsPage extends StatefulWidget {
  const ShopCouponsPage({this.subtotal = 0, super.key});

  final double subtotal;

  @override
  State<ShopCouponsPage> createState() => _ShopCouponsPageState();
}

class _ShopCouponsPageState extends State<ShopCouponsPage> {
  ShopLoad<ShopCouponList>? _load;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(
      () async => ShopScope.of(context).source.coupons(widget.subtotal),
    )..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  Future<void> _copy(ShopCoupon coupon) async {
    final text = ShopScope.read(context).text;
    await Clipboard.setData(ClipboardData(text: coupon.code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text('কোডটি কপি হয়েছে।', 'The code is copied.')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _check(ShopCoupon coupon) async {
    final session = ShopScope.read(context);
    final text = session.text;
    setState(() => _busy = true);
    try {
      final use = await session.source.checkCoupon(
        coupon.code,
        widget.subtotal,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text(
              '${use.titleBn}: ${shopTaka(use.discountBdt, bengali: true)} ছাড়',
              '${use.titleBn}: ${shopTaka(use.discountBdt, bengali: false)} off',
            ),
          ),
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
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    final load = _load!;
    return Scaffold(
      appBar: AppBar(title: Text(text('কুপন', 'Coupons'))),
      body: AnimatedBuilder(
        animation: load,
        builder: (context, _) {
          if (!ShopScope.of(context).signedIn) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.lock_outline,
                title: text('আগে ঢুকুন', 'Sign in first'),
                body: text(
                  'কুপন দেখতে ঢুকতে হবে।',
                  'Sign in to see your coupons.',
                ),
                actionLabel: text('ঢুকুন', 'Sign in'),
                onAction: () async {
                  if (await ShopNav.requireSignIn(context)) await load.run();
                },
              ),
            );
          }
          return ShopLoadView<ShopCouponList>(
            load: load,
            text: text,
            onRefresh: load.run,
            builder: (context, list) {
              if (list.usable.isEmpty && list.expired.isEmpty) {
                return Center(
                  child: ShopEmptyState(
                    icon: Icons.local_offer_outlined,
                    title: text('এখন কোনো কুপন নেই', 'No coupons right now'),
                    body: text(
                      'নতুন কুপন এলে এখানে দেখা যাবে।',
                      'New coupons appear here.',
                    ),
                  ),
                );
              }
              Widget card(ShopCoupon coupon) => Padding(
                padding: const EdgeInsets.only(bottom: ShopSpace.md),
                child: Container(
                  padding: const EdgeInsets.all(ShopSpace.md),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
                    border: Border.all(
                      color: coupon.usable
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              text.bengali ? coupon.titleBn : coupon.titleEn,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: ShopSpace.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              coupon.code,
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: ShopSpace.xs),
                      Text(
                        coupon.kind == 'PERCENT'
                            ? text(
                                '${shopNumber(coupon.value.toInt())}% ছাড়',
                                '${coupon.value.toInt()}% off',
                              )
                            : text(
                                '${shopTaka(coupon.value, bengali: true)} ছাড়',
                                '${shopTaka(coupon.value, bengali: false)} off',
                              ),
                        style: theme.textTheme.bodySmall,
                      ),
                      if (coupon.minSubtotalBdt > 0)
                        Text(
                          text(
                            '${shopTaka(coupon.minSubtotalBdt, bengali: true)}-এর বেশি কিনলে',
                            'On orders over ${shopTaka(coupon.minSubtotalBdt, bengali: false)}',
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (coupon.endsAt != null)
                        Text(
                          text(
                            'শেষ ${shopDate(coupon.endsAt, bengali: true)}',
                            'Ends ${shopDate(coupon.endsAt, bengali: false)}',
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (!coupon.usable && coupon.unusableReasonBn != null)
                        Text(
                          coupon.unusableReasonBn!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      if (coupon.usable)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () => _copy(coupon),
                                child: Text(text('কপি', 'Copy')),
                              ),
                              TextButton(
                                onPressed: _busy ? null : () => _check(coupon),
                                child: Text(text('দেখুন', 'Check')),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
              return ListView(
                padding: const EdgeInsets.all(ShopSpace.gutter),
                children: [
                  for (final coupon in list.usable) card(coupon),
                  if (list.expired.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: ShopSpace.md,
                        bottom: ShopSpace.sm,
                      ),
                      child: Text(
                        text('আর চলে না', 'No longer usable'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  for (final coupon in list.expired) card(coupon),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// S20 — a rating, a few words and up to four photos about something that was delivered. Only an
/// item of a delivered order reaches this page, and the server refuses a second review of the same
/// item. The photos go through the app's own upload route, which keeps the owner, type and size
/// checks; the review stores `/api/mobile/uploads/<id>`.
class ShopWriteReviewPage extends StatefulWidget {
  const ShopWriteReviewPage({
    required this.item,
    required this.orderNo,
    super.key,
  });

  final ShopOrderItem item;
  final String orderNo;

  @override
  State<ShopWriteReviewPage> createState() => _ShopWriteReviewPageState();
}

class _ShopWriteReviewPageState extends State<ShopWriteReviewPage> {
  static const int _maxPhotos = 4;

  final TextEditingController _body = TextEditingController();
  final List<({Uint8List bytes, String path})> _photos = [];
  int _rating = 0;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= _maxPhotos || _uploading) return;
    setState(() => _uploading = true);
    // C8: a review photo is public on the product page, so it carries its own purpose.
    final photo = await _pickShopPhoto(context, purpose: 'SHOP_REVIEW_PHOTO');
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (photo != null) _photos.add(photo);
    });
  }

  Future<void> _save() async {
    final session = ShopScope.read(context);
    final text = session.text;
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text('কত তারা দেবেন বেছে নিন।', 'Choose how many stars.'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final ok = await shopGuard(
      context,
      () => session.source.writeReview(
        orderItemId: widget.item.id,
        rating: _rating,
        body: _body.text.trim().isEmpty ? null : _body.text.trim(),
        photoUrls: [for (final photo in _photos) photo.path],
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(text('মতামত লিখুন', 'Write a review'))),
      body: ListView(
        padding: const EdgeInsets.all(ShopSpace.gutter),
        children: [
          _OrderItemCard(
            item: widget.item,
            note: text('অর্ডার ${widget.orderNo}', 'Order ${widget.orderNo}'),
          ),
          const SizedBox(height: ShopSpace.lg),
          Text(
            text('পণ্যটি কেমন লেগেছে?', 'How was it?'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ShopSpace.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var star = 1; star <= 5; star += 1)
                IconButton(
                  onPressed: () => setState(() => _rating = star),
                  tooltip: text(
                    '${shopNumber(star)} তারা',
                    star == 1 ? '1 star' : '$star stars',
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 48,
                  ),
                  icon: Icon(
                    star <= _rating ? Icons.star : Icons.star_border,
                    size: 36,
                    color: star <= _rating
                        ? PdSemanticColors.of(context).priceTag
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (_rating > 0) ...[
            const SizedBox(height: ShopSpace.xs),
            Center(
              child: Text(
                _ratingWord(_rating, text),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: ShopSpace.lg),
          Text(
            text('আপনার কথা', 'Your words'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ShopSpace.sm),
          TextField(
            controller: _body,
            maxLines: 5,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: text(
                'কী ভালো লেগেছে, কী ভালো লাগেনি',
                'What you liked, what you did not',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: ShopSpace.md),
          if (_photos.isNotEmpty) ...[
            Wrap(
              spacing: ShopSpace.md,
              runSpacing: ShopSpace.md,
              children: [
                for (var index = 0; index < _photos.length; index += 1)
                  _ChosenPhoto(
                    bytes: _photos[index].bytes,
                    label: text('ছবি সরান', 'Remove the photo'),
                    onRemove: () => setState(() => _photos.removeAt(index)),
                  ),
              ],
            ),
            const SizedBox(height: ShopSpace.md),
          ],
          if (_photos.length < _maxPhotos)
            _PickPhotoBox(
              label: text('ছবি যোগ করুন', 'Add a photo'),
              busy: _uploading,
              onTap: _addPhoto,
            ),
        ],
      ),
      bottomNavigationBar: _bottomBar(
        context,
        ShopPrimaryButton(
          label: text('মতামত জমা দিন', 'Submit the review'),
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}

/// S21 — ask to send one delivered item back, with one photo of the problem. The reason is one of
/// the five the server accepts, and the note is what a person reads before deciding.
class ShopReturnPage extends StatefulWidget {
  const ShopReturnPage({required this.item, required this.orderNo, super.key});

  final ShopOrderItem item;
  final String orderNo;

  @override
  State<ShopReturnPage> createState() => _ShopReturnPageState();
}

class _ShopReturnPageState extends State<ShopReturnPage> {
  final TextEditingController _note = TextEditingController();
  ({Uint8List bytes, String path})? _photo;
  String _reason = shopReturnReasons.first;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_uploading) return;
    setState(() => _uploading = true);
    final photo = await _pickShopPhoto(context);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (photo != null) _photo = photo;
    });
  }

  Future<void> _save() async {
    final session = ShopScope.read(context);
    final text = session.text;
    if (_reason == 'OTHER' && _note.text.trim().length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text('কারণটি একটু লিখুন।', 'Please write the reason.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final ok = await shopGuard(
      context,
      () => session.source.createReturn(
        orderItemId: widget.item.id,
        reason: _reason,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        photoUrl: _photo?.path,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(text('ফেরত ও অভিযোগ', 'Return or complain'))),
      body: ListView(
        padding: const EdgeInsets.all(ShopSpace.gutter),
        children: [
          _OrderItemCard(
            item: widget.item,
            note: text('অর্ডার ${widget.orderNo}', 'Order ${widget.orderNo}'),
          ),
          const SizedBox(height: ShopSpace.lg),
          Text(
            text('কী সমস্যা হয়েছে?', 'What went wrong?'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ShopSpace.sm),
          for (final reason in shopReturnReasons)
            Padding(
              padding: const EdgeInsets.only(bottom: ShopSpace.sm),
              child: _ReasonTile(
                label: shopReturnReasonName(reason, text.bengali),
                selected: reason == _reason,
                onTap: () => setState(() => _reason = reason),
              ),
            ),
          const SizedBox(height: ShopSpace.md),
          Text(
            text('সমস্যার ছবি দিন', 'Show the problem'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ShopSpace.sm),
          if (_photo != null)
            _ChosenPhoto(
              bytes: _photo!.bytes,
              label: text('ছবি সরান', 'Remove the photo'),
              onRemove: () => setState(() => _photo = null),
            )
          else
            _PickPhotoBox(
              label: text('ছবি তুলুন', 'Take a photo'),
              busy: _uploading,
              onTap: _addPhoto,
            ),
          const SizedBox(height: ShopSpace.md),
          TextField(
            controller: _note,
            maxLines: 4,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: text('আরও কিছু জানাতে চান?', 'Anything else to add?'),
              border: const OutlineInputBorder(),
            ),
          ),
          Text(
            text(
              'ফেরত মঞ্জুর হলে টাকা আপনার ওয়ালেটে জমা হবে।',
              'If the return is approved the money goes into your wallet.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar(
        context,
        ShopPrimaryButton(
          label: text('অভিযোগ পাঠান', 'Send the complaint'),
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}

/// Every return the customer asked for and what was decided.
class ShopReturnsListPage extends StatefulWidget {
  const ShopReturnsListPage({super.key});

  @override
  State<ShopReturnsListPage> createState() => _ShopReturnsListPageState();
}

class _ShopReturnsListPageState extends State<ShopReturnsListPage> {
  ShopLoad<List<ShopReturnView>>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(() => ShopScope.of(context).source.returns())..run();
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
    final load = _load!;
    return Scaffold(
      appBar: AppBar(title: Text(text('ফেরত ও অভিযোগ', 'Returns'))),
      body: AnimatedBuilder(
        animation: load,
        builder: (context, _) {
          if (!ShopScope.of(context).signedIn) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.lock_outline,
                title: text('আগে ঢুকুন', 'Sign in first'),
                body: text(
                  'ফেরতের অবস্থা দেখতে ঢুকতে হবে।',
                  'Sign in to see your returns.',
                ),
                actionLabel: text('ঢুকুন', 'Sign in'),
                onAction: () async {
                  if (await ShopNav.requireSignIn(context)) await load.run();
                },
              ),
            );
          }
          return ShopLoadView<List<ShopReturnView>>(
            load: load,
            text: text,
            onRefresh: load.run,
            builder: (context, rows) {
              if (rows.isEmpty) {
                return Center(
                  child: ShopEmptyState(
                    icon: Icons.assignment_return_outlined,
                    title: text('কোনো ফেরত নেই', 'No returns'),
                    body: text(
                      'পৌঁছানো অর্ডারের পণ্য ফেরত চাইলে এখানে দেখা যাবে।',
                      'A return on a delivered item appears here.',
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(ShopSpace.gutter),
                itemCount: rows.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: ShopSpace.md),
                itemBuilder: (context, index) {
                  final row = rows[index];
                  return Card(
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(ShopSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  row.itemName,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              Text(
                                shopReturnStatusName(row.status, text.bengali),
                                style: theme.textTheme.labelMedium,
                              ),
                            ],
                          ),
                          Text(
                            text(
                              'অর্ডার ${row.orderNo}',
                              'Order ${row.orderNo}',
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: ShopSpace.xs),
                          Text(
                            shopReturnReasonName(row.reason, text.bengali),
                            style: theme.textTheme.bodySmall,
                          ),
                          if (row.note != null)
                            Text(
                              row.note!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          if (row.photoUrl != null)
                            Padding(
                              padding: const EdgeInsets.only(top: ShopSpace.xs),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    size: 16,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: ShopSpace.xs),
                                  Text(
                                    text(
                                      'ছবি দেওয়া হয়েছে',
                                      'A photo was sent',
                                    ),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (row.refundBdt != null)
                            Text(
                              text(
                                'ফেরত ${shopTaka(row.refundBdt, bengali: true)}',
                                'Refund ${shopTaka(row.refundBdt, bengali: false)}',
                              ),
                              style: theme.textTheme.labelMedium,
                            ),
                          if (row.decisionNote != null)
                            Text(
                              row.decisionNote!,
                              style: theme.textTheme.labelSmall,
                            ),
                          if (row.createdAt != null)
                            Text(
                              shopDate(row.createdAt, bengali: text.bengali),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

/// The two words S20 prints beside the stars, so a rating is never a number alone.
String _ratingWord(int rating, ShopText text) => switch (rating) {
  5 => text('দারুণ', 'Excellent'),
  4 => text('ভালো', 'Good'),
  3 => text('মাঝারি', 'Okay'),
  2 => text('খারাপ', 'Poor'),
  _ => text('খুব খারাপ', 'Bad'),
};

/// The fixed button at the foot of S20 and S21: it stays put while the form scrolls.
Widget _bottomBar(BuildContext context, Widget child) => Material(
  color: Theme.of(context).colorScheme.surface,
  child: SafeArea(
    minimum: const EdgeInsets.fromLTRB(
      ShopSpace.gutter,
      ShopSpace.sm,
      ShopSpace.gutter,
      ShopSpace.md,
    ),
    child: child,
  ),
);

/// The product the review or the return is about, with the order it came from underneath.
class _OrderItemCard extends StatelessWidget {
  const _OrderItemCard({required this.item, required this.note});

  final ShopOrderItem item;
  final String note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(ShopSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ShopProductRow(
        photo: item.photo,
        title: item.name,
        pack: item.pack,
        priceBdt: item.unitPriceBdt,
        text: ShopScope.of(context).text,
        subtitle: note,
      ),
    );
  }
}

/// One picked photo, with the mark that takes it off the form again.
class _ChosenPhoto extends StatelessWidget {
  const _ChosenPhoto({
    required this.bytes,
    required this.label,
    required this.onRemove,
  });

  final Uint8List bytes;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
            child: Image.memory(
              bytes,
              width: 88,
              height: 88,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: Material(
              color: scheme.surface,
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: onRemove,
                tooltip: label,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.close, color: scheme.onSurface),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The dashed box that opens the photo picker, until the form is full.
class _PickPhotoBox extends StatelessWidget {
  const _PickPhotoBox({
    required this.label,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: scheme.outline,
          radius: ShopSpace.controlRadius,
        ),
        child: SizedBox(
          height: 96,
          width: double.infinity,
          child: Center(
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: scheme.primary),
                      const SizedBox(width: ShopSpace.sm),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A dashed rounded rectangle: the picture's way of saying "not filled in yet".
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var start = 0.0;
      while (start < metric.length) {
        final end = (start + 6).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(start, end), paint);
        start += 12;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

/// One answer to "কী সমস্যা হয়েছে?", as a radio the whole row can be tapped on.
class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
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
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: ShopSpace.target),
            padding: const EdgeInsets.symmetric(
              horizontal: ShopSpace.md,
              vertical: ShopSpace.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: ShopSpace.md),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One picked photo on its way to the server: the bytes for the thumbnail, and the path the review or
/// the return stores once the upload answers.
typedef _PickedPhoto = ({Uint8List bytes, String path});

/// The app's own photo picker (`pranidoctor/photo`), uploaded at once so a form only ever holds a
/// path the server wrote. A cancelled pick answers `null` in silence; anything else says so.
///
/// ponytail: no retry and no crop; the picker already refuses anything but jpeg, png or webp under
/// 12 MB, and the upload route checks the same again. Add a retry when it is seen to fail.
Future<_PickedPhoto?> _pickShopPhoto(
  BuildContext context, {
  String purpose = 'GENERAL_MEDIA',
}) async {
  final session = ShopScope.read(context);
  final text = session.text;
  final messenger = ScaffoldMessenger.of(context);
  void fail() => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text(
            'ছবিটি যোগ করা যায়নি। আবার চেষ্টা করুন।',
            'The photo could not be added. Try again.',
          ),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  try {
    final picked = await const MethodChannel('pranidoctor/photo')
        .invokeMapMethod<String, dynamic>('pick');
    if (picked == null) return null;
    final bytes = picked['bytes'];
    final mime = picked['mime'];
    if (bytes is! Uint8List || mime is! String) {
      fail();
      return null;
    }
    final path = await uploadShopPhoto(
      session.app.authApi,
      bytes,
      mime,
      purpose: purpose,
    );
    return (bytes: bytes, path: path);
  } catch (_) {
    fail();
    return null;
  }
}
