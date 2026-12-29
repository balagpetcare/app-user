import 'package:material_ui/material_ui.dart';

import '../models/shop_models.dart';
import '../shop_words.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// S02 — every department on a left rail, its sub-departments on the right. The rail keeps its
/// position while the right side changes.
class ShopDepartmentsPage extends StatefulWidget {
  const ShopDepartmentsPage({super.key});

  @override
  State<ShopDepartmentsPage> createState() => _ShopDepartmentsPageState();
}

class _ShopDepartmentsPageState extends State<ShopDepartmentsPage> {
  ShopLoad<List<ShopDepartment>>? _load;
  String? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(ShopScope.of(context).source.departments)..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(
        title: Text(text('সব বিভাগ', 'All departments')),
        actions: const [ShopCartAction()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.sm,
              ShopSpace.gutter,
              ShopSpace.sm,
            ),
            child: ShopSearchField(
              text: text,
              onTap: () => ShopNav.search(context),
            ),
          ),
          Expanded(
            child: ShopLoadView<List<ShopDepartment>>(
              load: load,
              text: text,
              onRefresh: load.run,
              builder: (context, departments) {
                if (departments.isEmpty) {
                  return Center(
                    child: ShopEmptyState(
                      title: text('এখন কোনো বিভাগ নেই', 'No departments yet'),
                    ),
                  );
                }
                final chosen = departments.firstWhere(
                  (row) => row.key == _selected,
                  orElse: () => departments.first,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 132,
                      child: Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        child: ListView.builder(
                          padding: EdgeInsets.zero,
                          itemCount: departments.length,
                          itemBuilder: (context, index) {
                            final department = departments[index];
                            return _RailTile(
                              label: department.name(text.bengali),
                              selected: department.key == chosen.key,
                              onTap: () =>
                                  setState(() => _selected = department.key),
                            );
                          },
                        ),
                      ),
                    ),
                    Expanded(child: _subList(context, chosen, text)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _subList(
    BuildContext context,
    ShopDepartment department,
    ShopText text,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ShopSpace.gutter,
        ShopSpace.md,
        ShopSpace.gutter,
        ShopSpace.xl,
      ),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
          child: Container(
            height: 132,
            width: double.infinity,
            color: scheme.surfaceContainerLow,
            alignment: Alignment.center,
            child: Image.asset(
              department.asset,
              height: 104,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => Icon(
                Icons.category_outlined,
                size: 44,
                color: scheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: ShopSpace.md),
        Text(
          department.name(text.bengali),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: ShopSpace.sm),
        for (final sub in department.subs) ...[
          InkWell(
            onTap: () => ShopNav.departmentList(
              context,
              department.key,
              sub.name(text.bengali),
              sub: sub.key,
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: ShopSpace.target),
              padding: const EdgeInsets.symmetric(vertical: ShopSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      sub.name(text.bengali),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: ShopSpace.sm),
                  Text(
                    shopNumber(sub.count, bengali: text.bengali),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
        ],
        const SizedBox(height: ShopSpace.lg),
        SizedBox(
          height: ShopSpace.mainButton,
          child: OutlinedButton(
            onPressed: () => ShopNav.departmentList(
              context,
              department.key,
              department.name(text.bengali),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: scheme.primary, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShopSpace.controlRadius),
              ),
            ),
            child: Text(
              text('এই বিভাগের সব পণ্য', 'Every product in this department'),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RailTile extends StatelessWidget {
  const _RailTile({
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
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ShopSpace.target + 8),
          padding: const EdgeInsets.symmetric(
            horizontal: ShopSpace.md,
            vertical: ShopSpace.sm,
          ),
          decoration: BoxDecoration(
            color: selected ? scheme.surface : Colors.transparent,
            border: Border(
              left: BorderSide(
                width: 3,
                color: selected ? scheme.primary : Colors.transparent,
              ),
            ),
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// S03 — one animal. The same department tiles, limited to what that animal actually has.
class ShopAnimalPage extends StatefulWidget {
  const ShopAnimalPage({required this.animal, super.key});

  final String animal;

  @override
  State<ShopAnimalPage> createState() => _ShopAnimalPageState();
}

class _ShopAnimalPageState extends State<ShopAnimalPage> {
  ShopLoad<List<ShopDepartment>>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = ShopScope.of(context);
    // The server counts each department for this animal, so the tiles cannot promise a product the
    // list then refuses to show.
    _load ??= ShopLoad(() => session.source.departments(animal: widget.animal))
      ..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final load = _load!;
    return Scaffold(
      appBar: AppBar(
        title: Text(shopAnimalShopTitle(widget.animal, text.bengali)),
      ),
      body: ShopLoadView<List<ShopDepartment>>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, departments) {
          if (departments.isEmpty) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.pets_outlined,
                title: text(
                  'এই প্রাণীর জন্য এখন কোনো পণ্য নেই',
                  'Nothing for this animal yet',
                ),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(ShopSpace.gutter),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: ShopSpace.md,
              crossAxisSpacing: ShopSpace.md,
              mainAxisExtent: 150,
            ),
            itemCount: departments.length,
            itemBuilder: (context, index) {
              final department = departments[index];
              return ShopDepartmentCard(
                department: department,
                text: text,
                onTap: () => ShopNav.departmentList(
                  context,
                  department.key,
                  department.name(text.bengali),
                  animal: widget.animal,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
