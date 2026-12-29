import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// The prescriptions a doctor issued, so the customer can choose which one to buy from. With one
/// prescription it opens straight away.
class ShopPrescriptionsListPage extends StatefulWidget {
  const ShopPrescriptionsListPage({super.key});

  @override
  State<ShopPrescriptionsListPage> createState() =>
      _ShopPrescriptionsListPageState();
}

class _ShopPrescriptionsListPageState extends State<ShopPrescriptionsListPage> {
  ShopLoad<List<ShopPrescription>>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(() async {
      final rows = await ShopScope.of(context).source.prescriptions();
      if (rows.length == 1 && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ShopNav.prescription(context, rows.first.id);
        });
      }
      return rows;
    })..run();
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
      appBar: AppBar(title: Text(text('প্রেসক্রিপশন', 'Prescriptions'))),
      body: ShopLoadView<List<ShopPrescription>>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, rows) {
          if (rows.isEmpty) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.description_outlined,
                title: text('কোনো প্রেসক্রিপশন নেই', 'No prescription yet'),
                body: text(
                  'ডাক্তার প্রেসক্রিপশন দিলে এখানে দেখা যাবে।',
                  'An issued prescription appears here.',
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(ShopSpace.gutter),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: ShopSpace.md),
            itemBuilder: (context, index) {
              final row = rows[index];
              final buyable = row.medicines.where((m) => m.buyable).length;
              return Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(ShopSpace.md),
                  title: Text(
                    row.serial == null
                        ? text('প্রেসক্রিপশন', 'Prescription')
                        : text(
                            'সিরিয়াল ${shopNumber(row.serial)}',
                            'Serial ${row.serial}',
                          ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (row.doctorName != null) Text(row.doctorName!),
                      Text(
                        text(
                          '${shopNumber(buyable)}টি ওষুধ পাওয়া গেছে'
                              '${row.unmatchedCount > 0 ? ', ${shopNumber(row.unmatchedCount)}টি পাওয়া যায়নি' : ''}',
                          '$buyable medicines available'
                              '${row.unmatchedCount > 0 ? ', $row.unmatchedCount not found' : ''}',
                        ),
                      ),
                      if (row.submittedAt != null)
                        Text(
                          shopDate(row.submittedAt, bengali: text.bengali),
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => ShopNav.prescription(context, row.id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// S11 — the medicines of one prescription: tick what to buy, set the quantity, put them all in the
/// cart. A medicine that is not in the catalogue says so and offers no substitute.
class ShopPrescriptionPage extends StatefulWidget {
  const ShopPrescriptionPage({required this.prescriptionId, super.key});

  final String prescriptionId;

  @override
  State<ShopPrescriptionPage> createState() => _ShopPrescriptionPageState();
}

class _ShopPrescriptionPageState extends State<ShopPrescriptionPage> {
  ShopLoad<ShopPrescription>? _load;
  final Set<String> _ticked = {};
  final Map<String, int> _quantities = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(() async {
      final rows = await ShopScope.of(context).source.prescriptions();
      for (final row in rows) {
        if (row.id == widget.prescriptionId) {
          _ticked
            ..clear()
            ..addAll(
              row.medicines.where((m) => m.buyable).map((m) => m.variantId!),
            );
          for (final medicine in row.medicines) {
            final key = medicine.variantId;
            if (key != null) _quantities.putIfAbsent(key, () => 1);
          }
          return row;
        }
      }
      // A prescription that is not in the list is a real answer, not a crash: the customer may
      // have opened it from a notification after it was withdrawn.
      throw const ApiException(
        'প্রেসক্রিপশনটি পাওয়া যায়নি।',
        statusCode: 404,
        code: 'PRESCRIPTION_NOT_FOUND',
      );
    })..run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  Future<void> _addTicked(ShopPrescription prescription) async {
    final session = ShopScope.read(context);
    final text = session.text;
    final chosen = prescription.medicines
        .where((m) => m.variantId != null && _ticked.contains(m.variantId))
        .toList(growable: false);
    if (chosen.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text('অন্তত একটি ওষুধ বেছে নিন।', 'Choose at least one medicine.'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    for (final medicine in chosen) {
      await session.cart.put(
        kind: 'MEDICINE',
        variantId: medicine.variantId!,
        quantity: _quantities[medicine.variantId] ?? 1,
        name: medicine.name,
        pack: medicine.pack,
        photo: medicine.photo,
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            text(
              '${shopNumber(chosen.length)}টি ওষুধ কার্টে যোগ হয়েছে।',
              '${chosen.length} medicines added to the cart.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: text('ঝুড়ি দেখুন', 'View cart'),
            onPressed: () => ShopNav.cart(context),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final theme = Theme.of(context);
    final load = _load!;
    return AnimatedBuilder(
      animation: load,
      builder: (context, _) {
        final prescription = load.value;
        return Scaffold(
          appBar: AppBar(
            title: Text(text('প্রেসক্রিপশনের ওষুধ', 'Prescribed medicines')),
            actions: [const ShopCartAction()],
          ),
          body: prescription == null
              ? (load.showsSkeleton
                    ? ShopSkeletonPage(text: text)
                    : ShopErrorView(
                        message: text.bengali
                            ? (load.failure?.bn ??
                                  'প্রেসক্রিপশনটি পাওয়া যায়নি।')
                            : (load.failure?.en ??
                                  'The prescription was not found.'),
                        onRetry: load.run,
                        retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
                      ))
              : ListView(
                  padding: const EdgeInsets.all(ShopSpace.gutter),
                  children: [
                    if (prescription.doctorName != null)
                      Text(
                        prescription.doctorName!,
                        style: theme.textTheme.titleSmall,
                      ),
                    if (prescription.submittedAt != null)
                      Text(
                        shopDate(
                          prescription.submittedAt,
                          bengali: text.bengali,
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: ShopSpace.md),
                    for (final medicine in prescription.medicines)
                      _MedicineRow(
                        medicine: medicine,
                        text: text,
                        ticked:
                            medicine.variantId != null &&
                            _ticked.contains(medicine.variantId),
                        quantity: _quantities[medicine.variantId ?? ''] ?? 1,
                        onTick: (on) => setState(() {
                          final key = medicine.variantId;
                          if (key == null) return;
                          if (on) {
                            _ticked.add(key);
                          } else {
                            _ticked.remove(key);
                          }
                        }),
                        onQuantity: (value) => setState(() {
                          final key = medicine.variantId;
                          if (key == null) return;
                          _quantities[key] = value;
                        }),
                        onOpen: medicine.catalogId == null
                            ? null
                            : () => ShopNav.product(
                                context,
                                'MEDICINE',
                                medicine.catalogId!,
                              ),
                      ),
                    if (prescription.medicines.any((m) => !m.buyable))
                      Padding(
                        padding: const EdgeInsets.only(top: ShopSpace.md),
                        child: Text(
                          text(
                            'ডাক্তারের লেখা কিছু ওষুধ আমাদের তালিকায় নেই। '
                                'সেগুলোর বদলে অন্য কিছু দেওয়া হয় না।',
                            'Some prescribed medicines are not in our list. '
                                'We do not substitute them.',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
          bottomNavigationBar: prescription == null
              ? null
              : ShopBottomBar(
                  text: text,
                  children: [
                    Expanded(
                      child: ShopPrimaryButton(
                        label: text('ঝুড়িতে নিন', 'Add to cart'),
                        icon: Icons.add_shopping_cart,
                        onPressed: () => _addTicked(prescription),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _MedicineRow extends StatelessWidget {
  const _MedicineRow({
    required this.medicine,
    required this.text,
    required this.ticked,
    required this.quantity,
    required this.onTick,
    required this.onQuantity,
    required this.onOpen,
  });

  final ShopPrescriptionMedicine medicine;
  final ShopText text;
  final bool ticked;
  final int quantity;
  final ValueChanged<bool> onTick;
  final ValueChanged<int> onQuantity;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ShopSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: ticked,
            onChanged: medicine.buyable ? (on) => onTick(on ?? false) : null,
          ),
          ShopPhoto(photo: medicine.photo, size: 56),
          const SizedBox(width: ShopSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onOpen,
                  child: Text(medicine.name, style: theme.textTheme.bodyMedium),
                ),
                if (medicine.dose != null || medicine.frequency != null)
                  Text(
                    [
                      if (medicine.dose != null) medicine.dose!,
                      if (medicine.frequency != null) medicine.frequency!,
                      if (medicine.durationDays != null)
                        text(
                          '${shopNumber(medicine.durationDays)} দিন',
                          '${medicine.durationDays} days',
                        ),
                    ].join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: ShopSpace.xs),
                if (!medicine.buyable)
                  Text(
                    medicine.priceBdt == null
                        ? text('আমাদের তালিকায় নেই', 'Not in our list')
                        : shopStockText(medicine.stock, text),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                    ),
                  )
                else
                  Row(
                    children: [
                      ShopPriceTag(priceBdt: medicine.priceBdt!, text: text),
                      const SizedBox(width: ShopSpace.sm),
                      ShopQuantityStepper(
                        quantity: quantity,
                        onChanged: onQuantity,
                        max: 20,
                        text: text,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
