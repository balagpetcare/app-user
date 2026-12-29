part of '../../main.dart';

/// Weight entry (design: WeightEntry). The tape estimate is computed by the
/// server; the app only posts the chest girth and length.
class FarmWeightEntryPage extends StatefulWidget {
  const FarmWeightEntryPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmWeightEntryPage> createState() => _FarmWeightEntryPageState();
}

class _FarmWeightEntryPageState extends State<FarmWeightEntryPage> {
  final weight = TextEditingController();
  final chest = TextEditingController();
  final length = TextEditingController();
  bool tape = false;
  bool saving = false;
  String? error;
  Map<String, dynamic>? animal;

  @override
  void initState() {
    super.initState();
    _loadAnimal();
  }

  /// Only for the card on top; the weight can be written without it.
  Future<void> _loadAnimal() async {
    try {
      final data = await widget.scope.api.farm(widget.scope.farmId, 'animals');
      for (final raw in FarmJson.rows(data, 'animals')) {
        if (FarmJson.text(raw['id']) == widget.animalId && mounted) {
          setState(() => animal = raw);
        }
      }
    } catch (_) {}
  }

  Widget _guide(String name) => Expanded(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.asset('assets/images/animals/$name', fit: BoxFit.cover),
    ),
  );

  /// The server's own estimate for the last tape measurement.
  Map<String, dynamic>? preview;

  @override
  void dispose() {
    weight.dispose();
    chest.dispose();
    length.dispose();
    super.dispose();
  }

  double? _cm(TextEditingController field) {
    final inch = _feedNumber(field.text);
    return inch == null || inch <= 0
        ? null
        : double.parse((inch * 2.54).toStringAsFixed(1));
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    final estimate = FarmJson.number(preview?['kg']);
    return FarmScaffold(
      copy: copy,
      title: copy('ওজন লিখুন', 'Record weight'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('অপেক্ষা করুন…', 'Please wait…')
            : tape && estimate == null
            ? copy('ওজন হিসাব করুন', 'Work out the weight')
            : copy('সংরক্ষণ', 'Save'),
        icon: tape && estimate == null
            ? Icons.calculate_outlined
            : Icons.save_outlined,
        onPressed: saving
            ? null
            : tape && estimate == null
            ? _estimate
            : () => _save(),
      ),
      children: [
        if (animal != null) ...[
          PdCard(
            child: Row(
              children: [
                PdAvatar(
                  photoUrl: FarmJson.optional(animal!['photoUrl']),
                  loader: scope.controller.authApi.animalPhoto,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            FarmJson.text(
                              animal!['name'],
                              copy('নামহীন', 'Unnamed'),
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: PdColors.ink,
                            ),
                          ),
                          if (FarmJson.text(animal!['tagNumber']).isNotEmpty)
                            PdTagChip(FarmJson.text(animal!['tagNumber'])),
                        ],
                      ),
                      Text(
                        _farmAnimalMeta(animal!, copy),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: PdColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        FarmFilters(
          values: [copy('স্কেলে মাপা', 'Scale'), copy('ফিতা দিয়ে', 'Tape')],
          index: tape ? 1 : 0,
          icons: const [Icons.scale_outlined, Icons.straighten],
          onChanged: (v) => setState(() {
            tape = v == 1;
            preview = null;
            error = null;
          }),
        ),
        const SizedBox(height: 12),
        FarmReadField(
          label: copy('তারিখ', 'Date'),
          value: copy.date(_planToday()),
        ),
        if (!tape)
          FarmField(
            label: copy('ওজন (কেজি) *', 'Weight (kg) *'),
            controller: weight,
            keyboard: TextInputType.number,
            hint: copy('যেমন: ৪২৫', 'e.g. 425'),
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FarmField(
                  label: copy('বুকের বেড় (ইঞ্চি)', 'Chest girth (inch)'),
                  controller: chest,
                  hint: copy('যেমন ৬০', 'e.g. 60'),
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FarmField(
                  label: copy('শরীরের দৈর্ঘ্য (ইঞ্চি)', 'Body length (inch)'),
                  controller: length,
                  hint: copy('যেমন ৫৪', 'e.g. 54'),
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _guide('guide-girth.jpg'),
              const SizedBox(width: 10),
              _guide('guide-length.jpg'),
            ],
          ),
          const SizedBox(height: 12),
          if (estimate != null) ...[
            FarmCard(
              child: FarmKeyValue(
                label: copy('আনুমানিক ওজন', 'Estimated weight'),
                value:
                    '${copy.digits(_farmNumber(estimate))} ${copy('কেজি', 'kg')}',
              ),
            ),
            const SizedBox(height: 8),
            FarmButton(
              label: copy('আবার হিসাব করুন', 'Work out again'),
              kind: FarmButtonKind.outline,
              onPressed: saving ? null : _estimate,
            ),
            const SizedBox(height: 8),
          ],
          FarmNotice(
            copy(
              'ফিতার মাপ থেকে ওজন আনুমানিক। সম্ভব হলে স্কেলে মাপুন।',
              'A tape gives an estimate. Use a scale when you can.',
            ),
            tone: FarmTone.info,
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FarmNotice(
              error!,
              tone: FarmTone.error,
              icon: Icons.error_outline,
            ),
          ),
      ],
    );
  }

  Future<void> _estimate() async {
    final copy = widget.scope.copy;
    final girth = _cm(chest);
    final body = _cm(length);
    if (girth == null || body == null) {
      setState(
        () => error = copy('দুটি মাপই লিখুন।', 'Enter both measurements.'),
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
      preview = null;
    });
    try {
      final data = await widget.scope.api.route(
        'POST',
        '/animals/${widget.animalId}/weight/preview',
        {'heartGirthCm': girth, 'bodyLengthCm': body},
      );
      // Kept with the figures it was made from, so a later edit of the fields
      // cannot be saved against an old estimate.
      if (mounted) {
        setState(
          () =>
              preview = {...data, 'heartGirthCm': girth, 'bodyLengthCm': body},
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, copy));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _save({bool acknowledge = false}) async {
    final copy = widget.scope.copy;
    final kg = tape
        ? FarmJson.number(preview?['kg'])
        : _feedNumber(weight.text);
    if (kg == null || kg <= 0) {
      setState(
        () => error = copy(
          'ওজন লিখুন (কেজি)। ওজন ছাড়া রেশন বানানো যায় না।',
          'Enter the weight in kg; rations need it.',
        ),
      );
      return;
    }
    if (tape &&
        (_cm(chest) != preview?['heartGirthCm'] ||
            _cm(length) != preview?['bodyLengthCm'])) {
      return _estimate();
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.scope.api.route(
        'POST',
        '/animals/${widget.animalId}/weight',
        {
          'method': tape ? 'TAPE' : 'KNOWN',
          'weightKg': kg,
          if (tape) 'heartGirthCm': preview!['heartGirthCm'],
          if (tape) 'bodyLengthCm': preview!['bodyLengthCm'],
          if (acknowledge) 'acknowledgeJump': true,
        },
      );
      if (!mounted) return;
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      if (e is ApiException && e.code == 'WEIGHT_JUMP' && !acknowledge) {
        final sure = await _planConfirm(
          context,
          widget.scope.controller,
          _farmFail(e, copy),
        );
        if (sure && mounted) return _save(acknowledge: true);
        return;
      }
      setState(() => error = _farmFail(e, copy));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

/// Per-animal milk page (design: AnimalMilk).
class FarmAnimalMilkPage extends StatefulWidget {
  const FarmAnimalMilkPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmAnimalMilkPage> createState() => _FarmAnimalMilkPageState();
}

class _FarmAnimalMilkPageState extends State<FarmAnimalMilkPage> {
  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('দুধ', 'Milk'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(
            scope.farmId,
            'animals/${widget.animalId}/profile',
          ),
          builder: (data, reload) =>
              _FarmProfileMilk(scope: scope, data: data, reload: reload),
        ),
      ],
    );
  }
}

Future<void> _farmRecordMilk(
  BuildContext context,
  FarmScope scope,
  String animalId,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final form = await _planForm(
    context,
    scope.controller,
    copy('দুধ লিখুন', 'Record milk'),
    [
      _PlanField(
        'session',
        copy('কোন বেলা', 'Session'),
        initial: DateTime.now().hour < 12 ? 'MORNING' : 'EVENING',
        required: true,
        options: {
          'MORNING': copy('সকাল', 'Morning'),
          'EVENING': copy('বিকাল', 'Evening'),
        },
      ),
      _PlanField(
        'liters',
        copy('লিটার', 'Litres'),
        required: true,
        number: true,
      ),
    ],
  );
  if (form == null || !context.mounted) return;
  try {
    await scope.api.route('POST', '/milk', {
      'animalId': animalId,
      'quantityLiters': _feedNumber(form['liters']!),
      'session': form['session'],
      'recordedDate': _planToday(),
    });
    if (context.mounted) {
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
    }
    onSaved();
  } catch (e) {
    if (context.mounted) _farmToast(context, _farmFail(e, copy));
  }
}

/// Sale / death / transfer (design: AnimalLifeEnd). Archives the animal and
/// stops reminders; nothing is deleted.
class FarmAnimalLifeEndPage extends StatefulWidget {
  const FarmAnimalLifeEndPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmAnimalLifeEndPage> createState() => _FarmAnimalLifeEndPageState();
}

class _FarmAnimalLifeEndPageState extends State<FarmAnimalLifeEndPage> {
  final buyer = TextEditingController();
  final price = TextEditingController();
  final weight = TextEditingController();
  final reason = TextEditingController();
  var kind = 'SOLD';
  bool saving = false;

  @override
  void dispose() {
    buyer.dispose();
    price.dispose();
    weight.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('বিক্রি, মৃত্যু বা স্থানান্তর', 'Sell, death or transfer'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('জমা হচ্ছে…', 'Submitting…')
            : copy('জমা দিন', 'Submit'),
        icon: Icons.archive_outlined,
        onPressed: saving || !scope.isOwner ? null : _save,
      ),
      children: [
        FarmFilters(
          values: [
            copy('বিক্রি', 'Sale'),
            copy('মৃত্যু', 'Death'),
            copy('স্থানান্তর', 'Transfer'),
          ],
          index: ['SOLD', 'DECEASED', 'TRANSFERRED'].indexOf(kind),
          icons: const [
            Icons.sell_outlined,
            Icons.sentiment_very_dissatisfied,
            Icons.swap_horiz,
          ],
          onChanged: (v) =>
              setState(() => kind = ['SOLD', 'DECEASED', 'TRANSFERRED'][v]),
        ),
        const SizedBox(height: 12),
        FarmReadField(
          label: copy('তারিখ', 'Date'),
          value: copy.date(_planToday()),
        ),
        if (kind == 'SOLD') ...[
          FarmField(
            label: copy('ক্রেতার নাম / ফোন', 'Buyer name / phone'),
            controller: buyer,
          ),
          FarmField(
            label: copy('বিক্রয়মূল্য (৳)', 'Sale price (৳)'),
            controller: price,
            keyboard: TextInputType.number,
          ),
          FarmField(
            label: copy('ওজন (কেজি)', 'Weight (kg)'),
            controller: weight,
            keyboard: TextInputType.number,
          ),
          FarmNotice(
            copy(
              'দাম লিখলে বিক্রিটি আয়-ব্যয় খাতায় আয় হিসেবে যাবে।',
              'With a price, the sale is added to the ledger as income.',
            ),
            icon: Icons.payments_outlined,
            tone: FarmTone.info,
          ),
        ] else
          FarmField(
            label: kind == 'DECEASED'
                ? copy('কারণ', 'Reason')
                : copy('কোথায় পাঠানো হচ্ছে', 'Where it is going'),
            controller: reason,
            maxLines: 2,
          ),
        const SizedBox(height: 12),
        FarmNotice(
          copy(
            'জমা দিলে এই প্রাণীর টিকা, কৃমি ও রেশন রিমাইন্ডার বন্ধ হবে। সব রেকর্ড আর্কাইভে থাকবে, মোছা হবে না।',
            'This stops this animal’s vaccine, deworming and ration reminders. Every record stays in the archive.',
          ),
          icon: Icons.lock_outline,
          tone: FarmTone.neutral,
        ),
        if (!scope.isOwner)
          FarmNotice(
            copy(
              'শুধু মালিক এটি জমা দিতে পারেন।',
              'Only the owner can submit this.',
            ),
            icon: Icons.lock_outline,
            tone: FarmTone.warn,
          ),
      ],
    );
  }

  Future<void> _save() async {
    final copy = widget.scope.copy;
    final sold = kind == 'SOLD';
    final amount = _feedNumber(price.text);
    final kg = _feedNumber(weight.text);
    if (sold &&
        ((price.text.trim().isNotEmpty && (amount == null || amount <= 0)) ||
            (weight.text.trim().isNotEmpty && (kg == null || kg <= 0)))) {
      _farmToast(
        context,
        copy('দাম ও ওজন সংখ্যায় লিখুন।', 'Enter price and weight as numbers.'),
      );
      return;
    }
    if (!await _planConfirm(
          context,
          widget.scope.controller,
          copy(
            'প্রাণীটি সক্রিয় তালিকা থেকে সরে যাবে',
            'The animal will leave the active list',
          ),
        ) ||
        !mounted) {
      return;
    }
    setState(() => saving = true);
    try {
      await widget.scope.api.route(
        'PATCH',
        '/animals/${widget.animalId}/deactivate',
        {
          'reason': kind,
          'date': _planToday(),
          if (sold && buyer.text.trim().isNotEmpty) 'buyer': buyer.text.trim(),
          if (sold && amount != null) 'priceTk': amount,
          if (sold && kg != null) 'weightKg': kg,
          if (!sold && reason.text.trim().isNotEmpty)
            'note': reason.text.trim(),
        },
      );
      if (!mounted) return;
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
      // The animal is no longer active, so its profile must not stay open.
      Navigator.of(context)
        ..pop()
        ..maybePop();
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_farmFail(e, copy))));
      }
    }
  }
}
