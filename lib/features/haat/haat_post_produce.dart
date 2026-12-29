part of '../../main.dart';

class HaatPostProducePage extends StatefulWidget {
  const HaatPostProducePage({
    required this.scope,
    required this.category,
    this.editing,
    this.initialForm,
    super.key,
  });
  final HaatScope scope;
  final Map<String, dynamic> category;
  final Map<String, dynamic>? editing;

  /// 'HARVESTED' or 'STANDING', from the card tapped on the sell page.
  final String? initialForm;

  @override
  State<HaatPostProducePage> createState() => _HaatPostProducePageState();
}

class _HaatPostProducePageState extends State<HaatPostProducePage> {
  HaatCopy get copy => widget.scope.copy;
  Map<String, dynamic> get old => widget.editing ?? const {};

  late final sender = _HaatSender(widget.scope, widget.editing);
  late String kind = _haatProduceKindCode(_haatText(old['produceKind']));
  late bool standing =
      _haatText(old['produceForm']) == 'STANDING' ||
      (widget.editing == null && widget.initialForm == 'STANDING');
  late String unit = _haatUnits.contains(_oldUnit) ? _oldUnit : 'MAUND';
  late String harvestBy = _haatText(old['harvestBy']) == 'SELLER'
      ? 'SELLER'
      : 'BUYER';
  late DateTime? harvestDate = _haatDay(old['harvestDate']);
  late final title = TextEditingController(text: _haatText(old['title']));
  late final description = TextEditingController(
    text: _haatText(old['description']),
  );
  late final transport = TextEditingController(
    text: _haatText(old['transport']),
  );
  late final quantity = _number('quantity');
  late final land = _number('landDecimal');
  late final price = _number('priceBdt');
  late bool negotiable = old['negotiable'] == true;
  late List<String> photos = [
    for (final p in _haatMaps(old['photos'])) _haatText(p['assetId']),
  ];
  late String areaId = _haatText(old['areaId']);
  late String areaLabel = _haatArea(copy, old['area']);
  int days = 30;
  bool busy = false;

  String get _oldUnit => _haatProduceUnitCode(_haatText(old['unit']));

  TextEditingController _number(String key) {
    final value = _haatNum(old[key]);
    return TextEditingController(text: value == null ? '' : copy.number(value));
  }

  @override
  void dispose() {
    for (final c in [title, description, transport, quantity, land, price]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _chooseArea() async {
    final picked = await showHaatLocationPicker(context, scope: widget.scope);
    if (picked == null || !mounted) return;
    setState(() {
      areaId = picked.id;
      areaLabel = picked.label;
    });
  }

  Future<void> _chooseDate() async {
    final today = _haatToday();
    final current = harvestDate;
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDate: current == null || current.isBefore(today) ? today : current,
    );
    if (picked != null && mounted) setState(() => harvestDate = picked);
  }

  Future<void> _chooseUnit() async {
    final picked = await _haatSheet<String>(
      context,
      copy.tr('কোন হিসাবে?', 'Which unit?'),
      (context) => [
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            for (final option in _haatUnits)
              HaatChip(
                label: _haatProduceUnitLabel(copy, option),
                selected: unit == option,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ],
    );
    if (picked != null && mounted) setState(() => unit = picked);
  }

  String? _problem() {
    if (kind.isEmpty) return copy.tr('পণ্য বেছে নিন', 'Choose the product');
    if (standing && (_haatParse(land.text) ?? 0) <= 0) {
      return copy.tr('জমির পরিমাণ লিখুন', 'Enter the land size');
    }
    if ((_haatParse(quantity.text) ?? 0) <= 0) {
      return standing
          ? copy.tr('আনুমানিক ফলন লিখুন', 'Enter the estimated yield')
          : copy.tr('পরিমাণ লিখুন', 'Enter the quantity');
    }
    if (standing && harvestDate == null) {
      return copy.tr('কাটার সম্ভাব্য তারিখ দিন', 'Choose the harvest date');
    }
    if ((_haatParse(price.text) ?? 0) <= 0) {
      return copy.tr('দাম লিখুন', 'Enter a price');
    }
    if (areaId.isEmpty) return copy.tr('এলাকা বেছে নিন', 'Choose an area');
    return null;
  }

  /// "ভুট্টা ক্ষেত, ৩৩ শতক" or "খড়, ৫০০ আঁটি", when the seller gives no title.
  String _defaultTitle() {
    final name = _haatProduceKindLabel(copy, kind);
    if (standing) {
      final size = copy.number(_haatParse(land.text) ?? 0);
      return copy.tr('$name ক্ষেত, $size শতক', '$name field, $size decimal');
    }
    return '$name, ${copy.number(_haatParse(quantity.text) ?? 0)} '
        '${_haatProduceUnitLabel(copy, unit)}';
  }

  Future<void> _submit() async {
    final problem = _problem();
    if (problem != null) return _haatSnack(context, problem);
    setState(() => busy = true);
    final typed = title.text.trim();
    final harvest = harvestDate;
    try {
      final sent = await sender.send({
        'categoryId': widget.category['id'],
        'title': typed.isEmpty ? _defaultTitle() : typed,
        'description': description.text.trim(),
        'priceBdt': _haatParse(price.text),
        'negotiable': negotiable,
        'areaId': areaId,
        'photoAssetIds': photos,
        'produceKind': kind,
        'produceForm': standing ? 'STANDING' : 'HARVESTED',
        'quantity': _haatParse(quantity.text),
        'unit': unit,
        'transport': transport.text.trim(),
        if (standing) 'landDecimal': _haatParse(land.text),
        if (standing) 'harvestBy': harvestBy,
        if (standing && harvest != null) 'harvestDate': _haatIsoDay(harvest),
      }, days: days);
      if (mounted) _haatFinishPost(context, widget.scope, sent);
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('খামার পণ্য পোস্ট', 'Post farm produce'),
      copy: copy,
    ),
    bottomNavigationBar: HaatBottomBar(
      children: [
        HaatButton(
          label: copy.tr('অনুমোদনের জন্য পাঠান', 'Send for approval'),
          busy: busy,
          onPressed: _submit,
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in _haatKinds)
              HaatChip(
                label: _haatProduceKindLabel(copy, option),
                selected: kind == option,
                onTap: () => setState(() => kind = option),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            HaatChip(
              label: copy.tr('কাটা অবস্থায়', 'Harvested'),
              selected: !standing,
              onTap: () => setState(() => standing = false),
            ),
            HaatChip(
              label: copy.tr('ক্ষেতসহ', 'Standing field'),
              selected: standing,
              onTap: () => setState(() => standing = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (standing) ...[
          HaatField(
            label: copy.tr('জমির পরিমাণ', 'Land size'),
            controller: land,
            number: true,
            suffix: _unitText(copy.tr('শতক', 'decimal')),
          ),
          const SizedBox(height: 10),
        ],
        HaatField(
          label: standing
              ? copy.tr('আনুমানিক ফলন', 'Estimated yield')
              : copy.tr('পরিমাণ', 'Quantity'),
          controller: quantity,
          number: true,
          suffix: _unitButton(),
        ),
        const SizedBox(height: 10),
        if (standing) ...[
          HaatField(
            label: copy.tr('কাটার সম্ভাব্য তারিখ', 'Expected harvest date'),
            value: harvestDate == null
                ? ''
                : copy.date(_haatIsoDay(harvestDate!)),
            hint: copy.tr('তারিখ বেছে নিন', 'Choose a date'),
            onTap: _chooseDate,
          ),
          const SizedBox(height: 10),
          _HaatLabel(copy.tr('কে কাটবে', 'Who harvests')),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final option in const ['BUYER', 'SELLER'])
                HaatChip(
                  label: _haatHarvestByLabel(copy, option),
                  selected: harvestBy == option,
                  onTap: () => setState(() => harvestBy = option),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        HaatField(
          label: copy.tr('দাম', 'Price'),
          controller: price,
          number: true,
          prefix: '৳',
          caption: standing
              ? copy.tr('পুরো ক্ষেতের দাম', 'For the whole field')
              : copy.tr('সব মিলিয়ে মোট দাম', 'Total for everything'),
        ),
        const SizedBox(height: 10),
        HaatNegotiableChips(
          copy: copy,
          value: negotiable,
          onChanged: (v) => setState(() => negotiable = v),
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('পরিবহন', 'Transport'),
          controller: transport,
          maxLength: 300,
          hint: copy.tr('যেমন: ক্রেতার ব্যবস্থা', 'e.g. Arranged by the buyer'),
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('কোন উপজেলায় আছে', 'Which upazila is it in'),
          value: areaLabel,
          hint: copy.tr('বেছে নিন', 'Choose'),
          onTap: _chooseArea,
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('শিরোনাম (না দিলেও চলবে)', 'Title (optional)'),
          controller: title,
          maxLength: 180,
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('ক্রেতার জন্য দু-এক কথা', 'A few words for buyers'),
          controller: description,
          maxLines: 4,
          maxLength: 3000,
          caption: copy.tr(
            'ফোন নম্বর লিখবেন না',
            'Do not write a phone number',
          ),
        ),
        const SizedBox(height: 12),
        HaatPhotoPicker(
          scope: widget.scope,
          ids: photos,
          columns: 3,
          onChanged: (ids) => setState(() => photos = ids),
        ),
        const SizedBox(height: 12),
        HaatDurationChips(
          copy: copy,
          days: days,
          onChanged: (v) => setState(() => days = v),
        ),
        const SizedBox(height: 12),
        _HaatApprovalNote(copy: copy),
      ],
    ),
  );

  Widget _unitText(String text) => Text(
    text,
    style: TextStyle(fontSize: 15, color: HaatColors.muted(context)),
  );

  Widget _unitButton() => InkWell(
    onTap: _chooseUnit,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _haatProduceUnitLabel(copy, unit),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: HaatColors.green(context),
            ),
          ),
          Icon(Icons.expand_more_rounded, color: HaatColors.green(context)),
        ],
      ),
    ),
  );
}
