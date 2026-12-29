/// The pieces every library screen is cut from: covers, rows, shelf cards, badges, the empty and
/// error views, and the library's own bottom bar. Sizes and colours come from the theme.
library;

import 'package:material_ui/material_ui.dart';

import '../books_words.dart';

abstract final class BooksSpace {
  static const double gutter = 16;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double cardRadius = 16;
  static const double controlRadius = 12;
  static const double tileRadius = 14;
  static const double target = 48;
  static const double mainButton = 52;
  static const double coverWidth = 96;
  static const double coverHeight = 132;
  static const double shelfCoverWidth = 116;
  static const double shelfCoverHeight = 158;
}

/// The gold the design uses for the drawer tag and "new" marks.
const booksGold = Color(0xFFC79A2E);

/// A book cover from the server, with a quiet fallback when the book has no picture yet (the
/// designs' placeholder books never ship as real data, so most covers are absent locally).
class BookCover extends StatelessWidget {
  const BookCover({
    required this.url,
    required this.title,
    required this.mediaUrl,
    this.width = BooksSpace.coverWidth,
    this.height = BooksSpace.coverHeight,
    this.radius = BooksSpace.controlRadius,
    super.key,
  });

  final String? url;
  final String title;
  final String Function(String path) mediaUrl;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shadow = BorderRadius.circular(radius);
    final source = url;
    return ClipRRect(
      borderRadius: shadow,
      child: SizedBox(
        width: width,
        height: height,
        child: source == null || source.isEmpty
            ? _fallback(context)
            : Image.network(
                mediaUrl(source),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => _fallback(context),
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : ColoredBox(color: scheme.surfaceContainerHighest),
              ),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(BooksSpace.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.menu_book_outlined, color: scheme.onSurfaceVariant),
            const SizedBox(height: BooksSpace.xs),
            Flexible(
              child: Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "৳ ২৫০" or the free word. A paid book with no price yet prints nothing (S08, no bracket text).
class BookPriceTag extends StatelessWidget {
  const BookPriceTag({
    required this.access,
    this.priceBdt,
    required this.bengali,
    super.key,
  });

  final String access;
  final double? priceBdt;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final price = priceBdt;
    if (access == 'FREE') {
      return Text(
        bookWord('free', bengali),
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
      );
    }
    if (price == null) return const SizedBox.shrink();
    return Text(
      '৳ ${bookPrice(price, bengali)}',
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}

class BooksBadge extends StatelessWidget {
  const BooksBadge({required this.text, this.gold = false, super.key});

  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = gold ? booksGold : scheme.secondaryContainer;
    final foreground = gold ? Colors.white : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// One book in a vertical list: cover, title, author, price, and a progress line when the book is
/// already being read (S05, S21).
class BookListTile extends StatelessWidget {
  const BookListTile({
    required this.title,
    this.author,
    this.coverUrl,
    required this.access,
    this.priceBdt,
    this.progressLabel,
    this.progress,
    this.badge,
    this.trailing,
    required this.mediaUrl,
    required this.bengali,
    this.onTap,
    super.key,
  });

  final String title;
  final String? author;
  final String? coverUrl;
  final String access;
  final double? priceBdt;
  final String? progressLabel;
  final double? progress;
  final String? badge;
  final Widget? trailing;
  final String Function(String path) mediaUrl;
  final bool bengali;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final authorName = author;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(BooksSpace.cardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: BooksSpace.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: coverUrl, title: title, mediaUrl: mediaUrl),
            const SizedBox(width: BooksSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (authorName != null && authorName.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      authorName,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: BooksSpace.xs),
                  Row(
                    children: [
                      BookPriceTag(
                        access: access,
                        priceBdt: priceBdt,
                        bengali: bengali,
                      ),
                      if (badge != null && badge!.isNotEmpty) ...[
                        const SizedBox(width: BooksSpace.sm),
                        BooksBadge(text: badge!),
                      ],
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: BooksSpace.sm),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress!.clamp(0, 1),
                        minHeight: 4,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                    if (progressLabel != null && progressLabel!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        progressLabel!,
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: BooksSpace.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// The horizontal shelf card (S02's new arrivals and free books).
class BookShelfCard extends StatelessWidget {
  const BookShelfCard({
    required this.title,
    this.author,
    this.coverUrl,
    required this.access,
    this.priceBdt,
    this.isNew = false,
    required this.mediaUrl,
    required this.bengali,
    this.onTap,
    super.key,
  });

  final String title;
  final String? author;
  final String? coverUrl;
  final String access;
  final double? priceBdt;
  final bool isNew;
  final String Function(String path) mediaUrl;
  final bool bengali;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final authorName = author;
    return SizedBox(
      width: BooksSpace.shelfCoverWidth + 8,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BooksSpace.controlRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                BookCover(
                  url: coverUrl,
                  title: title,
                  mediaUrl: mediaUrl,
                  width: BooksSpace.shelfCoverWidth,
                  height: BooksSpace.shelfCoverHeight,
                ),
                if (isNew)
                  Positioned(
                    top: BooksSpace.sm,
                    left: BooksSpace.sm,
                    child: BooksBadge(
                      text: bookWord('tagNew', bengali),
                      gold: true,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: BooksSpace.sm),
            Text(
              title,
              style: text.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (authorName != null && authorName.isNotEmpty)
              Text(
                authorName,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 2),
            BookPriceTag(access: access, priceBdt: priceBdt, bengali: bengali),
          ],
        ),
      ),
    );
  }
}

class BooksSectionHeader extends StatelessWidget {
  const BooksSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        BooksSpace.gutter,
        BooksSpace.lg,
        BooksSpace.gutter,
        BooksSpace.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// S24, S25 and the in-between states: one icon, one sentence, one way out.
class BooksMessageView extends StatelessWidget {
  const BooksMessageView({
    required this.icon,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final message = body;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(BooksSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: scheme.primary),
              const SizedBox(height: BooksSpace.lg),
              Text(title, textAlign: TextAlign.center, style: text.titleMedium),
              if (message != null && message.isNotEmpty) ...[
                const SizedBox(height: BooksSpace.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: BooksSpace.xl),
                FilledButton(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(180, BooksSpace.target),
                  ),
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class BooksLoading extends StatelessWidget {
  const BooksLoading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: CircularProgressIndicator(),
    ),
  );
}

/// The library's own bottom bar (D1). It exists only inside the library; the app's own bar is not
/// changed.
class BooksBottomBar extends StatelessWidget {
  const BooksBottomBar({
    required this.index,
    required this.onSelect,
    required this.bengali,
    super.key,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final bool bengali;

  static const _items = <(String, IconData, IconData)>[
    ('home', Icons.home_outlined, Icons.home),
    ('subjects', Icons.category_outlined, Icons.category),
    (
      'myBooks',
      Icons.collections_bookmark_outlined,
      Icons.collections_bookmark,
    ),
    ('downloads', Icons.download_outlined, Icons.download),
  ];

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: onSelect,
      height: 64,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final item in _items)
          NavigationDestination(
            icon: Icon(item.$2),
            selectedIcon: Icon(item.$3),
            label: bookWord(item.$1, bengali),
            tooltip: bookWord(item.$1, bengali),
          ),
      ],
    );
  }
}

/// A small square button that never falls below the 48 dp target (C4).
IconButton booksIconButton({
  required IconData icon,
  required String label,
  VoidCallback? onPressed,
}) => IconButton(
  icon: Icon(icon),
  onPressed: onPressed,
  tooltip: label,
  constraints: const BoxConstraints(
    minWidth: BooksSpace.target,
    minHeight: BooksSpace.target,
  ),
);

/// The horizontal list of a shelf.
Widget booksShelfRail(List<Widget> children) => SizedBox(
  height: BooksSpace.shelfCoverHeight + 96,
  child: ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
    itemCount: children.length,
    separatorBuilder: (_, _) => const SizedBox(width: BooksSpace.md),
    itemBuilder: (context, index) => children[index],
  ),
);
