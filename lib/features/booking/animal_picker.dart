part of '../../main.dart';

/// Opens the picker with the right shape for the number of animals, and runs
/// the add-animal flow when the operator picks its card.
///
/// Returns the chosen animal, or null when the picker was dismissed.
Future<BookingAnimal?> showBookingAnimalPicker(
  BuildContext context, {
  required AuthApi api,
  required AppLanguage language,
  required List<BookingAnimal> animals,
  required List<BookingSpecies> species,
  required BookingAnimal? selected,
  List<String> recentIds = const [],
}) {
  final full = animals.length > BookingMetrics.sheetAnimalLimit;
  final body = full
      ? AnimalPickerScreen(
          api: api,
          language: language,
          animals: animals,
          species: species,
          selected: selected,
          recentIds: recentIds,
        )
      : AnimalPickerSheet(
          api: api,
          language: language,
          animals: animals,
          species: species,
          selected: selected,
          recentIds: recentIds,
        );
  if (full) {
    return Navigator.of(context).push<BookingAnimal>(
      MaterialPageRoute<BookingAnimal>(builder: (_) => body),
    );
  }
  return showModalBottomSheet<BookingAnimal>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C0F1A18),
    useSafeArea: false,
    builder: (_) => body,
  );
}

/// Screen 2 — the sheet for eight animals or fewer.
class AnimalPickerSheet extends StatelessWidget {
  const AnimalPickerSheet({
    required this.api,
    required this.language,
    required this.animals,
    required this.species,
    required this.selected,
    this.recentIds = const [],
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final List<BookingAnimal> animals;
  final List<BookingSpecies> species;
  final BookingAnimal? selected;
  final List<String> recentIds;

  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final height = media.size.height * BookingMetrics.sheetHeightFactor;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(TelemedTokens.radiusSheet),
          ),
        ),
        child: Column(
          children: [
            const _BookingSheetHandle(),
            SizedBox(
              height: TelemedTokens.touchTarget,
              child: Row(
                children: [
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('কোন প্রাণীর জন্য?', 'Which animal?'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookingType.headerTitle(context),
                        ),
                        Text(
                          t(
                            '${_numLabel(animals.length, false)}টি প্রাণী নিবন্ধিত',
                            '${animals.length} registered',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookingType.meta(context)
                              .copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    tooltip: t('বন্ধ করুন', 'Close'),
                    icon: Icon(Icons.close, size: 22, color: scheme.onSurface),
                  ),
                  const SizedBox(width: TelemedTokens.spaceSM),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 560 ? 3 : 2;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _BookingGrid(
                          columns: columns,
                          children: [
                            for (final animal in animals)
                              _SheetAnimalCard(
                                api: api,
                                language: language,
                                animal: animal,
                                selected:
                                    animal.id != null &&
                                    animal.id == selected?.id,
                                onTap: () => Navigator.of(context).pop(animal),
                              ),
                            _AddAnimalCard(
                              label: t(
                                'নতুন প্রাণী যোগ করুন',
                                'Add a new animal',
                              ),
                              onTap: () => _addAndClose(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            BookingFooter(
              padding: BookingMetrics.sheetFooterPadding,
              child: BookingPrimaryAction(
                label: selected == null
                    ? t('প্রাণী নির্বাচন করুন', 'Select an animal')
                    : t(
                        '${selected!.hasName ? selected!.name! : selected!.speciesLabel(language)} নির্বাচন করুন',
                        'Select ${selected!.hasName ? selected!.name! : selected!.speciesLabel(language)}',
                      ),
                onPressed: selected == null
                    ? null
                    : () => Navigator.of(context).pop(selected),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addAndClose(BuildContext context) async {
    final created = await openBookingAddAnimal(
      context,
      api: api,
      language: language,
    );
    if (created != null && context.mounted) {
      Navigator.of(context).pop(created);
    }
  }
}

/// The drag handle above the sheet title.
class _BookingSheetHandle extends StatelessWidget {
  const _BookingSheetHandle();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
    child: Column(
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outline,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 12),
      ],
    ),
  );
}

/// Even-column grid that keeps the artboard's aspect behaviour without
/// pulling in a third-party layout package.
class _BookingGrid extends StatelessWidget {
  const _BookingGrid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;
  static const double spacing = 12;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final child in children)
            SizedBox(width: width.isFinite ? width : 0, child: child),
        ],
      );
    },
  );
}

/// One 4:3 photo card of the sheet.
class _SheetAnimalCard extends StatelessWidget {
  const _SheetAnimalCard({
    required this.api,
    required this.language,
    required this.animal,
    required this.selected,
    required this.onTap,
  });

  final AuthApi api;
  final AppLanguage language;
  final BookingAnimal animal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TelemedTokens.radiusCard),
          child: Container(
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : scheme.surface,
              borderRadius: BorderRadius.circular(TelemedTokens.radiusCard),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(TelemedTokens.spaceSM),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 4 / 3,
                      child: LayoutBuilder(
                        builder: (context, constraints) => BookingAnimalPhoto(
                          api: api,
                          animal: animal,
                          size: constraints.maxWidth,
                          height: constraints.maxHeight,
                          radius: 10,
                        ),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check,
                            size: 16,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TelemedTokens.spaceXS,
                    TelemedTokens.spaceSM,
                    TelemedTokens.spaceXS,
                    TelemedTokens.spaceXS,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        animal.hasName
                            ? animal.name!
                            : animal.speciesLabel(language),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: BookingType.cardTitle(context),
                      ),
                      Text(
                        animal.registered
                            ? animal.metaLine(language, withTag: false)
                            : animal.typeLine(language),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: BookingType.meta(context)
                            .copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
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

/// The dashed "add a new animal" tile shared by the sheet and the full screen.
class _AddAnimalCard extends StatelessWidget {
  const _AddAnimalCard({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  /// Tall enough to sit level with the 4:3 photo card beside it.
  static const double minHeight = 176;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: minHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TelemedTokens.radiusCard),
          child: BookingDashedBox(
            color: scheme.primary,
            child: Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(TelemedTokens.radiusCard),
              ),
              padding: const EdgeInsets.all(TelemedTokens.spaceSM),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 32, color: scheme.primary),
                  const SizedBox(height: TelemedTokens.spaceSM),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: BookingType.option(context)
                        .copyWith(fontSize: 15, color: scheme.primary),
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

/// Screen 3 — the full-screen picker for more than eight animals.
class AnimalPickerScreen extends StatefulWidget {
  const AnimalPickerScreen({
    required this.api,
    required this.language,
    required this.animals,
    required this.species,
    required this.selected,
    this.recentIds = const [],
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final List<BookingAnimal> animals;
  final List<BookingSpecies> species;
  final BookingAnimal? selected;
  final List<String> recentIds;

  @override
  State<AnimalPickerScreen> createState() => _AnimalPickerScreenState();
}

class _AnimalPickerScreenState extends State<AnimalPickerScreen> {
  String query = '';
  String? speciesFilter;
  late BookingAnimal? chosen = widget.selected;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  List<BookingAnimal> get matches => widget.animals
      .where((animal) => bookingAnimalMatches(animal, query))
      .where(
        (animal) =>
            speciesFilter == null || animal.speciesCode == speciesFilter,
      )
      .toList();

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final counts = bookingSpeciesCounts(widget.animals, widget.species);
    final groups = bookingAnimalGroups(
      matches,
      widget.species,
      only: speciesFilter,
    );
    final recent = <BookingAnimal>[
      for (final id in widget.recentIds)
        ...widget.animals.where((animal) => animal.id == id),
    ];
    final showRecent = query.trim().isEmpty && recent.isNotEmpty;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: BookingHeader(
        language: widget.language,
        title: t('প্রাণী নির্বাচন করুন', 'Select an animal'),
        subtitle: t(
          'মোট ${_numLabel(widget.animals.length, false)}টি প্রাণী',
          '${widget.animals.length} animals in total',
        ),
        trailing: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: t('বন্ধ করুন', 'Close'),
          icon: Icon(Icons.close, size: 22, color: scheme.onSurface),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TelemedTokens.spaceLG,
              TelemedTokens.spaceMD,
              TelemedTokens.spaceLG,
              TelemedTokens.spaceSM,
            ),
            child: Column(
              children: [
                BookingSearchField(
                  hint: t(
                    'নাম, ট্যাগ বা জাত দিয়ে খুঁজুন',
                    'Search by name, tag or breed',
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: TelemedTokens.spaceMD),
                SizedBox(
                  height: BookingMetrics.chipHeight,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      BookingFilterChip(
                        label: t(
                          'সব ${_numLabel(widget.animals.length, false)}',
                          'All ${widget.animals.length}',
                        ),
                        selected: speciesFilter == null,
                        onTap: () => setState(() => speciesFilter = null),
                      ),
                      for (final group in bookingAnimalGroups(
                        widget.animals,
                        widget.species,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(
                            left: TelemedTokens.spaceSM,
                          ),
                          child: BookingFilterChip(
                            label: t(
                              '${group.labelBn} ${_numLabel(counts[group.code] ?? 0, false)}',
                              '${group.labelEn.isEmpty ? group.code : group.labelEn} ${counts[group.code] ?? 0}',
                            ),
                            selected: speciesFilter == group.code,
                            onTap: () => setState(
                              () => speciesFilter = speciesFilter == group.code
                                  ? null
                                  : group.code,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? Center(
                    child: Padding(
                      padding: BookingMetrics.pagePadding,
                      child: Text(
                        t(
                          'কোনো প্রাণী পাওয়া যায়নি। অন্য নাম বা জাত দিয়ে খুঁজুন, অথবা নতুন প্রাণী যোগ করুন।',
                          'No animal found. Try another name or breed, or add a new animal.',
                        ),
                        textAlign: TextAlign.center,
                        style: BookingType.body(context)
                            .copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(
                      bottom: TelemedTokens.spaceLG,
                    ),
                    children: [
                      if (showRecent) ...[
                        BookingSectionLabel(
                          t('সম্প্রতি ব্যবহৃত', 'Recently used'),
                        ),
                        for (final animal in recent.take(3))
                          _PickerRow(
                            api: widget.api,
                            language: widget.language,
                            animal: animal,
                            selected:
                                animal.id != null && animal.id == chosen?.id,
                            recent: true,
                            onTap: () => setState(() => chosen = animal),
                          ),
                      ],
                      for (final group in groups) ...[
                        Container(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: scheme.outlineVariant),
                            ),
                          ),
                          margin: const EdgeInsets.only(
                            top: TelemedTokens.spaceXS,
                          ),
                          padding: const EdgeInsets.only(
                            top: TelemedTokens.spaceSM,
                          ),
                          child: BookingSectionLabel(
                            t(
                              '${group.labelBn} (${_numLabel(group.animals.length, false)})',
                              '${group.labelEn.isEmpty ? group.code : group.labelEn} (${group.animals.length})',
                            ),
                            trailing: Text(
                              t('নাম অনুযায়ী', 'By name'),
                              style: BookingType.tiny(context)
                                  .copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ),
                        for (final animal in group.animals)
                          _PickerRow(
                            api: widget.api,
                            language: widget.language,
                            animal: animal,
                            selected:
                                animal.id != null && animal.id == chosen?.id,
                            onTap: () => setState(() => chosen = animal),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: Row(
          children: [
            SizedBox(
              height: BookingMetrics.primaryActionHeight,
              child: OutlinedButton(
                onPressed: () => _addAnimal(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TelemedTokens.spaceLG,
                  ),
                  side: BorderSide(color: scheme.primary),
                  foregroundColor: scheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      TelemedTokens.radiusCard,
                    ),
                  ),
                  textStyle: BookingType.option(context).copyWith(fontSize: 15),
                ),
                child: Text(t('+ নতুন', '+ New')),
              ),
            ),
            const SizedBox(width: TelemedTokens.spaceMD),
            Expanded(
              child: BookingPrimaryAction(
                label: chosen == null
                    ? t('প্রাণী নির্বাচন করুন', 'Select an animal')
                    : t(
                        '${chosen!.hasName ? chosen!.name! : chosen!.speciesLabel(widget.language)} নির্বাচন করুন',
                        'Select ${chosen!.hasName ? chosen!.name! : chosen!.speciesLabel(widget.language)}',
                      ),
                onPressed: chosen == null
                    ? null
                    : () => Navigator.of(context).pop(chosen),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addAnimal(BuildContext context) async {
    final created = await openBookingAddAnimal(
      context,
      api: widget.api,
      language: widget.language,
    );
    if (created != null && context.mounted) {
      Navigator.of(context).pop(created);
    }
  }
}

/// One list row: 48-point thumbnail, name and metadata, selection dot.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.api,
    required this.language,
    required this.animal,
    required this.selected,
    required this.onTap,
    this.recent = false,
  });

  final AuthApi api;
  final AppLanguage language;
  final BookingAnimal animal;
  final bool selected;
  final VoidCallback onTap;
  final bool recent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: recent ? scheme.primaryContainer : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: recent
                ? BoxDecoration(
                    border: Border(
                      left: BorderSide(color: scheme.primary, width: 4),
                    ),
                  )
                : null,
            padding: const EdgeInsets.symmetric(
              horizontal: TelemedTokens.spaceLG,
              vertical: TelemedTokens.spaceLG,
            ),
            child: Row(
              children: [
                BookingAnimalPhoto(
                  api: api,
                  animal: animal,
                  size: BookingMetrics.rowThumb,
                  radius: 10,
                ),
                const SizedBox(width: TelemedTokens.spaceMD),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        animal.hasName
                            ? animal.name!
                            : animal.speciesLabel(language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookingType.cardTitle(context)
                            .copyWith(fontSize: 15),
                      ),
                      Text(
                        // Rows under a species heading already say which
                        // species they are; only the recent block, which
                        // mixes species, repeats it.
                        animal.metaLine(language, withSpecies: recent),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: BookingType.meta(context)
                            .copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: TelemedTokens.spaceSM),
                BookingSelectionDot(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
