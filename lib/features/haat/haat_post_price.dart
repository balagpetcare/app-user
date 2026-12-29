part of '../../main.dart';

class HaatPostPricePage extends StatefulWidget {
  const HaatPostPricePage({
    required this.scope,
    required this.draft,
    this.editing,
    super.key,
  });
  final HaatScope scope;
  final HaatPostDraft draft;
  final Map<String, dynamic>? editing;

  @override
  State<HaatPostPricePage> createState() => _HaatPostPricePageState();
}

class _HaatPostPricePageState extends State<HaatPostPricePage> {
  HaatCopy get copy => widget.scope.copy;
  HaatPostDraft get draft => widget.draft;
  late final price = TextEditingController(
    text: draft.price == null ? '' : copy.number(draft.price!),
  );
  Map<String, dynamic> guide = const {};
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _loadGuide();
  }

  @override
  void dispose() {
    price.dispose();
    super.dispose();
  }

  Future<void> _loadGuide() async {
    try {
      final data = await widget.scope.api.haatRequest(
        'GET',
        '/price-help',
        query: {'animalId': _haatText(draft.animal?['id'])},
      );
      if (mounted) setState(() => guide = data);
    } catch (_) {
      // No guide is shown when there is none; the seller still sets the price.
    }
  }

  Future<void> _chooseArea() async {
    final picked = await showHaatLocationPicker(context, scope: widget.scope);
    if (picked == null || !mounted) return;
    setState(() {
      draft.areaId = picked.id;
      draft.areaLabel = picked.label;
    });
  }

  Future<void> _submit() async {
    final amount = _haatParse(price.text);
    if (amount == null || amount <= 0) {
      return _haatSnack(context, copy.tr('দাম লিখুন', 'Enter a price'));
    }
    if (draft.areaId == null) {
      return _haatSnack(
        context,
        copy.tr(
          'প্রাণী কোন উপজেলায় আছে, বেছে নিন',
          'Choose where the animal is',
        ),
      );
    }
    setState(() => busy = true);
    final meat = draft.meatWithdrawalUntil;
    final milk = draft.milkWithdrawalUntil;
    final sender = draft.sender ??= _HaatSender(widget.scope, widget.editing);
    try {
      final sent = await sender.send({
        'categoryId': draft.category['id'],
        'animalId': draft.animal?['id'],
        'title': draft.title,
        'description': draft.description,
        'priceBdt': amount,
        'negotiable': draft.negotiable,
        'areaId': draft.areaId,
        'photoAssetIds': draft.photoAssetIds,
        'shareHealth': draft.shareHealth,
        'medicineGivenRecently': draft.medicineGivenRecently,
        if (draft.medicineGivenRecently && meat != null)
          'withdrawalMeatUntil': _haatIsoDay(meat),
        if (draft.medicineGivenRecently && milk != null)
          'withdrawalMilkUntil': _haatIsoDay(milk),
      }, days: draft.ttlDays);
      if (mounted) _haatFinishPost(context, widget.scope, sent);
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _subject() {
    final animal = draft.animal;
    if (animal == null) return '';
    final weight = _haatWeight(animal);
    return [
      if (weight != null)
        copy.tr(
          '${copy.digits(weight.kg.round())} কেজি',
          '${weight.kg.round()} kg',
        ),
      _haatKindOf(copy, animal),
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('ধাপ ২/২: দাম', 'Step 2/2: Price'),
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
        if (_haatNum(guide['min']) != null) ...[
          HaatPriceGuide(copy: copy, data: guide, subject: _subject()),
          const SizedBox(height: 10),
        ],
        HaatField(
          label: copy.tr('আপনার চাওয়া দাম', 'Your asking price'),
          controller: price,
          number: true,
          prefix: '৳',
          onChanged: (v) => setState(() => draft.price = _haatParse(v)),
          caption: draft.price == null || draft.price! < 1000
              ? null
              : copy.taka(draft.price!),
        ),
        const SizedBox(height: 10),
        HaatNegotiableChips(
          copy: copy,
          value: draft.negotiable,
          onChanged: (v) => setState(() => draft.negotiable = v),
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('প্রাণী কোথায় আছে', 'Where the animal is'),
          value: draft.areaLabel,
          hint: copy.tr('উপজেলা বেছে নিন', 'Choose an upazila'),
          caption: copy.tr(
            'ক্রেতা শুধু উপজেলা ও আনুমানিক দূরত্ব দেখবেন',
            'Buyers see only the upazila and a rough distance',
          ),
          onTap: _chooseArea,
        ),
        const SizedBox(height: 12),
        HaatDurationChips(
          copy: copy,
          days: draft.ttlDays,
          onChanged: (v) => setState(() => draft.ttlDays = v),
        ),
        const SizedBox(height: 12),
        _HaatApprovalNote(copy: copy),
      ],
    ),
  );
}
