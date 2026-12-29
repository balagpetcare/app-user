part of '../../main.dart';

class HaatListPage extends StatefulWidget {
  const HaatListPage({
    required this.scope,
    required this.code,
    required this.title,
    this.produce = false,
    this.extraQuery = const {},
    super.key,
  });
  final HaatScope scope;
  final String code;
  final String title;
  final bool produce;

  /// Narrows a category further, e.g. only straw and grass.
  final Map<String, String> extraQuery;

  @override
  State<HaatListPage> createState() => _HaatListPageState();
}

typedef _HaatRange = ({double? min, double? max});

class _HaatListPageState extends State<HaatListPage>
    with _HaatFeed<HaatListPage> {
  @override
  HaatScope get scope => widget.scope;
  HaatCopy get copy => widget.scope.copy;

  static const _HaatRange _any = (min: null, max: null);

  late String sort = _haatPoint == null ? 'newest' : 'distance';
  late double? distanceKm = _haatPoint == null ? null : 50;
  Map<String, dynamic>? breed;
  _HaatRange years = _any;
  _HaatRange weight = _any;
  _HaatRange price = _any;

  bool get _animals => widget.code == 'CATTLE' || widget.code == 'GOAT';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Map<String, String> feedQuery() {
    Map<String, String> range(String name, _HaatRange r, [double by = 1]) => {
      if (r.min != null) 'min$name': '${(r.min! * by).round()}',
      if (r.max != null) 'max$name': '${(r.max! * by).round()}',
    };
    return {
      'category': widget.code,
      ...widget.extraQuery,
      if (sort != 'newest') 'sort': sort,
      if (_haatPoint != null && distanceKm != null)
        'distanceKm': '${distanceKm!.round()}',
      if (breed != null) 'breed': _haatText(breed!['code']),
      ...range('AgeDays', years, 365),
      ...range('Weight', weight),
      ...range('Price', price),
    };
  }

  void _set(VoidCallback change) {
    setState(change);
    load();
  }

  /// Distance needs the buyer's position; asks for it the first time.
  Future<bool> _needPoint() async =>
      _haatPoint != null || await _haatLocate(context, copy);

  Future<void> _nearest() async {
    if (!await _needPoint() || !mounted) return;
    _set(() => sort = 'distance');
  }

  Future<void> _distance() async {
    if (!await _needPoint() || !mounted) return;
    final picked = await _haatPickDistance(context, copy, distanceKm);
    if (picked != null && mounted) _set(() => distanceKm = picked.km);
  }

  Future<void> _breed() async {
    final picked = await _haatSheet<Map<String, dynamic>>(
      context,
      copy.tr('জাত বেছে নিন', 'Choose a breed'),
      (context) => [
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            HaatChip(
              label: copy.tr('সব জাত', 'All breeds'),
              selected: breed == null,
              onTap: () => Navigator.pop(context, const <String, dynamic>{}),
            ),
            for (final row in breeds)
              HaatChip(
                label: _haatLabel(copy, row),
                selected: breed?['code'] == row['code'],
                onTap: () => Navigator.pop(context, row),
              ),
          ],
        ),
      ],
    );
    if (picked != null && mounted) {
      _set(() => breed = picked.isEmpty ? null : picked);
    }
  }

  Future<void> _range(
    String title,
    String unit,
    _HaatRange current,
    void Function(_HaatRange) apply,
  ) async {
    final picked = await showModalBottomSheet<_HaatRange>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HaatColors.bg(context),
      builder: (_) =>
          _HaatRangeSheet(copy: copy, title: title, unit: unit, value: current),
    );
    if (picked != null && mounted) _set(() => apply(picked));
  }

  String _rangeLabel(String name, _HaatRange r, String unit) {
    if (r.min == null && r.max == null) return name;
    String n(double v) => copy.number(v);
    final text = r.min != null && r.max != null
        ? '${n(r.min!)}–${n(r.max!)}'
        : r.min != null
        ? '${n(r.min!)}+'
        : copy.tr('${n(r.max!)} পর্যন্ত', 'up to ${n(r.max!)}');
    return '$name: $text $unit'.trim();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(title: widget.title, copy: copy),
    body: RefreshIndicator(
      onRefresh: load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) {
            load(more: true);
          }
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _sorting(),
            const SizedBox(height: 10),
            _filters(),
            const SizedBox(height: 10),
            ..._results(context),
          ],
        ),
      ),
    ),
  );

  Widget _sorting() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      HaatChip(
        label: copy.tr('সবচেয়ে কাছে', 'Nearest'),
        selected: sort == 'distance',
        onTap: _nearest,
      ),
      HaatChip(
        label: copy.tr('কম দাম', 'Lowest price'),
        selected: sort == 'price',
        onTap: () => _set(() => sort = 'price'),
      ),
      HaatChip(
        label: copy.tr('নতুন', 'Newest'),
        selected: sort == 'newest',
        onTap: () => _set(() => sort = 'newest'),
      ),
    ],
  );

  Widget _filters() {
    final year = copy.tr('বছর', 'yr');
    final kg = copy.tr('কেজি', 'kg');
    final ageName = copy.tr('বয়স', 'Age');
    final weightName = copy.tr('ওজন', 'Weight');
    final priceName = copy.tr('দাম', 'Price');
    bool isSet(_HaatRange r) => r.min != null || r.max != null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (_animals) ...[
          HaatChip(
            label: breed == null
                ? copy.tr('জাত', 'Breed')
                : _haatLabel(copy, breed),
            selected: breed != null,
            onTap: _breed,
          ),
          HaatChip(
            label: _rangeLabel(ageName, years, year),
            selected: isSet(years),
            onTap: () => _range(ageName, year, years, (r) => years = r),
          ),
          HaatChip(
            label: _rangeLabel(weightName, weight, kg),
            selected: isSet(weight),
            onTap: () => _range(weightName, kg, weight, (r) => weight = r),
          ),
        ],
        HaatChip(
          label: _rangeLabel(priceName, price, '৳'),
          selected: isSet(price),
          onTap: () => _range(priceName, '৳', price, (r) => price = r),
        ),
        HaatChip(
          label: distanceKm == null || _haatPoint == null
              ? copy.tr('দূরত্ব', 'Distance')
              : copy.tr(
                  'দূরত্ব: ${copy.digits(distanceKm!.round())} কিমি',
                  'Within ${distanceKm!.round()} km',
                ),
          selected: distanceKm != null && _haatPoint != null,
          onTap: _distance,
        ),
      ],
    );
  }

  List<Widget> _results(BuildContext context) {
    if (loading) return const [HaatLoading()];
    final error = failure;
    if (error != null)
      return [HaatError(onRetry: load, copy: copy, error: error)];
    if (items.isEmpty) {
      return [
        HaatEmpty(
          title: copy.tr('কোনো বিজ্ঞাপন নেই', 'No listings'),
          body: copy.tr(
            'ফিল্টার বদলে আবার দেখুন।',
            'Change the filters and look again.',
          ),
          actionLabel: copy.tr('সব ফিল্টার তুলে দিন', 'Clear all filters'),
          onAction: () => _set(() {
            breed = null;
            years = _any;
            weight = _any;
            price = _any;
            distanceKm = null;
          }),
        ),
      ];
    }
    return [
      Text(
        copy.tr('${copy.digits(total)}টি বিজ্ঞাপন', '$total listings'),
        style: TextStyle(fontSize: 13, color: HaatColors.muted(context)),
      ),
      const SizedBox(height: 10),
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: HaatFeedCard(
            scope: widget.scope,
            listing: item,
            photoSize: 92,
            onTap: () => openListing(item),
          ),
        ),
      if (loadingMore) const HaatLoading(),
    ];
  }
}

class _HaatRangeSheet extends StatefulWidget {
  const _HaatRangeSheet({
    required this.copy,
    required this.title,
    required this.unit,
    required this.value,
  });
  final HaatCopy copy;
  final String title;
  final String unit;
  final _HaatRange value;

  @override
  State<_HaatRangeSheet> createState() => _HaatRangeSheetState();
}

class _HaatRangeSheetState extends State<_HaatRangeSheet> {
  late final from = TextEditingController(text: _show(widget.value.min));
  late final to = TextEditingController(text: _show(widget.value.max));

  String _show(double? v) => v == null ? '' : widget.copy.number(v);

  @override
  void dispose() {
    from.dispose();
    to.dispose();
    super.dispose();
  }

  void _apply() {
    var min = _haatParse(from.text);
    var max = _haatParse(to.text);
    if (min != null && min <= 0) min = null;
    if (max != null && max <= 0) max = null;
    // Typed the wrong way round: still the same range.
    if (min != null && max != null && min > max) (min, max) = (max, min);
    Navigator.pop(context, (min: min, max: max));
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.title} (${widget.unit})',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: HaatColors.ink(context),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: HaatField(
                    label: copy.tr('কমপক্ষে', 'From'),
                    controller: from,
                    number: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HaatField(
                    label: copy.tr('সর্বোচ্চ', 'To'),
                    controller: to,
                    number: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            HaatButton(label: copy.tr('দেখুন', 'Show'), onPressed: _apply),
            const SizedBox(height: 8),
            HaatButton(
              label: copy.tr('মুছে দিন', 'Clear'),
              outlined: true,
              onPressed: () => Navigator.pop(context, (min: null, max: null)),
            ),
          ],
        ),
      ),
    );
  }
}
