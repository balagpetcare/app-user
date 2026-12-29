part of '../../main.dart';

/// Opens the right form for a category, for a new ad or to edit an old one.
Future<void> _haatOpenForm(
  BuildContext context,
  HaatScope scope,
  Map<String, dynamic> category, {
  Map<String, dynamic>? editing,
  String? initialForm,
  List<Map<String, dynamic>>? categories,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => switch (_haatType(category)) {
      'ANIMAL' => HaatPostAnimalPage(
        scope: scope,
        category: category,
        draft: HaatPostDraft(category: category),
        editing: editing,
        categories: categories,
      ),
      'PRODUCE' => HaatPostProducePage(
        scope: scope,
        category: category,
        editing: editing,
        initialForm: initialForm,
      ),
      _ => HaatPostMiscPage(scope: scope, category: category, editing: editing),
    },
  ),
);

/// Saves an ad and sends it for approval. Keeps the saved ad's id, so trying again after a
/// lost connection finishes the same ad and does not make a second one.
class _HaatSender {
  _HaatSender(this.scope, Map<String, dynamic>? editing)
    : id = editing == null ? null : _haatText(editing['id']);
  final HaatScope scope;
  String? id;

  /// True when it went for approval; false when a live ad was changed without needing one.
  Future<bool> send(Map<String, dynamic> body, {int days = 30}) async {
    final known = id;
    final saved = await scope.api.haatRequest(
      known == null ? 'POST' : 'PUT',
      known == null ? '/listings' : '/listings/$known',
      body: body,
    );
    final savedId = _haatText(saved['id']);
    id = savedId;
    if (_haatText(saved['status']) == 'ACTIVE') return false;
    await scope.api.haatRequest(
      'POST',
      '/listings/$savedId/submit',
      body: {'durationDays': days},
    );
    return true;
  }
}

/// Closes the form steps and shows the seller's own ads, with the Haat home behind them.
void _haatFinishPost(BuildContext context, HaatScope scope, bool sent) {
  final copy = scope.copy;
  _haatSnack(
    context,
    sent
        ? copy.tr(
            'বিজ্ঞাপন অনুমোদনের জন্য পাঠানো হয়েছে',
            'Listing sent for approval',
          )
        : copy.tr('বিজ্ঞাপন হালনাগাদ হয়েছে', 'Listing updated'),
  );
  Navigator.of(context)
    ..popUntil((route) => route == _haatHomeRoute || route.isFirst)
    ..push(
      MaterialPageRoute<void>(builder: (_) => HaatMyAdsPage(scope: scope)),
    );
}

const _haatDurations = [7, 15, 30];

class HaatDurationChips extends StatelessWidget {
  const HaatDurationChips({
    required this.copy,
    required this.days,
    required this.onChanged,
    super.key,
  });
  final HaatCopy copy;
  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _HaatLabel(copy.tr('বিজ্ঞাপন কতদিন থাকবে', 'How long the ad stays')),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final option in _haatDurations)
            HaatChip(
              label: copy.tr('${copy.digits(option)} দিন', '$option days'),
              selected: days == option,
              onTap: () => onChanged(option),
            ),
        ],
      ),
    ],
  );
}

class HaatNegotiableChips extends StatelessWidget {
  const HaatNegotiableChips({
    required this.copy,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final HaatCopy copy;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      HaatChip(
        label: copy.tr('দরদাম চলবে', 'Negotiable'),
        selected: value,
        onTap: () => onChanged(true),
      ),
      HaatChip(
        label: copy.tr('একদাম', 'Fixed price'),
        selected: !value,
        onTap: () => onChanged(false),
      ),
    ],
  );
}

class _HaatLabel extends StatelessWidget {
  const _HaatLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: HaatColors.ink(context),
    ),
  );
}

class _HaatApprovalNote extends StatelessWidget {
  const _HaatApprovalNote({required this.copy});
  final HaatCopy copy;

  @override
  Widget build(BuildContext context) => HaatSection(
    children: [
      Text(
        copy.tr(
          'প্রকাশের আগে প্রাণী ডাক্তার টিম দেখে অনুমোদন দেবে।',
          'The Prani Doctor team approves each ad before it is shown.',
        ),
        style: TextStyle(fontSize: 13, color: HaatColors.ink(context)),
      ),
    ],
  );
}

class HaatSellPage extends StatefulWidget {
  const HaatSellPage({required this.scope, super.key});
  final HaatScope scope;

  @override
  State<HaatSellPage> createState() => _HaatSellPageState();
}

class _HaatSellPageState extends State<HaatSellPage> {
  HaatCopy get copy => widget.scope.copy;
  List<Map<String, dynamic>> categories = const [];
  bool loading = true;
  Object? failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final data = await widget.scope.api.haatRequest('GET', '/categories');
      if (!mounted) return;
      setState(() {
        categories = _haatMaps(data['items'])
            .where((c) => c['enabled'] != false)
            .toList();
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loading = false;
        failure = error;
      });
    }
  }

  Map<String, dynamic>? _find(List<String> codes) {
    for (final code in codes) {
      for (final row in categories) {
        if (_haatText(row['code']) == code) return row;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('কী বিক্রি করবেন?', 'What will you sell?'),
      copy: copy,
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (loading)
          const HaatLoading()
        else if (failure != null)
          HaatError(onRetry: _load, copy: copy, error: failure)
        else
          ..._choices(),
      ],
    ),
  );

  List<Widget> _choices() {
    final produce = _find(const ['PRODUCE']);
    return [
      _choice(
        copy.tr('গরু, মহিষ, ছাগল, ভেড়া', 'Cattle, buffalo, goat, sheep'),
        copy.tr(
          'নিবন্ধিত প্রাণী থেকে বেছে নিন',
          'Choose from your registered animals',
        ),
        _find(const ['CATTLE', 'GOAT']),
      ),
      _choice(
        copy.tr('হাঁস-মুরগি', 'Poultry'),
        copy.tr(
          'সংখ্যা, বয়স ও গড় ওজন লিখুন',
          'Enter count, age and average weight',
        ),
        _find(const ['POULTRY']),
      ),
      _choice(
        copy.tr('খড়, ঘাস, ভুট্টা, সাইলেজ', 'Straw, grass, maize, silage'),
        copy.tr(
          'কাটা অবস্থায় আঁটি, মণ বা ট্রাক হিসেবে',
          'Harvested, by bundle, maund or truck',
        ),
        produce,
        form: 'HARVESTED',
      ),
      _choice(
        copy.tr('ক্ষেতসহ ঘাস বা ভুট্টা', 'Standing grass or maize'),
        copy.tr(
          'জমির মাপ ও কাটার তারিখ দিন',
          'Enter land size and harvest date',
        ),
        produce,
        form: 'STANDING',
      ),
      _choice(
        copy.tr('খামারের সরঞ্জাম', 'Farm equipment'),
        copy.tr(
          'খাঁচা, পাত্র, মেশিন, নতুন বা পুরোনো',
          'Cages, pots, machines, new or used',
        ),
        _find(const ['EQUIPMENT']),
      ),
    ];
  }

  Widget _choice(
    String title,
    String subtitle,
    Map<String, dynamic>? category, {
    String? form,
  }) {
    final open = category != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: HaatColors.card(context),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (category == null) {
              _haatSnack(
                context,
                copy.tr(
                  'এই বিভাগটি শিগগিরই আসছে।',
                  'This category is coming soon.',
                ),
              );
              return;
            }
            _haatOpenForm(
              context,
              widget.scope,
              category,
              initialForm: form,
              categories: categories,
            );
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 84),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: open
                                ? HaatColors.ink(context)
                                : HaatColors.muted(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: HaatColors.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!open) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: HaatColors.soft(context),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        copy.tr('শিগগিরই', 'Soon'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: HaatColors.muted(context),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One-page form for a poultry lot or farm equipment.
class HaatPostMiscPage extends StatefulWidget {
  const HaatPostMiscPage({
    required this.scope,
    required this.category,
    this.editing,
    super.key,
  });
  final HaatScope scope;
  final Map<String, dynamic> category;
  final Map<String, dynamic>? editing;

  @override
  State<HaatPostMiscPage> createState() => _HaatPostMiscPageState();
}

class _HaatPostMiscPageState extends State<HaatPostMiscPage> {
  HaatCopy get copy => widget.scope.copy;
  Map<String, dynamic> get old => widget.editing ?? const {};
  bool get poultry => _haatType(widget.category) == 'POULTRY_LOT';

  late final sender = _HaatSender(widget.scope, widget.editing);
  late final title = TextEditingController(text: _haatText(old['title']));
  late final description = TextEditingController(
    text: _haatText(old['description']),
  );
  late final count = _number('count');
  late final age = _number('ageDays');
  late final average = _number('avgWeightKg');
  late final price = _number('priceBdt');
  late bool negotiable = old['negotiable'] == true;
  late List<String> photos = [
    for (final p in _haatMaps(old['photos'])) _haatText(p['assetId']),
  ];
  late String areaId = _haatText(old['areaId']);
  late String areaLabel = _haatArea(copy, old['area']);
  int days = 30;
  bool busy = false;

  TextEditingController _number(String key) {
    final value = _haatNum(old[key]);
    return TextEditingController(text: value == null ? '' : copy.number(value));
  }

  @override
  void dispose() {
    for (final c in [title, description, count, age, average, price]) {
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

  String? _problem() {
    final n = _haatParse(count.text);
    if (title.text.trim().isEmpty) {
      return copy.tr('শিরোনাম লিখুন', 'Enter a title');
    }
    if (poultry && (n == null || n < 1 || n != n.roundToDouble())) {
      return copy.tr('কয়টি বিক্রি করবেন লিখুন', 'Enter how many');
    }
    if (poultry && (_haatParse(average.text) ?? 0) <= 0) {
      return copy.tr('গড় ওজন লিখুন', 'Enter the average weight');
    }
    if ((_haatParse(price.text) ?? 0) <= 0) {
      return copy.tr('দাম লিখুন', 'Enter a price');
    }
    if (areaId.isEmpty) return copy.tr('এলাকা বেছে নিন', 'Choose an area');
    return null;
  }

  Future<void> _submit() async {
    final problem = _problem();
    if (problem != null) return _haatSnack(context, problem);
    setState(() => busy = true);
    try {
      final sent = await sender.send({
        'categoryId': widget.category['id'],
        'title': title.text.trim(),
        'description': description.text.trim(),
        'priceBdt': _haatParse(price.text),
        'negotiable': negotiable,
        'areaId': areaId,
        'photoAssetIds': photos,
        if (poultry) 'count': _haatParse(count.text)?.round(),
        if (poultry) 'ageDays': _haatParse(age.text)?.round(),
        if (poultry) 'avgWeightKg': _haatParse(average.text),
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
      title: poultry
          ? copy.tr('হাঁস-মুরগি পোস্ট', 'Post poultry')
          : copy.tr('সরঞ্জাম পোস্ট', 'Post equipment'),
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
        HaatField(
          label: copy.tr('শিরোনাম', 'Title'),
          controller: title,
          maxLength: 180,
          hint: poultry
              ? copy.tr('যেমন: সোনালি মুরগি', 'e.g. Sonali chickens')
              : copy.tr('যেমন: ঘাস কাটার মেশিন', 'e.g. Grass cutter'),
        ),
        const SizedBox(height: 10),
        if (poultry) ...[
          HaatField(
            label: copy.tr('সংখ্যা', 'Count'),
            controller: count,
            number: true,
          ),
          const SizedBox(height: 10),
          HaatField(
            label: copy.tr('বয়স (দিন)', 'Age (days)'),
            controller: age,
            number: true,
          ),
          const SizedBox(height: 10),
          HaatField(
            label: copy.tr('গড় ওজন (কেজি)', 'Average weight (kg)'),
            controller: average,
            number: true,
          ),
          const SizedBox(height: 10),
        ],
        HaatField(
          label: copy.tr('বিবরণ', 'Description'),
          controller: description,
          maxLines: 4,
          maxLength: 3000,
          caption: copy.tr(
            'ফোন নম্বর লিখবেন না',
            'Do not write a phone number',
          ),
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('মোট দাম', 'Total price'),
          controller: price,
          number: true,
          prefix: '৳',
        ),
        const SizedBox(height: 10),
        HaatNegotiableChips(
          copy: copy,
          value: negotiable,
          onChanged: (v) => setState(() => negotiable = v),
        ),
        const SizedBox(height: 10),
        HaatField(
          label: copy.tr('কোন উপজেলায় আছে', 'Which upazila is it in'),
          value: areaLabel,
          hint: copy.tr('বেছে নিন', 'Choose'),
          onTap: _chooseArea,
        ),
        const SizedBox(height: 10),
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
}
