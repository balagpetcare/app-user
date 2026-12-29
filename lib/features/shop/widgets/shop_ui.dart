/// The pieces every shop screen is built from. Sizes and colours come from the theme
/// ([ColorScheme] and [PdSemanticColors]); nothing here hard-codes a hex value.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/semantic_roles.dart';
import '../models/shop_models.dart';
import 'shop_format.dart';

/// Radius, gutter and target sizes from the design: card 16, control 12–14, provider tile 18,
/// gutter 16, main button 52, every other target at least 48.
abstract final class ShopSpace {
  static const double gutter = 16;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double cardRadius = 16;
  static const double controlRadius = 14;
  static const double tileRadius = 18;
  static const double target = 48;
  static const double mainButton = 52;

  /// The search field and the basket button beside it share one height (C1, C2).
  static const double searchHeight = 50;
}

/// Bengali first, English through the app's language switch.
@immutable
class ShopText {
  const ShopText(this.bengali);

  final bool bengali;

  String call(String bn, String en) => bengali ? bn : en;
}

/// The four stock words, exactly as `GET /stock-legend` prints them. A state the server did not
/// name falls back to the neutral phrase rather than to "in stock".
const Map<String, String> _stockTextBn = {
  'IN_STOCK': 'মজুদ আছে',
  'LIMITED': 'সীমিত মজুদ',
  'OUT_OF_STOCK': 'মজুদ নেই',
  'UNKNOWN': 'অর্ডারের পর নিশ্চিত করা হবে',
};

const Map<String, String> _stockTextEn = {
  'IN_STOCK': 'In stock',
  'LIMITED': 'Limited stock',
  'OUT_OF_STOCK': 'Out of stock',
  'UNKNOWN': 'Confirmed after ordering',
};

String shopStockText(String state, ShopText text) => text(
  _stockTextBn[state] ?? _stockTextBn['UNKNOWN']!,
  _stockTextEn[state] ?? _stockTextEn['UNKNOWN']!,
);

bool shopStockBuyable(String state) =>
    state == 'IN_STOCK' || state == 'LIMITED';

Color shopStockColor(
  String state,
  ColorScheme scheme,
  PdSemanticColors roles,
) => switch (state) {
  'IN_STOCK' => scheme.primary,
  'LIMITED' => roles.reproduction,
  'OUT_OF_STOCK' => scheme.error,
  _ => scheme.onSurfaceVariant,
};

/// A product photo, or a quiet placeholder. Product photos are never copied into the app, so a
/// dead link must degrade, not break the row.
class ShopPhoto extends StatelessWidget {
  const ShopPhoto({
    required this.photo,
    this.size,
    this.width,
    this.height,
    this.radius = ShopSpace.controlRadius,
    this.fallbackAsset,
    this.semanticLabel,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    super.key,
  });

  final String? photo;
  final double? size;
  final double? width;
  final double? height;
  final double radius;
  final String? fallbackAsset;
  final String? semanticLabel;

  /// `BoxFit.contain` on the product page, so nothing is cut off; `cover` on a card.
  final BoxFit fit;

  /// The width to decode at. A card shows a 170 dp photo, so decoding the 1200 px original wastes
  /// memory on every row of an endless list.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = photo;
    final w = width ?? size;
    final h = height ?? size;
    final fallback = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: fallbackAsset == null
            ? Icon(Icons.storefront_outlined, color: scheme.onSurfaceVariant)
            : ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Image.asset(
                  fallbackAsset!,
                  fit: BoxFit.cover,
                  width: w,
                  height: h,
                  excludeFromSemantics: true,
                ),
              ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: w,
        height: h,
        child: url == null || url.isEmpty
            ? fallback
            : Image.network(
                url,
                fit: fit,
                cacheWidth: cacheWidth,
                semanticLabel: semanticLabel,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : fallback,
              ),
      ),
    );
  }
}

/// Who is selling it. The design never shows a shop's logo here; the department drawing does.
class ShopDepartmentIcon extends StatelessWidget {
  const ShopDepartmentIcon({
    required this.department,
    this.size = 56,
    this.text = const ShopText(true),
    super.key,
  });

  final ShopDepartment department;
  final double size;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            department.asset,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => Icon(
              Icons.category_outlined,
              color: scheme.onPrimaryContainer,
              size: size * 0.5,
            ),
          ),
        ),
        const SizedBox(height: ShopSpace.sm),
        SizedBox(
          width: size + 16,
          child: Text(
            department.name(text.bengali),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}

/// One department as R1 draws it: the photo fills the top edge to edge, the name sits under it in a
/// fixed-height strip so every tile in a row is the same height.
class ShopDepartmentCard extends StatelessWidget {
  const ShopDepartmentCard({
    required this.department,
    required this.onTap,
    this.text = const ShopText(true),
    this.nameHeight = 46,
    super.key,
  });

  final ShopDepartment department;
  final VoidCallback onTap;
  final ShopText text;
  final double nameHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(ShopSpace.cardRadius);
    return Semantics(
      button: true,
      label: department.name(text.bengali),
      excludeSemantics: true,
      child: Material(
        color: scheme.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                Expanded(
                  child: SizedBox(
                    width: double.infinity,
                    child: Image.asset(
                      department.asset,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.category_outlined,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: nameHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ShopSpace.xs,
                    ),
                    child: Center(
                      child: Text(
                        department.name(text.bengali),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          height: 1.2,
                        ),
                      ),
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

/// B4: one of the eight animals, four to a row, photo instead of a paw icon.
class ShopAnimalCard extends StatelessWidget {
  const ShopAnimalCard({
    required this.animal,
    required this.onTap,
    this.text = const ShopText(true),
    this.nameHeight = 34,
    super.key,
  });

  final ShopAnimal animal;
  final VoidCallback onTap;
  final ShopText text;
  final double nameHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(ShopSpace.cardRadius);
    return Semantics(
      button: true,
      label: animal.name(text.bengali),
      excludeSemantics: true,
      child: Material(
        color: scheme.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                Expanded(
                  child: SizedBox(
                    width: double.infinity,
                    child: Image.asset(
                      animal.asset,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(Icons.pets, color: scheme.primary),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: nameHeight,
                  child: Center(
                    child: Text(
                      animal.name(text.bengali),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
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

/// The shop's search entry point. It is a button, not an input: tapping it opens S04, which owns
/// the field, the recent searches and the suggestions.
class ShopSearchField extends StatelessWidget {
  const ShopSearchField({
    required this.onTap,
    this.text = const ShopText(true),
    super.key,
  });

  final VoidCallback onTap;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      label: text('পণ্য খুঁজুন', 'Search products'),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
        child: Container(
          height: ShopSpace.searchHeight,
          padding: const EdgeInsets.symmetric(horizontal: ShopSpace.md),
          decoration: BoxDecoration(
            // C1: white on light, the raised surface on dark, with the primary outline so the
            // field reads as a field instead of fading into the page.
            color: scheme.brightness == Brightness.dark
                ? scheme.surfaceContainerHigh
                : scheme.surface,
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
            border: Border.all(color: scheme.primary, width: 1.5),
          ),
          child: Row(
            children: [
              Icon(Icons.search, size: 22, color: scheme.primary),
              const SizedBox(width: ShopSpace.sm),
              Expanded(
                child: Text(
                  text(
                    'ওষুধ, খাদ্য বা পণ্যের নাম',
                    'Medicine, feed or product',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// C2: the basket control beside the search field. 50 dp, icon centred, badge on the corner and
/// never clipped by the button's own shape.
class ShopBasketButton extends StatelessWidget {
  const ShopBasketButton({
    required this.onTap,
    this.count = 0,
    this.text = const ShopText(true),
    super.key,
  });

  final VoidCallback onTap;
  final int count;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: text('ঝুড়ি', 'Basket'),
      value: text('$count টি', '$count items'),
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: ShopSpace.searchHeight,
            height: ShopSpace.searchHeight,
            child: Material(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
                child: Center(
                  child: Icon(
                    Icons.shopping_basket_outlined,
                    size: 24,
                    color: scheme.onPrimary,
                  ),
                ),
              ),
            ),
          ),
          if (count > 0)
            Positioned(
              top: -5,
              right: -5,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.error,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.surface, width: 1.5),
                ),
                child: Text(
                  shopNumber(count, bengali: text.bengali),
                  style: TextStyle(
                    color: scheme.onError,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A price on a plain tinted chip. The gold tag, its string and the wooden shelf are gone: every
/// card is a plain white card now.
class ShopPriceTag extends StatelessWidget {
  const ShopPriceTag({
    required this.priceBdt,
    this.text = const ShopText(true),
    this.large = false,
    this.strikethroughFromBdt,
    super.key,
  });

  /// `null` when we have no price for the item: the chip is then simply not drawn.
  final double? priceBdt;
  final ShopText text;
  final bool large;

  /// When the price went down, the old price is struck through beside the new one.
  final double? strikethroughFromBdt;

  @override
  Widget build(BuildContext context) {
    final price = priceBdt;
    if (price == null) return const SizedBox.shrink();
    final roles = PdSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tag = Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? ShopSpace.md : ShopSpace.sm,
        vertical: large ? 6 : 3,
      ),
      decoration: BoxDecoration(
        color: roles.priceTag,
        borderRadius: BorderRadius.circular(large ? 10 : 8),
      ),
      child: Text(
        shopTaka(price, bengali: text.bengali),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style:
            (large
                    ? Theme.of(context).textTheme.titleMedium
                    : Theme.of(context).textTheme.labelLarge)
                ?.copyWith(
                  color: roles.onPriceTag,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
      ),
    );
    final old = strikethroughFromBdt;
    return Semantics(
      label: shopTaka(price, bengali: text.bengali),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: tag),
          if (old != null && old > price) ...[
            const SizedBox(width: ShopSpace.xs),
            Flexible(
              child: Text(
                shopTaka(old, bengali: text.bengali),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ShopSectionHeader extends StatelessWidget {
  const ShopSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.lg,
        ShopSpace.sm,
        ShopSpace.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// The one product card (C4, R1). Every list, shelf, wishlist and search result uses it: two to a
/// row, white, square photo with the heart on it, name in two lines, price, one small line and a
/// button that says what can be done right now.
///
/// The three touch areas — card, heart, button — are separate, each at least 44 dp and each with its
/// own label, so a screen reader never has to guess and the heart never opens the product.
class ShopProductTile extends StatelessWidget {
  const ShopProductTile({
    required this.item,
    required this.onTap,
    this.text = const ShopText(true),
    this.saved = false,
    this.quantity = 0,
    this.notified = false,
    this.savingsBdt,
    this.onAdd,
    this.onQuantity,
    this.onWishlist,
    this.onChooseVariant,
    this.onPrescription,
    this.onNotify,
    super.key,
  });

  final ShopItem item;
  final VoidCallback onTap;
  final ShopText text;

  /// The heart is filled when this item is on the wishlist.
  final bool saved;

  /// How many of this variant are already in the basket; `0` shows the add button.
  final int quantity;

  /// "এলে জানাবেন" was tapped before.
  final bool notified;

  /// Cheaper than another site by this much; drawn instead of the stock line when it is set.
  final double? savingsBdt;

  final VoidCallback? onAdd;
  final ValueChanged<int>? onQuantity;
  final VoidCallback? onWishlist;
  final VoidCallback? onChooseVariant;
  final VoidCallback? onPrescription;
  final VoidCallback? onNotify;

  bool get _notForSale => item.availability == shopAvailabilityNotForSale;
  bool get _outOfStock => item.availability == shopAvailabilityOutOfStock;
  bool get _buyable => !_notForSale && !_outOfStock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(ShopSpace.cardRadius);
    final faded = !_buyable;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(ShopSpace.cardRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(ShopSpace.cardRadius),
                        ),
                        child: Opacity(
                          opacity: faded ? 0.55 : 1,
                          child: ShopPhoto(
                            photo: item.photo,
                            radius: 0,
                            fit: BoxFit.cover,
                            // C7: decode at card width, not at the original 1200 px.
                            cacheWidth:
                                (MediaQuery.sizeOf(context).width *
                                        MediaQuery.devicePixelRatioOf(context) /
                                        2)
                                    .round(),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        ShopSpace.sm,
                        ShopSpace.sm,
                        ShopSpace.sm,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: ShopSpace.xs),
                          if (item.priceBdt != null)
                            Text(
                              item.priceFromBdt != null
                                  ? text(
                                      '${shopTaka(item.priceFromBdt, bengali: text.bengali)} থেকে',
                                      'from ${shopTaka(item.priceFromBdt, bengali: false)}',
                                    )
                                  : shopTaka(
                                      item.priceBdt,
                                      bengali: text.bengali,
                                    ),
                              maxLines: 1,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          const SizedBox(height: 2),
                          _noteLine(context, theme, scheme),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Semantics(
                    button: true,
                    label: saved
                        ? text(
                            'পছন্দের তালিকা থেকে সরান',
                            'Remove from wishlist',
                          )
                        : text('পছন্দের তালিকায় যোগ করুন', 'Add to wishlist'),
                    excludeSemantics: true,
                    child: Material(
                      color: scheme.surface.withValues(alpha: 0.9),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onWishlist,
                        child: Center(
                          child: Icon(
                            saved ? Icons.favorite : Icons.favorite_border,
                            size: 22,
                            color: saved
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(ShopSpace.sm),
            child: _button(context, scheme),
          ),
        ],
      ),
    );
  }

  Widget _noteLine(BuildContext context, ThemeData theme, ColorScheme scheme) {
    final savings = savingsBdt;
    if (_notForSale) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          text('এখন পাওয়া যাচ্ছে না', 'Not for sale yet'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final String label;
    final Color color;
    if (savings != null && savings > 0) {
      label = text(
        'অন্য সাইটের চেয়ে ${shopTaka(savings, bengali: true)} কম',
        '${shopTaka(savings, bengali: false)} less than another site',
      );
      color = scheme.primary;
    } else if (_outOfStock) {
      label = text('মজুদ নেই', 'Out of stock');
      color = scheme.error;
    } else {
      label = shopStockText(item.stock, text);
      color = shopStockColor(item.stock, scheme, PdSemanticColors.of(context));
    }
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(color: color),
    );
  }

  Widget _button(BuildContext context, ColorScheme scheme) {
    final theme = Theme.of(context);
    if (!_buyable) {
      return _CardAction(
        label: notified
            ? text('জানানো হবে', 'We will tell you')
            : text('এলে জানাবেন', 'Tell me when it is here'),
        onTap: notified ? null : onNotify,
        filled: false,
      );
    }
    if (quantity > 0 && onQuantity != null) {
      return Row(
        children: [
          _StepButton(
            icon: Icons.remove,
            label: text('সংখ্যা কমান', 'Fewer'),
            onTap: () => onQuantity!(quantity - 1),
          ),
          Expanded(
            child: Text(
              shopNumber(quantity, bengali: text.bengali),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add,
            label: text('সংখ্যা বাড়ান', 'More'),
            onTap: quantity >= ShopCartLimits.maxQuantity
                ? null
                : () => onQuantity!(quantity + 1),
          ),
        ],
      );
    }
    if (item.needsPrescription && onPrescription != null) {
      return _CardAction(
        label: text('প্রেসক্রিপশন লাগবে', 'Prescription needed'),
        onTap: onPrescription,
        filled: false,
        tone: _CardTone.info,
      );
    }
    if (item.variantCount > 1 && onChooseVariant != null) {
      return _CardAction(
        label: text('ধরন বেছে নিন', 'Choose a pack'),
        onTap: onChooseVariant,
        filled: false,
        tone: _CardTone.info,
      );
    }
    return _CardAction(
      label: text('ঝুড়িতে নিন', 'Add to basket'),
      onTap: onAdd,
      filled: true,
      icon: Icons.add_shopping_cart,
    );
  }
}

/// The quantity ceiling the server enforces, mirrored so the card cannot offer one more.
abstract final class ShopCartLimits {
  static const int maxQuantity = 20;
}

enum _CardTone { primary, info }

class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.label,
    required this.onTap,
    required this.filled,
    this.icon,
    this.tone = _CardTone.primary,
  });

  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final IconData? icon;
  final _CardTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = filled
        ? scheme.onPrimary
        : (tone == _CardTone.info
              ? scheme.onSecondaryContainer
              : scheme.primary);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: filled
            ? scheme.primary
            : (tone == _CardTone.info
                  ? scheme.secondaryContainer
                  : scheme.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          side: filled || tone == _CardTone.info
              ? BorderSide.none
              : BorderSide(color: scheme.primary),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: ShopSpace.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: foreground),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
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

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Icon(icon, size: 20, color: scheme.primary),
        ),
      ),
    );
  }
}

/// The height a two-column card needs at the current text scale. Pages compute it once per build
/// and hand it to the grid, so a card is never clipped at 320 dp or at 1.3 text.
///
/// The numbers are read back off the theme the tile itself uses, so the card cannot drift from its
/// own contents: photo, text block, button, paddings and the 1 dp border on each side.
double shopCardHeight(BuildContext context, double cardWidth) {
  final scaler = MediaQuery.textScalerOf(context);
  final theme = Theme.of(context).textTheme;
  double line(TextStyle? style, double size, double height, {int lines = 1}) =>
      scaler.scale(style?.fontSize ?? size) * (style?.height ?? height) * lines;

  final name = line(theme.bodyMedium, 14, 1.3, lines: 2);
  final price = line(theme.titleMedium, 16, 1.5);
  final note = line(theme.labelSmall, 11, 1.45);
  final buttonText = line(theme.labelLarge, 14, 1.43);
  final button = buttonText > 44 ? buttonText : 44.0;
  return cardWidth +
      ShopSpace.sm +
      name +
      ShopSpace.xs +
      price +
      2 +
      note +
      ShopSpace.sm * 2 +
      button +
      2;
}

/// The two-column grid R1 draws: square photo, name, price, one line, button.
SliverGridDelegate shopTwoColumnGrid(BuildContext context, {double extra = 0}) {
  const gutter = ShopSpace.gutter;
  const gap = ShopSpace.md;
  final width = MediaQuery.sizeOf(context).width - gutter * 2 - gap;
  final cardWidth = width / 2;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    mainAxisSpacing: gap,
    crossAxisSpacing: gap,
    mainAxisExtent: shopCardHeight(context, cardWidth) + extra,
  );
}

/// The height of one card in a side-scrolling row on the front page.
double shopCardRowHeight(BuildContext context, double cardWidth) =>
    shopCardHeight(context, cardWidth) + 2;

/// One product in a vertical list (S05, S17, S18).
class ShopProductRow extends StatelessWidget {
  const ShopProductRow({
    required this.photo,
    required this.title,
    required this.priceBdt,
    this.onTap,
    this.pack,
    this.subtitle,
    this.stock,
    this.trailing,
    this.text = const ShopText(true),
    this.strikeFromBdt,
    super.key,
  });

  final String? photo;
  final String title;
  final String? pack;
  final String? subtitle;
  final double? priceBdt;
  final double? strikeFromBdt;
  final String? stock;
  final VoidCallback? onTap;
  final Widget? trailing;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ShopSpace.gutter,
          vertical: ShopSpace.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShopPhoto(photo: photo, size: 72),
            const SizedBox(width: ShopSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
                  ),
                  // An imported variant whose own name repeats the product name would print the
                  // same line twice; the pack only means something when it says something new.
                  if (pack != null && pack!.isNotEmpty && pack != title)
                    Text(
                      pack!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: ShopSpace.sm),
                  // A wrap, not a row: at 1.3 text in a narrow column the price and the stock line
                  // together are wider than the column and the stock drops to a second line.
                  Wrap(
                    spacing: ShopSpace.sm,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ShopPriceTag(
                        priceBdt: priceBdt,
                        text: text,
                        strikethroughFromBdt: strikeFromBdt,
                      ),
                      if (stock != null)
                        Text(
                          shopStockText(stock!, text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: shopStockColor(
                              stock!,
                              scheme,
                              PdSemanticColors.of(context),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: ShopSpace.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// The prescription panel: dark green, and never a dose we invented.
class ShopPrescriptionBadge extends StatelessWidget {
  const ShopPrescriptionBadge({this.text = const ShopText(true), super.key});

  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ShopSpace.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.description_outlined,
            size: 14,
            color: scheme.onPrimaryContainer,
          ),
          const SizedBox(width: ShopSpace.xs),
          Text(
            text('প্রেসক্রিপশন লাগবে', 'Prescription needed'),
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}

/// A block of evidence the customer can check: this variant, other sites, our price.
class ShopComparisonBars extends StatelessWidget {
  const ShopComparisonBars({
    required this.comparison,
    required this.ourPriceBdt,
    this.text = const ShopText(true),
    this.onWrongPrice,
    this.showSiteNames = true,
    super.key,
  });

  final ShopComparison comparison;
  final double ourPriceBdt;
  final ShopText text;
  final VoidCallback? onWrongPrice;

  /// Off when the shop is set not to name other sites; the bars stay, the names go.
  final bool showSiteNames;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = PdSemanticColors.of(context);
    final highest = [
      ourPriceBdt,
      ...comparison.rows.map((row) => row.priceBdt),
    ].fold<double>(1, (a, b) => b > a ? b : a);

    Widget bar(String label, double price, {required bool ours}) {
      final share = (price / highest).clamp(0.05, 1.0);
      return Padding(
        padding: const EdgeInsets.only(bottom: ShopSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: ours ? FontWeight.w700 : FontWeight.w400,
                      color: ours ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: ShopSpace.sm),
                Text(
                  shopTaka(price, bengali: text.bengali),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: ours ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  ours ? scheme.primary : roles.shelf,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar(text('আমাদের দাম', 'Our price'), ourPriceBdt, ours: true),
        for (final row in comparison.rows)
          bar(
            showSiteNames
                ? row.siteName
                : text('অন্য একটি সাইট', 'Another site'),
            row.priceBdt,
            ours: false,
          ),
        if (comparison.oursIsCheapest)
          Padding(
            padding: const EdgeInsets.only(top: ShopSpace.xs),
            child: Row(
              children: [
                Icon(Icons.verified_outlined, size: 16, color: scheme.primary),
                const SizedBox(width: ShopSpace.xs),
                Expanded(
                  child: Text(
                    text(
                      'দেখানো সব সাইটের মধ্যে আমাদের দাম সবচেয়ে কম',
                      'Cheapest of every site shown',
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (onWrongPrice != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onWrongPrice,
              icon: const Icon(Icons.report_outlined, size: 18),
              label: Text(text('দাম ভুল? জানান', 'Wrong price? Tell us')),
            ),
          ),
      ],
    );
  }
}

class ShopQuantityStepper extends StatelessWidget {
  const ShopQuantityStepper({
    required this.quantity,
    required this.onChanged,
    this.min = 1,
    this.max = 20,
    this.text = const ShopText(true),
    super.key,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget button(
      IconData icon,
      String label,
      bool enabled,
      VoidCallback onTap,
    ) => SizedBox(
      width: ShopSpace.target,
      height: ShopSpace.target,
      child: IconButton(
        onPressed: enabled ? onTap : null,
        icon: Icon(icon, size: 20),
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: scheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          Icons.remove,
          text('কমান', 'Decrease'),
          quantity > min,
          () => onChanged(quantity - 1),
        ),
        SizedBox(
          width: 44,
          child: Text(
            shopNumber(quantity, bengali: text.bengali),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        button(
          Icons.add,
          text('বাড়ান', 'Increase'),
          quantity < max,
          () => onChanged(quantity + 1),
        ),
      ],
    );
  }
}

class ShopVariantChips extends StatelessWidget {
  const ShopVariantChips({
    required this.variants,
    required this.selectedId,
    required this.onSelected,
    this.text = const ShopText(true),
    super.key,
  });

  final List<ShopVariant> variants;
  final String? selectedId;
  final ValueChanged<ShopVariant> onSelected;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (variants.length < 2) return const SizedBox.shrink();
    return Wrap(
      spacing: ShopSpace.sm,
      runSpacing: ShopSpace.sm,
      children: [
        for (final variant in variants)
          Semantics(
            selected: variant.id == selectedId,
            button: true,
            child: InkWell(
              onTap: variant.available ? () => onSelected(variant) : null,
              borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              child: Container(
                constraints: const BoxConstraints(minHeight: ShopSpace.target),
                padding: const EdgeInsets.symmetric(
                  horizontal: ShopSpace.md,
                  vertical: ShopSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: variant.id == selectedId
                      ? scheme.primaryContainer
                      : scheme.surface,
                  borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
                  border: Border.all(
                    color: variant.id == selectedId
                        ? scheme.primary
                        : scheme.outlineVariant,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      variant.pack ?? variant.name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: variant.id == selectedId
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    Text(
                      shopTaka(variant.priceBdt, bengali: text.bengali),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (!variant.available)
                      Text(
                        shopStockText(variant.stock, text),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ShopRatingStars extends StatelessWidget {
  const ShopRatingStars({
    required this.rating,
    this.text = const ShopText(true),
    this.size = 16,
    this.showCount = true,
    super.key,
  });

  final ShopRating? rating;
  final ShopText text;
  final double size;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final value = rating;
    if (value == null || !value.shown) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final roles = PdSemanticColors.of(context);
    return Semantics(
      label: text(
        '${shopRating(value.average)} তারা, ${shopNumber(value.count)} টি মতামত',
        '${value.average.toStringAsFixed(1)} stars, ${value.count} reviews',
      ),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star += 1)
            Icon(
              star <= value.average.round()
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              size: size,
              color: roles.priceTag,
            ),
          if (showCount) ...[
            const SizedBox(width: ShopSpace.xs),
            Text(
              '${shopRating(value.average, bengali: text.bengali)}'
              ' (${shopNumber(value.count, bengali: text.bengali)})',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The bar at the bottom of a screen with a total and one main action.
class ShopBottomBar extends StatelessWidget {
  const ShopBottomBar({
    required this.children,
    this.total,
    this.totalLabel,
    this.text = const ShopText(true),
    super.key,
  });

  final List<Widget> children;
  final double? total;
  final String? totalLabel;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ShopSpace.gutter,
            ShopSpace.sm,
            ShopSpace.gutter,
            ShopSpace.sm,
          ),
          child: Row(
            children: [
              if (total != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        totalLabel ?? text('মোট', 'Total'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        shopTaka(total!, bengali: text.bengali),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// The one main button: 52 dp, disabled while a request is in flight.
class ShopPrimaryButton extends StatelessWidget {
  const ShopPrimaryButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: ShopSpace.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    final button = SizedBox(
      height: ShopSpace.mainButton,
      child: FilledButton(onPressed: busy ? null : onPressed, child: child),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class ShopSkeleton extends StatelessWidget {
  const ShopSkeleton({
    this.height = 16,
    this.width,
    this.radius = 8,
    super.key,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// A page-shaped skeleton: header, a row of tiles, then rows.
class ShopSkeletonPage extends StatelessWidget {
  const ShopSkeletonPage({this.text = const ShopText(true), super.key});

  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final gutter = ShopSpace.gutter;
    return Semantics(
      label: text('লোড হচ্ছে', 'Loading'),
      child: ListView(
        padding: EdgeInsets.all(gutter),
        children: const [
          ShopSkeleton(height: 24, width: 180),
          SizedBox(height: ShopSpace.lg),
          Row(
            children: [
              Expanded(child: ShopSkeleton(height: 140, radius: 16)),
              SizedBox(width: ShopSpace.md),
              Expanded(child: ShopSkeleton(height: 140, radius: 16)),
            ],
          ),
          SizedBox(height: ShopSpace.xl),
          ShopSkeleton(height: 18, width: 140),
          SizedBox(height: ShopSpace.md),
          ShopSkeleton(height: 72, radius: 12),
          SizedBox(height: ShopSpace.md),
          ShopSkeleton(height: 72, radius: 12),
          SizedBox(height: ShopSpace.md),
          ShopSkeleton(height: 72, radius: 12),
        ],
      ),
    );
  }
}

class ShopEmptyState extends StatelessWidget {
  const ShopEmptyState({
    required this.title,
    this.body,
    this.icon = Icons.shopping_basket_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? body;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ShopSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: ShopSpace.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (body != null) ...[
              const SizedBox(height: ShopSpace.sm),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: ShopSpace.lg),
              ShopPrimaryButton(
                label: actionLabel!,
                onPressed: onAction,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A failure the customer can read, with one way forward. Never a stack trace.
class ShopErrorView extends StatelessWidget {
  const ShopErrorView({
    required this.message,
    this.onRetry,
    this.retryLabel,
    this.offline = false,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ShopSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 44,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: ShopSpace.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: ShopSpace.lg),
              ShopPrimaryButton(
                label: retryLabel ?? 'আবার চেষ্টা করুন',
                onPressed: onRetry,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A thin strip that says the phone is offline while cached rows stay on screen.
class ShopOfflineBanner extends StatelessWidget {
  const ShopOfflineBanner({this.text = const ShopText(true), super.key});

  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roles = PdSemanticColors.of(context);
    return Container(
      width: double.infinity,
      color: roles.reproductionSurface,
      padding: const EdgeInsets.symmetric(
        horizontal: ShopSpace.gutter,
        vertical: ShopSpace.sm,
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 16, color: roles.reproduction),
          const SizedBox(width: ShopSpace.sm),
          Expanded(
            child: Text(
              text(
                'ইন্টারনেট নেই — যা দেখা যাচ্ছে তা পুরোনো হতে পারে।',
                'No internet — what you see may be out of date.',
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: roles.reproduction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A provider row: name, role, distance, fee, rating, online state. Never a phone number.
class ShopProviderCard extends StatelessWidget {
  const ShopProviderCard({
    required this.name,
    required this.role,
    required this.onTap,
    this.photo,
    this.distanceKm,
    this.feeBdt,
    this.rating,
    this.online,
    this.avatar,
    this.text = const ShopText(true),
    super.key,
  });

  final String name;
  final String role;
  final String? photo;
  final double? distanceKm;
  final double? feeBdt;
  final ShopRating? rating;
  final bool? online;
  final IconData? avatar;
  final VoidCallback onTap;
  final ShopText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: ShopSpace.gutter,
        vertical: ShopSpace.xs,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShopSpace.tileRadius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ShopSpace.tileRadius),
        child: Padding(
          padding: const EdgeInsets.all(ShopSpace.md),
          child: Row(
            children: [
              photo != null
                  ? ShopPhoto(
                      photo: photo,
                      size: 56,
                      radius: ShopSpace.tileRadius,
                    )
                  : Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          ShopSpace.tileRadius,
                        ),
                      ),
                      child: Icon(
                        avatar ?? Icons.medical_services_outlined,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
              const SizedBox(width: ShopSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: ShopSpace.xs),
                    Wrap(
                      spacing: ShopSpace.sm,
                      runSpacing: 2,
                      children: [
                        if (distanceKm != null)
                          Text(
                            text(
                              '${shopNumber(distanceKm!.toStringAsFixed(1))} কিমি',
                              '${distanceKm!.toStringAsFixed(1)} km',
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        if (feeBdt != null)
                          Text(
                            shopTaka(feeBdt, bengali: text.bengali),
                            style: theme.textTheme.labelSmall,
                          ),
                        if (online != null)
                          Text(
                            online!
                                ? text('এখন আছেন', 'Available now')
                                : text('এখন নেই', 'Unavailable'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: online!
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ShopRatingStars(rating: rating, text: text, size: 14),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
