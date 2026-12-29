part of '../../main.dart';

/// The pieces the customer home is built from: the search pill, the four provider tiles, the row
/// and card shapes the sections share, the drawn map preview, the eight service tiles and the shop row.
/// (The old free question-and-answer block was removed: questions now go through community posts,
/// and free treatment through the Free Zone in `features/free_zone/`.)

/// H06 - one field over the shop catalogue. Services and the doctor directory are reached through
/// the tiles below it, because the directory has no text search of its own to call.
class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({required this.controller, super.key});

  final AppController controller;

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  final _field = TextEditingController();
  Timer? _debounce;
  ShopCart? _cart;
  ShopSession? _session;
  ShopLoad<ShopSearchResult>? _result;

  AppLanguage get language => widget.controller.language;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    _openShop();
  }

  /// The page can push a product, and a product page expects a shop session around it.
  Future<void> _openShop() async {
    final preferences = await SharedPreferences.getInstance();
    final cart = ShopCart(preferences);
    await cart.load();
    if (!mounted) return;
    setState(() {
      _cart = cart;
      _session = ShopSession(
        source: ShopApi(widget.controller.authApi),
        app: widget.controller,
        cart: cart,
      );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    _result?.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _result?.dispose();
        _result = null;
      });
      return;
    }
    // The catalogue is searched once the typing pauses, not on every letter.
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final source = ShopApi(widget.controller.authApi);
      final load = ShopLoad(() => source.search(query));
      setState(() {
        _result?.dispose();
        _result = load;
      });
      load.run();
    });
  }

  Future<void> _openProduct(ShopItem item) async {
    final session = _session;
    if (session == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScope(
          session: session,
          child: ShopProductPage(kind: item.kind, id: item.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = ShopText(language != AppLanguage.english);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _field,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: text(
                'ডাক্তার, সেবা বা পণ্য খুঁজুন',
                'Search doctors, services or products',
              ),
              prefixIcon: const Icon(Icons.search),
              filled: true,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
            ),
          ),
        ),
      ),
      body: Builder(
        builder: (context) {
          final load = _result;
          if (_cart == null || _session == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (load == null) {
            return _SearchHint(
              title: text('কী খুঁজছেন?', 'What are you looking for?'),
              body: text(
                'ওষুধ, খাদ্য বা সরঞ্জামের নাম লিখুন।',
                'Type the name of a medicine, a feed or a tool.',
              ),
            );
          }
          return ShopLoadView<ShopSearchResult>(
            load: load,
            text: text,
            onRefresh: load.run,
            builder: (context, result) {
              if (result.products.isEmpty && result.departments.isEmpty) {
                return _SearchHint(
                  title: text('কিছু পাওয়া যায়নি', 'Nothing found'),
                  body: text('অন্য নামে খুঁজে দেখুন।', 'Try another name.'),
                );
              }
              final departments = result.departments;
              return ListView(
                children: [
                  if (departments.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        text('বিভাগ', 'Departments'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: departments.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final department = departments[index];
                          return ActionChip(
                            label: Text(
                              text(department.nameBn, department.nameEn),
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ShopScope(
                                  session: _session!,
                                  child: ShopListPage(
                                    query: ShopListQuery(
                                      department: department.key,
                                      title: text(
                                        department.nameBn,
                                        department.nameEn,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (result.products.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        text('দোকানের পণ্য', 'Shop products'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  for (final item in result.products)
                    ShopProductRow(
                      photo: item.photo,
                      title: item.name,
                      pack: item.pack,
                      priceBdt: item.priceBdt,
                      text: text,
                      subtitle: item.brand,
                      onTap: () => _openProduct(item),
                    ),
                  const SizedBox(height: 24),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SearchHint extends StatelessWidget {
  const _SearchHint({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The search pill under the header. It only opens H06; the field there does the typing.
class HomeSearchPill extends StatelessWidget {
  const HomeSearchPill({required this.hint, required this.onTap, super.key});

  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      label: hint,
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(Icons.search, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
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

/// The design's four tile colours: green, gold, blue and warm, each with its own ink.
class HomeTone {
  const HomeTone(this.background, this.foreground, this.soft, this.iconColor);

  /// Card behind the tile.
  final Color background;

  /// Ink on that card (title/subtitle text) — may be white when the card
  /// itself is a dark, saturated colour (e.g. green), which is unreadable
  /// for the icon drawn on the tile's own white icon box.
  final Color foreground;

  /// A pale wash of the same family, for icon boxes and small labels.
  final Color soft;

  /// Ink for the icon inside the tile's white icon box. Distinct from
  /// [foreground] because a tone like green uses a dark card with white
  /// text, where the icon still needs a dark colour to stay visible on
  /// its white box.
  final Color iconColor;

  static const green = HomeTone(
    Color(0xFF087F5B),
    Color(0xFFFFFFFF),
    Color(0xFFDDEFE6),
    Color(0xFF087F5B),
  );
  static const gold = HomeTone(
    Color(0xFFFBF0CF),
    Color(0xFF5C4300),
    Color(0xFFFBF0CF),
    Color(0xFF5C4300),
  );
  static const blue = HomeTone(
    Color(0xFFE6EEF8),
    Color(0xFF163A69),
    Color(0xFFE6EEF8),
    Color(0xFF163A69),
  );
  static const warm = HomeTone(
    Color(0xFFF5E9E0),
    Color(0xFF6E3415),
    Color(0xFFF5E9E0),
    Color(0xFF6E3415),
  );
}

/// B2 - one of the four "কাকে দরকার?" tiles: coloured card, white icon box, name, what it covers.
class HomeNeedTile extends StatelessWidget {
  const HomeNeedTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final HomeTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: Material(
        color: tone.background,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 138),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 28, color: tone.iconColor),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontSize: 17,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: tone.foreground,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          fontSize: 14,
                          height: 1.4,
                          color: tone.foreground,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A section heading with the design's small "see all" action beside it.
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(
    this.title, {
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A 42 dp rounded icon box, the start of every row on the design's home.
class HomeIconBox extends StatelessWidget {
  const HomeIconBox({
    required this.icon,
    required this.background,
    required this.foreground,
    this.size = 42,
    super.key,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size >= 48 ? 14 : 12),
    ),
    child: Icon(icon, size: size >= 48 ? 28 : 22, color: foreground),
  );
}

/// One white row: icon, a title, a second line, and either a word or a chevron on the end.
/// Today's tasks, what is running and the help row are all this row.
class HomeRowTile extends StatelessWidget {
  const HomeRowTile({
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    this.subtitle,
    this.trailingLabel,
    this.onTap,
    this.chevron = false,
    super.key,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final String? subtitle;
  final String? trailingLabel;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            HomeIconBox(
              icon: icon,
              background: iconBackground,
              foreground: iconForeground,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailingLabel != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  trailingLabel!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              )
            else if (chevron)
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// The white card the home's rows sit in.
class HomeCard extends StatelessWidget {
  const HomeCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.divider = false,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Draws the thin line the design puts between rows.
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A stand-alone white row card: the help row, and the "in progress" items.
class HomeActionCard extends StatelessWidget {
  const HomeActionCard({
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    this.subtitle,
    this.trailingLabel,
    this.arrow = false,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final String? subtitle;
  final String? trailingLabel;
  final bool arrow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return HomeCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              HomeIconBox(
                icon: icon,
                background: iconBackground,
                foreground: iconForeground,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailingLabel != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    trailingLabel!,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                )
              else if (arrow)
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// B6 - the small map above the nearby cards. It is drawn, not fetched: the home never waits on
/// map tiles to show where the customer is, and the full map is one tap away.
class HomeMapPreview extends StatelessWidget {
  const HomeMapPreview({
    required this.semanticLabel,
    required this.onTap,
    this.pins = 0,
    super.key,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final int pins;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 150,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _HomeMapPainter(pins: pins)),
            ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: onTap),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HomeMapPainter extends CustomPainter {
  const _HomeMapPainter({required this.pins});

  final int pins;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE4EDE4),
    );
    final block = Paint()..color = const Color(0xFFCFE0CC);
    for (final rect in [
      Rect.fromLTWH(width * 0.05, height * 0.12, width * 0.22, height * 0.3),
      Rect.fromLTWH(width * 0.62, height * 0.08, width * 0.3, height * 0.26),
      Rect.fromLTWH(width * 0.36, height * 0.58, width * 0.2, height * 0.3),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        block,
      );
    }
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-10, height * 0.42),
      Offset(width + 10, height * 0.28),
      road,
    );
    canvas.drawLine(
      Offset(width * 0.34, -10),
      Offset(width * 0.42, height + 10),
      road,
    );
    canvas.drawLine(
      Offset(width * 0.74, -10),
      Offset(width * 0.78, height + 10),
      road,
    );
    final here = Offset(width * 0.5, height * 0.47);
    canvas.drawCircle(here, 30, Paint()..color = const Color(0x29087F5B));
    canvas.drawCircle(here, 9, Paint()..color = const Color(0xFF087F5B));
    canvas.drawCircle(
      here,
      9,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    const spots = [Offset(0.26, 0.34), Offset(0.68, 0.3), Offset(0.6, 0.72)];
    for (var index = 0; index < pins && index < spots.length; index++) {
      _pin(canvas, Offset(width * spots[index].dx, height * spots[index].dy));
    }
  }

  void _pin(Canvas canvas, Offset at) {
    final path = Path()
      ..moveTo(at.dx, at.dy)
      ..cubicTo(
        at.dx - 6,
        at.dy - 8,
        at.dx - 16,
        at.dy - 14,
        at.dx - 16,
        at.dy - 26,
      )
      ..arcToPoint(
        Offset(at.dx + 16, at.dy - 26),
        radius: const Radius.circular(16),
      )
      ..cubicTo(at.dx + 16, at.dy - 14, at.dx + 6, at.dy - 8, at.dx, at.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF087F5B));
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_HomeMapPainter oldDelegate) => oldDelegate.pins != pins;
}

/// One of the eight "সব সেবা" tiles: a soft rounded icon and a two-line name.
class HomeServiceTile extends StatelessWidget {
  const HomeServiceTile({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, size: 28, color: foreground),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// B7 - the design's eight tiles, four to a row. Not a grid view: eight cells inside a scrolling
/// column, so nothing is shrunk to fit.
class HomeServiceGrid extends StatelessWidget {
  const HomeServiceGrid({required this.tiles, super.key});

  final List<HomeServiceTile> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var start = 0; start < tiles.length; start += 4)
        Padding(
          padding: EdgeInsets.only(top: start == 0 ? 6 : 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = start; index < start + 4; index++)
                Expanded(
                  child: index < tiles.length
                      ? tiles[index]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
    ],
  );
}

/// B8 - the shop on the home: the departments the shop itself lists, then the product cards that
/// the shop front uses, in one side-scrolling row, with the department chips under it.
class HomeShopRow extends StatefulWidget {
  const HomeShopRow({
    required this.controller,
    required this.session,
    required this.onOpenShop,
    super.key,
  });

  final AppController controller;
  final ShopSession session;
  final VoidCallback onOpenShop;

  @override
  State<HomeShopRow> createState() => _HomeShopRowState();
}

class _HomeShopRowState extends State<HomeShopRow> {
  late Future<ShopHome> _home = ShopApi(widget.controller.authApi).home();

  @override
  void didUpdateWidget(covariant HomeShopRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _home = ShopApi(widget.controller.authApi).home();
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.controller.language;
    final text = ShopText(language != AppLanguage.english);
    final bengali = language != AppLanguage.english;
    return FutureBuilder<ShopHome>(
      future: _home,
      builder: (context, snapshot) {
        final home = snapshot.data;
        if (home == null) return const SizedBox.shrink();
        final departments = home.departments.take(3).toList();
        final products = [for (final shelf in home.shelves) ...shelf.rows]
            .take(6)
            .toList();
        if (departments.isEmpty && products.isEmpty) {
          return const SizedBox.shrink();
        }
        final width = MediaQuery.sizeOf(context).width;
        final cardWidth = ((width.isFinite ? width : 360) - 32 - 12) / 2;
        final rowHeight = shopCardRowHeight(context, cardWidth);
        return ShopScope(
          session: widget.session,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeSectionTitle(
                text('দোকান থেকে', 'From the shop'),
                actionLabel: text('দোকানে যান', 'Open the shop'),
                onAction: widget.onOpenShop,
              ),
              SizedBox(
                height: rowHeight,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: departments.length + products.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    if (index < departments.length) {
                      final department = departments[index];
                      final name = department.name(bengali);
                      return SizedBox(
                        width: cardWidth,
                        child: ShopDepartmentCard(
                          department: department,
                          text: text,
                          nameHeight: rowHeight - cardWidth < 46
                              ? 46
                              : rowHeight - cardWidth,
                          onTap: () => ShopNav.departmentList(
                            context,
                            department.key,
                            name,
                          ),
                        ),
                      );
                    }
                    final item = products[index - departments.length];
                    return SizedBox(
                      width: cardWidth,
                      child: ShopNav.productCard(context, item),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final department in home.departments.take(6))
                    _ShopChip(
                      label: department.name(bengali),
                      onTap: () => ShopNav.departmentList(
                        context,
                        department.key,
                        department.name(bengali),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShopChip extends StatelessWidget {
  const _ShopChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
