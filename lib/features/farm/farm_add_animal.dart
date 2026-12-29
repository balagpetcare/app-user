part of '../../main.dart';

/// "Add animal" and "add many" both open the registry form, pointed at the
/// active section.
///
/// `POST /animals` is strict: `speciesCode` must be a catalog code and
/// `photos` needs at least one uploaded image. `RegistryForm` is the screen
/// that collects both, so the farm module reuses it instead of keeping a
/// wizard whose fields the server never accepts. An owner's entry lands
/// straight in the section; a worker's goes to the owner's approval queue
/// (`asRequest`), which is what the farm's own copy promises.
class FarmAddAnimalWizard extends StatelessWidget {
  const FarmAddAnimalWizard({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) => RegistryForm(
    controller: scope.controller,
    farms: false,
    farmId: scope.hasSections ? scope.farmId : null,
    asRequest: !scope.isOwner,
    // A new animal has no group yet, and without one it joins no ration.
    onCreated: scope.isOwner && scope.hasSections
        ? (context, id, species) async {
            if (species != 'COW' && species != 'BUFFALO') return;
            await _farmEditStage(context, scope, id);
          }
        : null,
  );
}

class FarmAddAnimalBulkPage extends StatelessWidget {
  const FarmAddAnimalBulkPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) => FarmAddAnimalWizard(scope: scope);
}

// ------------------------------------------------------------ animal's group

/// Every stage the farmer can choose, in the order cattle pass through them.
const _farmStageChoices = <(String, String, String, String, String, IconData)>[
  (
    'CALF',
    'বাছুর',
    'Calf',
    '১২ মাস বয়স পর্যন্ত',
    'Up to 12 months',
    Icons.child_care_rounded,
  ),
  (
    'HEIFER',
    'বকনা',
    'Heifer',
    'এখনো বাচ্চা দেয়নি',
    'Has not calved yet',
    Icons.female_rounded,
  ),
  (
    'DAIRY_MILKING',
    'গাভী, দুধ দিচ্ছে',
    'Cow, milking',
    'দুধের গাই',
    'In milk now',
    Icons.water_drop_rounded,
  ),
  (
    'CLOSE_UP',
    'গাভী, বাচ্চা হবে',
    'Cow, calf due',
    'প্রসবের সময় কাছে',
    'Close to calving',
    Icons.pregnant_woman_rounded,
  ),
  (
    'DRY',
    'গাভী, দুধ বন্ধ',
    'Cow, dry',
    'এখন দুধ দিচ্ছে না',
    'Not in milk now',
    Icons.pause_circle_outline_rounded,
  ),
  (
    'GROWING',
    'বাড়ন্ত এঁড়ে',
    'Growing bull',
    'বড় হচ্ছে, মোটাতাজা শুরু হয়নি',
    'Growing, not fattening yet',
    Icons.male_rounded,
  ),
  (
    'BREEDING_BULL',
    'প্রজননের ষাঁড়',
    'Breeding bull',
    'পাল দেওয়ার জন্য রাখা',
    'Kept for breeding',
    Icons.male_rounded,
  ),
  (
    'FATTENING',
    'মোটাতাজা (ফ্যাটেনিং)',
    'Fattening',
    'মাংস বা কোরবানির জন্য',
    'For meat or Qurbani',
    Icons.fitness_center_rounded,
  ),
  (
    'SICK_ISOLATED',
    'অসুস্থ, আলাদা রাখা',
    'Sick, kept apart',
    'সুস্থ হলে আবার দল বদলান',
    'Change it again on recovery',
    Icons.healing_rounded,
  ),
];

/// The farmer's name for a stage; null when the animal has none yet.
String? _farmStageName(String stage, FarmCopy copy) {
  for (final c in _farmStageChoices) {
    if (c.$1 == stage) return copy(c.$2, c.$3);
  }
  return null;
}

/// Sets the animal's sex (when it is not known) and its group. Returns true
/// when anything was saved. Which stages are open comes from the server.
Future<bool> _farmEditStage(
  BuildContext context,
  FarmScope scope,
  String animalId,
) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _FarmStageSheet(scope: scope, animalId: animalId),
  );
  return changed == true;
}

class _FarmStageSheet extends StatefulWidget {
  const _FarmStageSheet({required this.scope, required this.animalId});
  final FarmScope scope;
  final String animalId;

  @override
  State<_FarmStageSheet> createState() => _FarmStageSheetState();
}

class _FarmStageSheetState extends State<_FarmStageSheet> {
  Map<String, dynamic>? animal;
  String? error;
  String? picked;
  bool loading = true;
  bool busy = false;
  bool changed = false;
  bool askSex = false;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;
  String get _path => 'animals/${Uri.encodeComponent(widget.animalId)}';
  String get _sex => FarmJson.text(animal?['sex']);
  bool get _sexKnown => _sex == 'MALE' || _sex == 'FEMALE';
  List<String> get _allowed => [
    for (final s in (animal?['allowedStages'] as List?) ?? const []) '$s',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await scope.api.farm(scope.farmId, 'animals');
      Map<String, dynamic>? found;
      for (final raw in FarmJson.rows(data, 'animals')) {
        if (FarmJson.text(raw['id']) == widget.animalId) found = raw;
      }
      if (!mounted) return;
      setState(() {
        loading = false;
        animal = found;
        if (found == null) {
          error = copy(
            'এই বিভাগে প্রাণীটি পাওয়া যায়নি।',
            'This animal is not in this section.',
          );
          return;
        }
        final now = FarmJson.text(found['stage']);
        final suggested = FarmJson.text(found['suggestedStage']);
        picked = now.isNotEmpty
            ? now
            : suggested.isNotEmpty
            ? suggested
            : null;
        askSex = !_sexKnown;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = _farmFail(e, copy);
      });
    }
  }

  Future<void> _setSex(String sex) async {
    if (busy) return;
    if (sex == _sex) {
      setState(() => askSex = false);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await scope.api.post(scope.farmId, '$_path/sex', {'sex': sex});
      changed = true;
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (mounted) setState(() => error = _farmFail(e, copy));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save() async {
    final stage = picked;
    if (busy || stage == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await scope.api.post(scope.farmId, '$_path/stage', {'stage': stage});
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = _farmFail(e, copy);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final raw = animal;
    final allowed = _allowed;
    return PopScope<bool>(
      canPop: !changed,
      onPopInvokedWithResult: (didPop, _) {
        // A saved sex must still refresh the page behind, even if the group
        // was not chosen.
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('কোন দলে থাকবে?', 'Which group?'),
                style: const TextStyle(
                  fontSize: 21,
                  height: 30 / 21,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
              if (raw != null)
                Text(
                  [
                    FarmJson.text(raw['name'], copy('নামহীন', 'Unnamed')),
                    if (FarmJson.text(raw['tagNumber']).isNotEmpty)
                      FarmJson.text(raw['tagNumber']),
                    if (_farmAnimalMeta(raw, copy).isNotEmpty)
                      _farmAnimalMeta(raw, copy),
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 21 / 14,
                    color: PdColors.muted,
                  ),
                ),
              const SizedBox(height: 12),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (raw != null)
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (askSex) ...[
                          Text(
                            copy('আগে বলুন, এটি কী?', 'First, what is it?'),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: PdColors.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          PdChoiceCard(
                            title: copy('ষাঁড় / এঁড়ে', 'Male'),
                            leading: const PdIconTile(
                              icon: Icons.male_rounded,
                              tone: PdTone.info,
                            ),
                            selected: _sex == 'MALE',
                            onTap: () => _setSex('MALE'),
                          ),
                          const SizedBox(height: 8),
                          PdChoiceCard(
                            title: copy('গাই / বকনা', 'Female'),
                            leading: const PdIconTile(
                              icon: Icons.female_rounded,
                              tone: PdTone.warn,
                            ),
                            selected: _sex == 'FEMALE',
                            onTap: () => _setSex('FEMALE'),
                          ),
                        ] else ...[
                          for (final c in _farmStageChoices)
                            if (allowed.contains(c.$1))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: PdChoiceCard(
                                  title: copy(c.$2, c.$3),
                                  subtitle: copy(c.$4, c.$5),
                                  leading: PdIconTile(
                                    icon: c.$6,
                                    tone: picked == c.$1
                                        ? PdTone.ok
                                        : PdTone.neutral,
                                  ),
                                  trailing: _FarmTick(on: picked == c.$1),
                                  selected: picked == c.$1,
                                  onTap: () => setState(() => picked = c.$1),
                                ),
                              ),
                          Text(
                            copy(
                              'লিঙ্গ ও বয়স অনুযায়ী যে দলগুলো হতে পারে, শুধু সেগুলোই দেখানো হয়েছে।',
                              'Only groups that fit this sex and age are shown.',
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 20 / 13.5,
                              color: PdColors.muted,
                            ),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() => askSex = true),
                            child: Text(
                              copy('লিঙ্গ ভুল? বদলান', 'Wrong sex? Change it'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 21 / 14,
                    color: FarmPalette.errorInk,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (!loading && raw == null)
                PdButton(
                  label: copy('আবার চেষ্টা করুন', 'Try again'),
                  icon: Icons.refresh_rounded,
                  onPressed: _load,
                )
              else if (!askSex)
                PdButton(
                  label: copy('এই দলে রাখুন', 'Put in this group'),
                  icon: Icons.check_rounded,
                  busy: busy,
                  onPressed:
                      loading ||
                          busy ||
                          picked == null ||
                          !allowed.contains(picked)
                      ? null
                      : _save,
                ),
              Center(
                child: TextButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.of(context).pop(changed),
                  child: Text(copy('পরে করব', 'Later')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
