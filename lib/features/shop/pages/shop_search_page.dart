import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_ui.dart';
import 'shop_list_page.dart';
import 'shop_nav.dart';

/// S04 — matching departments, matching products and the searches kept on this phone. The field is
/// the same look as [ShopSearchField] (C1): white, a 1.5 dp primary border, 14 dp radius, 50 dp
/// high, the primary search icon and a hint that reads against the surface.
class ShopSearchPage extends StatefulWidget {
  const ShopSearchPage({this.initial = '', super.key});

  final String initial;

  @override
  State<ShopSearchPage> createState() => _ShopSearchPageState();
}

class _ShopSearchPageState extends State<ShopSearchPage> {
  late final TextEditingController _field = TextEditingController(
    text: widget.initial,
  );
  final FocusNode _focus = FocusNode();
  Timer? _debounce;
  ShopLoad<ShopSearchResult>? _result;
  List<String> _recent = const [];
  String _term = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_result != null) return;
    _result = ShopLoad(() => ShopScope.of(context).source.search(_term));
    _loadRecent();
    _focus.requestFocus();
    if (widget.initial.trim().length >= 2) {
      _term = widget.initial.trim();
      _result!.run();
    }
  }

  Future<void> _loadRecent() async {
    try {
      final rows = await ShopScope.read(context).source.recentSearches();
      if (mounted) setState(() => _recent = rows);
    } catch (_) {
      // Recent searches are a convenience; a failed read leaves the list empty.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    _focus.dispose();
    _result?.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final term = value.trim();
    setState(() => _term = term);
    // Below two letters the build shows the recent list and no request runs. The loader is never
    // swapped out here: a replacement with a fixed body would still be the one the debounce fires,
    // and every later search would return that empty body instead of the server's answer.
    if (term.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 350), () => _result!.run());
  }

  Future<void> _submit(String term) async {
    final value = term.trim();
    if (value.length < 2) return;
    _field.text = value;
    setState(() => _term = value);
    await _result!.run();
    await _loadRecent();
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _result!;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: ShopSpace.sm),
          child: _fieldBox(context, text),
        ),
        actions: const [ShopCartAction()],
      ),
      body: _term.length < 2
          ? _recentView(context, text)
          : AnimatedBuilder(
              animation: load,
              builder: (context, _) {
                if (load.showsSkeleton) {
                  return const Padding(
                    padding: EdgeInsets.all(ShopSpace.gutter),
                    child: Column(
                      children: [
                        ShopSkeleton(height: 18, width: 140),
                        SizedBox(height: ShopSpace.md),
                        ShopSkeleton(height: 72),
                        SizedBox(height: ShopSpace.md),
                        ShopSkeleton(height: 72),
                      ],
                    ),
                  );
                }
                final value = load.value;
                final failure = load.failure;
                if (value == null) {
                  if (failure == null) return const SizedBox.shrink();
                  return ShopErrorView(
                    message: text.bengali ? failure.bn : failure.en,
                    offline: failure.recovery == ShopRecovery.offline,
                    onRetry: load.run,
                    retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
                  );
                }
                return _results(context, text, value);
              },
            ),
    );
  }

  /// C1: the same box as [ShopSearchField], with the field itself inside it.
  Widget _fieldBox(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      height: ShopSpace.searchHeight,
      padding: const EdgeInsets.symmetric(horizontal: ShopSpace.md),
      decoration: BoxDecoration(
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
            child: TextField(
              controller: _field,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              maxLines: 1,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: text(
                  'ওষুধ, খাদ্য বা পণ্যের নাম',
                  'Medicine, feed or product',
                ),
                hintStyle: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              onChanged: _onChanged,
              onSubmitted: _submit,
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentView(BuildContext context, ShopText text) {
    final theme = Theme.of(context);
    if (_recent.isEmpty) {
      return Center(
        child: ShopEmptyState(
          icon: Icons.search,
          title: text('কী খুঁজছেন?', 'What are you looking for?'),
          body: text('অন্তত দুই অক্ষর লিখুন।', 'Type at least two letters.'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(ShopSpace.gutter),
      children: [
        Text(
          text('আগে খোঁজা', 'Recent searches'),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: ShopSpace.sm),
        for (final term in _recent)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: Text(term),
            onTap: () => _submit(term),
            trailing: IconButton(
              tooltip: text('সরান', 'Remove'),
              icon: const Icon(Icons.close, size: 18),
              onPressed: () async {
                setState(
                  () => _recent = _recent.where((row) => row != term).toList(),
                );
                try {
                  await ShopScope.read(context).source.forgetSearch(term);
                } catch (_) {
                  // The row is gone on this phone either way; the server copy can wait.
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _results(
    BuildContext context,
    ShopText text,
    ShopSearchResult result,
  ) {
    if (result.departments.isEmpty && result.products.isEmpty) {
      return Center(
        child: ShopEmptyState(
          icon: Icons.search_off,
          title: text('“$_term” কিছু পাওয়া যায়নি', 'Nothing for “$_term”'),
          body: text(
            'অন্য নামে খুঁজুন, অথবা বানান দেখে নিন।',
            'Try another name, or check the spelling.',
          ),
        ),
      );
    }
    return CustomScrollView(
      slivers: [
        if (result.departments.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: ShopSectionHeader(title: text('বিভাগ', 'Departments')),
          ),
          SliverList.builder(
            itemCount: result.departments.length,
            itemBuilder: (context, index) {
              final department = result.departments[index];
              return ListTile(
                leading: SizedBox(
                  width: 40,
                  height: 40,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      department.asset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.category_outlined),
                    ),
                  ),
                ),
                title: Text(department.name(text.bengali)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => ShopNav.departmentList(
                  context,
                  department.key,
                  department.name(text.bengali),
                ),
              );
            },
          ),
        ],
        if (result.products.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: ShopSectionHeader(title: text('পণ্য', 'Products')),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ShopSpace.gutter),
            sliver: SliverGrid(
              gridDelegate: shopTwoColumnGrid(context),
              delegate: SliverChildBuilderDelegate(
                (context, index) =>
                    ShopNav.productCard(context, result.products[index]),
                childCount: result.products.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(ShopSpace.lg),
              child: Center(
                child: TextButton(
                  onPressed: () => ShopNav.list(
                    context,
                    query: ShopListQuery(query: _term, title: _term),
                  ),
                  child: Text(text('সব ফলাফল দেখুন', 'See all results')),
                ),
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: ShopSpace.xl)),
      ],
    );
  }
}
