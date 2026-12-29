part of '../../main.dart';

// Helpers shared by the farm pages: server messages, section picking, the
// links out to services that already exist, and the herd/alert boards.

/// The server explains a refusal in Bengali ("আগে প্রাণীর ওজন মাপুন…"). That
/// sentence is more useful than a generic failure, so it is shown when present.
String _farmFail(Object error, FarmCopy copy) {
  if (error is ApiException) {
    if (error.statusCode == 401) {
      return copy('আবার লগইন করুন।', 'Please sign in again.');
    }
    if (RegExp(r'[\u0980-\u09FF]').hasMatch(error.message)) {
      // The server writes Bengali with ASCII digits; show the farmer's own.
      return pdDigits(error.message, bengali: copy.bengali);
    }
    if (error.statusCode == 403) {
      return copy(
        'এই কাজের অনুমতি আপনার নেই।',
        'You are not allowed to do this.',
      );
    }
    if (error.statusCode != null) {
      return copy(
        'তথ্যটি নেওয়া যায়নি (${copy.digits('${error.statusCode}')})।',
        'The server did not accept this (${error.statusCode}).',
      );
    }
  }
  return copy(
    'সংরক্ষণ করা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
    'Could not save. Check the connection and try again.',
  );
}

/// Why a page could not be read. A refusal still speaks for itself; a missing
/// record, a dead server and a route the app is not allowed to call all get
/// their own line, so "check the internet" is never said about any of them.
String _farmLoadFail(Object error, FarmCopy copy) {
  if (error is StateError) {
    return copy(
      'এই বিভাগের তথ্য ঠিকভাবে পাওয়া যায়নি। আবার লগইন করে চেষ্টা করুন।',
      'This section\'s id is missing. Please sign in again and retry.',
    );
  }
  if (error is ArgumentError) {
    return copy(
      'অ্যাপটি এই তথ্য চাইতে পারছে না — অ্যাপটি হালনাগাদ করুন।',
      'The app is not allowed to ask for this — update the app.',
    );
  }
  if (error is ApiException) {
    if (error.statusCode == 401) {
      return copy('আবার লগইন করুন।', 'Please sign in again.');
    }
    if (RegExp(r'[\u0980-\u09FF]').hasMatch(error.message)) {
      return pdDigits(error.message, bengali: copy.bengali);
    }
    if (error.statusCode == 403) {
      return copy(
        'এই তথ্য দেখার অনুমতি আপনার নেই।',
        'You are not allowed to see this.',
      );
    }
    if (error.statusCode == 404) {
      return copy(
        'তথ্যটি সার্ভারে পাওয়া যায়নি।',
        'The server has no such record.',
      );
    }
    if (error.statusCode != null) {
      return copy(
        'সার্ভার উত্তর দিতে পারেনি (${copy.digits('${error.statusCode}')})।',
        'The server could not answer (${error.statusCode}).',
      );
    }
  }
  return copy(
    'সার্ভারে পৌঁছানো যায়নি। ফোনের ইন্টারনেট দেখে আবার চেষ্টা করুন।',
    'Could not reach the server. Check the connection and try again.',
  );
}

void _farmToast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Pages that show the whole account and therefore need no section.
bool _farmNeedsSection(FarmPage page) => switch (page) {
  FarmPage.home ||
  FarmPage.sections ||
  FarmPage.registration ||
  FarmPage.farmSettings ||
  FarmPage.archive ||
  // Lists every section together; each animal opens in its own.
  FarmPage.animalList ||
  FarmPage.reports ||
  FarmPage.feedStock ||
  FarmPage.feedLibrary ||
  FarmPage.customFeed ||
  FarmPage.alerts => false,
  _ => true,
};

/// Pages that only make sense for a cattle section.
bool _farmCattleOnly(FarmPage page) => switch (page) {
  FarmPage.rationHub ||
  FarmPage.groupRations ||
  FarmPage.rationChecker ||
  FarmPage.groupCheck ||
  FarmPage.milkCalves => true,
  _ => false,
};

/// "গরুর খামার" under a section called "ডেইরি"; null when it adds nothing.
String? _farmSectionKind(FarmSectionInfo section, FarmCopy copy) {
  final kind = FarmJson.map(section.raw['kind']);
  final label = FarmJson.text(copy.bengali ? kind['labelBn'] : kind['labelEn']);
  return label.isEmpty || label == section.name(copy.language) ? null : label;
}

/// Asks which section a page is for. Used only when the farm has several and
/// "all sections" is selected, so nothing is read from or written to a section
/// the user did not choose.
Future<FarmSectionInfo?> _farmPickSection(
  BuildContext context,
  FarmScope scope, {
  List<FarmSectionInfo>? sections,
}) {
  final copy = scope.copy;
  return showModalBottomSheet<FarmSectionInfo>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              copy('কোন বিভাগ?', 'Which section?'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: FarmPalette.ink,
              ),
            ),
            const SizedBox(height: 12),
            for (final section in sections ?? scope.site.activeSections)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FarmRow(
                  leading: const FarmIconTile(
                    icon: Icons.grid_view_outlined,
                    tone: FarmTone.primary,
                  ),
                  title: section.name(scope.controller.language),
                  subtitle: _farmSectionKind(section, copy),
                  onTap: () => Navigator.of(sheetContext).pop(section),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void _farmOpenDoctors(BuildContext context, FarmScope scope) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorDirectory(
          language: scope.controller.language,
          api: scope.controller.authApi,
        ),
      ),
    );

/// The provider map already lists AI technicians and starts the booking.
void _farmOpenTechnicians(
  BuildContext context,
  FarmScope scope,
  String? animalId,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (mapContext) => NearbyProviderScreen(
      language: scope.controller.language,
      api: scope.controller.authApi,
      animalId: animalId,
      onOpenProvider: (provider) => Navigator.of(mapContext).push(
        MaterialPageRoute<void>(
          builder: (_) => NearbyProviderDetailsScreen(
            api: scope.controller.authApi,
            language: scope.controller.language,
            kind: provider['kind']?.toString() ?? 'AI_TECHNICIAN',
            providerId: provider['id']?.toString() ?? '',
            animalId: animalId,
          ),
        ),
      ),
    ),
  ),
);

/// Opens the ration wizard with this animal already chosen.
Future<void> _farmOpenRation(
  BuildContext context,
  FarmScope scope,
  String animalId,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => RationFlow(
      api: RationApi(scope.controller.authApi),
      session: scope.controller,
      userId: () => scope.controller.user?.id,
      tr: (bn, en) => _authCopy(scope.controller.language, bn, en),
      farmId: scope.farmId,
      onReady: (controller) async {
        for (final animal in controller.animals) {
          if (animal['id'] == animalId) {
            await controller.chooseAnimal(animal);
            return;
          }
        }
      },
    ),
  ),
);

/// Where an alert leads. `target` is the server's own screen key.
FarmPage _farmAlertPage(String target) => switch (target) {
  'tasks' => FarmPage.tasks,
  'approvals' => FarmPage.approvals,
  'daily' => FarmPage.dailyUpdate,
  'payroll' => FarmPage.payroll,
  'close' => FarmPage.dayClose,
  'care' => FarmPage.health,
  _ => FarmPage.alerts,
};

/// Care counts for the chosen section, or for the whole farm.
Map<String, dynamic> _farmCareOf(
  FarmScope scope,
  Map<String, dynamic> overview,
) {
  if (scope.section != null) {
    for (final row in FarmJson.rows(overview, 'sections')) {
      if (row['farmId'] == scope.section!.id && row['care'] is Map) {
        return FarmJson.map(row['care']);
      }
    }
  }
  return FarmJson.map(overview['care']);
}

/// A milk reminder makes no sense for a section that does not milk (a
/// fattening or layer section), so it is left out.
bool _farmAlertFits(FarmScope scope, Map<String, dynamic> raw) {
  if (FarmJson.text(raw['code']) != 'MILK_MISSING') return true;
  final section = scope.site.activeSections
      .where((s) => s.id == FarmJson.text(raw['farmId']))
      .firstOrNull;
  return section == null || farmQuickFor(section).contains(FarmQuick.milk);
}

/// Server alerts plus one row for care that is late or due today.
List<Map<String, dynamic>> _farmAlertRows(
  FarmScope scope,
  Map<String, dynamic> overview,
) {
  final copy = scope.copy;
  final care = _farmCareOf(scope, overview);
  final late = FarmJson.integer(care['late']) ?? 0;
  final due = FarmJson.integer(care['due']) ?? 0;
  final sectionId = scope.section?.id;
  return [
    if (late > 0)
      {
        'title': copy(
          '${copy.digits('$late')}টি টিকা বা কৃমিনাশক দেরি হয়েছে',
          '$late vaccine or deworming doses are late',
        ),
        'target': 'care',
        'tone': 'error',
        'icon': 'vaccine',
      },
    if (due > 0)
      {
        'title': copy(
          '${copy.digits('$due')}টি টিকা বা কৃমিনাশক আজ করণীয়',
          '$due vaccine or deworming doses are due today',
        ),
        'target': 'care',
        'tone': 'warn',
        'icon': 'vaccine',
      },
    for (final raw in FarmJson.rows(overview, 'alerts'))
      if ((sectionId == null ||
              FarmJson.text(raw['farmId']).isEmpty ||
              FarmJson.text(raw['farmId']) == sectionId) &&
          _farmAlertFits(scope, raw))
        raw,
  ];
}

Future<void> _farmOpenAlert(
  BuildContext context,
  FarmScope scope,
  Map<String, dynamic> raw,
) {
  final farmId = FarmJson.text(raw['farmId']);
  final section = scope.site.activeSections
      .where((s) => s.id == farmId)
      .firstOrNull;
  return FarmNav.open(
    context,
    section == null ? scope : scope.withSection(section),
    _farmAlertPage(FarmJson.text(raw['target'])),
  );
}

class FarmAlertsPage extends StatelessWidget {
  const FarmAlertsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('সতর্কতা', 'Alerts'),
      subtitle: copy(
        'কাজ, অনুমোদন, দুধ ও সূচি',
        'Tasks, approvals, milk, care',
      ),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.route('GET', '/site/overview'),
          builder: (data, reload) {
            final rows = _farmAlertRows(scope, data);
            if (rows.isEmpty) {
              return FarmEmpty(
                title: copy('এখন কোনো সতর্কতা নেই', 'No alerts right now'),
                body: copy(
                  'কাজ, অনুমোদন, দুধ বা সূচিতে জরুরি কিছু পাওয়া যায়নি।',
                  'Nothing urgent in tasks, approvals, milk or care.',
                ),
                icon: Icons.notifications_none,
              );
            }
            return Column(
              children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _FarmAlertRow(
                      scope: scope,
                      item: FarmItem(raw),
                      onAction: () async {
                        await _farmOpenAlert(context, scope, raw);
                        reload();
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

enum FarmHerdFocus { weight, breeding }

/// The herd seen through one question: whose weight is due, or who is pregnant.
class FarmHerdFocusPage extends StatelessWidget {
  const FarmHerdFocusPage({
    required this.scope,
    required this.focus,
    super.key,
  });
  final FarmScope scope;
  final FarmHerdFocus focus;

  bool get _weight => focus == FarmHerdFocus.weight;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: _weight
          ? copy('ওজন', 'Weight')
          : copy('প্রজনন ও গর্ভ', 'Breeding & pregnancy'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'herd-status'),
          builder: (data, reload) {
            final all = FarmJson.rows(data, 'animals');
            final rows = _weight
                ? all
                : all
                      .where((r) => FarmJson.text(r['sex']) == 'FEMALE')
                      .toList();
            if (rows.isEmpty) {
              return FarmEmpty(
                title: _weight
                    ? copy('কোনো প্রাণী নেই', 'No animals')
                    : copy(
                        'এই বিভাগে স্ত্রী প্রাণী নেই',
                        'No female animals in this section',
                      ),
                icon: Icons.pets_outlined,
              );
            }
            final groups = _weight
                ? [
                    (copy('ওজন নেই', 'No weight'), 'MISSING', FarmTone.error),
                    (
                      copy('আবার মাপতে হবে', 'Weigh again'),
                      'STALE',
                      FarmTone.warn,
                    ),
                    (copy('ঠিক আছে', 'Up to date'), 'OK', FarmTone.primary),
                  ]
                : [
                    (copy('গর্ভবতী', 'Pregnant'), 'YES', FarmTone.primary),
                    (copy('গর্ভবতী নয়', 'Not pregnant'), 'NO', FarmTone.info),
                    (copy('জানা নেই', 'Not known'), 'UNKNOWN', FarmTone.warn),
                  ];
            String keyOf(Map<String, dynamic> r) => _weight
                ? FarmJson.text(r['weightStatus'], 'MISSING')
                : switch (r['pregnant']) {
                    true => 'YES',
                    false => 'NO',
                    _ => 'UNKNOWN',
                  };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final group in groups)
                  if (rows.any((r) => keyOf(r) == group.$2)) ...[
                    FarmSectionHead(
                      title:
                          '${group.$1} (${copy.digits('${rows.where((r) => keyOf(r) == group.$2).length}')})',
                    ),
                    for (final raw in rows.where((r) => keyOf(r) == group.$2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FarmRow(
                          leading: _FarmAnimalAvatar(
                            controller: scope.controller,
                            path: FarmJson.optional(raw['photoUrl']),
                          ),
                          title: FarmJson.text(
                            raw['name'],
                            copy('প্রাণী', 'Animal'),
                          ),
                          subtitle: _line(raw, copy),
                          trailing: _weight
                              ? TextButton(
                                  onPressed: () async {
                                    await FarmNav.open(
                                      context,
                                      scope,
                                      FarmPage.weightEntry,
                                      animalId: FarmJson.text(raw['id']),
                                    );
                                    reload();
                                  },
                                  child: Text(copy('ওজন লিখুন', 'Record')),
                                )
                              : FarmChip(label: group.$1, tone: group.$3),
                          onTap: () async {
                            await FarmNav.open(
                              context,
                              scope,
                              _weight
                                  ? FarmPage.animalProfile
                                  : FarmPage.animalBreeding,
                              animalId: FarmJson.text(raw['id']),
                            );
                            reload();
                          },
                        ),
                      ),
                    const SizedBox(height: 8),
                  ],
              ],
            );
          },
        ),
      ],
    );
  }

  String _line(Map<String, dynamic> raw, FarmCopy copy) {
    final kg = FarmJson.number(raw['weightKg']);
    final age = FarmJson.integer(raw['weightAgeDays']);
    final conceived = FarmJson.text(raw['conceptionDate']);
    final breeding = FarmJson.map(raw['breeding']);
    return [
      if (FarmJson.text(raw['tagNumber']).isNotEmpty)
        copy(
          'ট্যাগ ${copy.digits(FarmJson.text(raw['tagNumber']))}',
          'Tag ${FarmJson.text(raw['tagNumber'])}',
        ),
      if (_weight && kg != null)
        '${copy.digits(_farmNumber(kg))} ${copy('কেজি', 'kg')}',
      if (_weight && age != null)
        age == 0
            ? copy('আজ মাপা', 'today')
            : copy('${copy.digits('$age')} দিন আগে', '$age days ago'),
      if (!_weight) _stageLabel(FarmJson.text(raw['stage']), copy),
      if (!_weight && conceived.isNotEmpty)
        copy(
          'গর্ভ ${copy.date(conceived)}',
          'Conceived ${copy.date(conceived)}',
        ),
      // Dates come from the server's breed rules (draft until a vet reviews them).
      if (!_weight && FarmJson.text(breeding['expectedCalvingDate']).isNotEmpty)
        copy(
          'প্রসব আনুমানিক ${copy.date(FarmJson.text(breeding['expectedCalvingDate']))}',
          'Calving about ${copy.date(FarmJson.text(breeding['expectedCalvingDate']))}',
        ),
      if (!_weight && FarmJson.text(breeding['dryOffDate']).isNotEmpty)
        copy(
          'শুকানো ${copy.date(FarmJson.text(breeding['dryOffDate']))}',
          'Dry off ${copy.date(FarmJson.text(breeding['dryOffDate']))}',
        ),
      if (!_weight && FarmJson.flag(breeding['pregnancyCheckDue']))
        copy('গর্ভ পরীক্ষা বাকি', 'Pregnancy check due'),
      if (!_weight && breeding['breedingAgeReached'] == true)
        copy('প্রজননের বয়স হয়েছে', 'Old enough to breed'),
    ].join(' · ');
  }
}

/// Round animal photo; falls back to the paw icon when there is none.
class _FarmAnimalAvatar extends StatefulWidget {
  const _FarmAnimalAvatar({required this.controller, required this.path});
  final AppController controller;
  final String? path;

  @override
  State<_FarmAnimalAvatar> createState() => _FarmAnimalAvatarState();
}

class _FarmAnimalAvatarState extends State<_FarmAnimalAvatar> {
  // One download per photo while the app runs: lists rebuild often.
  static final _cache = <String, Future<Uint8List?>>{};
  late Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() {
    final path = widget.path;
    if (path == null) return Future.value();
    if (_cache.length > 200) _cache.clear();
    return _cache.putIfAbsent(path, () async {
      try {
        final bytes = await widget.controller.authApi.animalPhoto(path);
        if (bytes == null) unawaited(_cache.remove(path));
        return bytes;
      } catch (_) {
        unawaited(_cache.remove(path));
        return null;
      }
    });
  }

  @override
  void didUpdateWidget(covariant _FarmAnimalAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _image = _load();
  }

  Widget get _fallback =>
      FarmIconTile(icon: Icons.pets_outlined, tone: FarmTone.primary, size: 44);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _image,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) return _fallback;
      return ClipOval(
        child: Image.memory(
          bytes,
          width: 44,
          height: 44,
          cacheWidth: 132,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback,
        ),
      );
    },
  );
}

/// Lets the owner take or pick a photo and uploads it as proof of a dose.
Future<String?> _farmPickProof(FarmScope scope) async {
  final result = await const MethodChannel('pranidoctor/photo')
      .invokeMapMethod<String, dynamic>('pick');
  if (result == null ||
      result['bytes'] is! Uint8List ||
      result['mime'] is! String) {
    return null;
  }
  return scope.controller.authApi.uploadDoseProof(
    result['bytes'] as Uint8List,
    result['mime'] as String,
  );
}

/// One dose waiting to be recorded, taken from the animal's own plan.
List<Map<String, dynamic>> _farmOpenDoses(Map<String, dynamic> data) => [
  for (final item in FarmJson.rows(FarmJson.map(data['plan'] ?? data), 'items'))
    if (FarmJson.text(item['state']).toUpperCase() != 'DONE') item,
];

/// Closes one deworming dose. The server keeps every safety gate: the photo,
/// the medicine, the current weight and the animal's health today.
Future<void> _farmSaveDeworm(
  FarmScope scope,
  String animalId, {
  required String? itemId,
  required String? proofId,
  String? productId,
  String? typedName,
}) => itemId == null
    // Nothing is scheduled: keep it as history, not as a completed dose.
    ? scope.api.route('POST', '/deworming/animals/$animalId/history', {
        'dateKey': _planToday(),
        'typedName': ?typedName,
      })
    : scope.api.route('POST', '/care/animals/$animalId/tasks/complete', {
        'taskId': 'DEWORM:$itemId',
        'proofUploadId': ?proofId,
        'productId': ?productId,
        'typedName': ?typedName,
      });

Future<void> _farmSaveVaccine(
  FarmScope scope,
  String animalId,
  Map<String, dynamic> item, {
  String? batchNo,
  String? givenBy,
  String? typedName,
}) => scope.api.route('POST', '/vaccination/animals/$animalId/events', {
  'diseaseCode': FarmJson.text(item['diseaseCode']),
  'administeredOnKey': _planToday(),
  'datePrecision': 'EXACT',
  if (FarmJson.integer(item['doseNo']) != null)
    'doseNo': FarmJson.integer(item['doseNo']),
  if ((batchNo ?? '').isNotEmpty) 'batchNo': batchNo,
  if ((givenBy ?? '').isNotEmpty) 'administeredByName': givenBy,
  if ((typedName ?? '').isNotEmpty) 'ownerTypedName': typedName,
});

/// Photo and confirmation asked before a deworming dose is closed.
class _FarmDoseProof extends StatelessWidget {
  const _FarmDoseProof({
    required this.scope,
    required this.hasPhoto,
    required this.busy,
    required this.confirmed,
    required this.onPick,
    required this.onConfirm,
  });
  final FarmScope scope;
  final bool hasPhoto;
  final bool busy;
  final bool confirmed;
  final VoidCallback onPick;
  final ValueChanged<bool> onConfirm;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmButton(
          label: busy
              ? copy('ছবি উঠছে…', 'Uploading…')
              : hasPhoto
              ? copy('ছবি যোগ হয়েছে — বদলান', 'Photo added — change')
              : copy('ওষুধের ছবি দিন *', 'Add a photo of the medicine *'),
          icon: hasPhoto
              ? Icons.check_circle_outline
              : Icons.photo_camera_outlined,
          kind: FarmButtonKind.outline,
          onPressed: busy ? null : onPick,
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: () => onConfirm(!confirmed),
          child: Row(
            children: [
              Checkbox(
                value: confirmed,
                onChanged: (v) => onConfirm(v ?? false),
                activeColor: FarmPalette.primary,
              ),
              Expanded(
                child: Text(
                  copy(
                    'আমি লেবেল দেখে ওষুধ খাইয়েছি',
                    'I read the label and gave the medicine',
                  ),
                  style: const TextStyle(fontSize: 14, color: FarmPalette.ink),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Today's sittings with the feeds and amounts the server worked out.
class _FarmMealCards extends StatelessWidget {
  const _FarmMealCards({required this.scope, required this.care});
  final FarmScope scope;
  final Map<String, dynamic> care;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final today = FarmJson.text(care['todayKey']);
    final meals = [
      for (final bucket in FarmJson.rows(care, 'buckets'))
        for (final task in FarmJson.rows(bucket, 'tasks'))
          if (FarmJson.text(task['kind']) == 'FEED' &&
              FarmJson.text(task['dueKey']) == today)
            ...FarmJson.rows(task, 'feedMeals'),
    ];
    if (meals.isEmpty) {
      return FarmEmpty(
        title: copy('আজকের বেলাভাগ নেই', 'No sittings for today'),
        body: copy(
          'চালু রেশন থাকলে সকাল, দুপুর ও সন্ধ্যার খাবার এখানে আসবে।',
          'With an active ration, each sitting of the day appears here.',
        ),
        icon: Icons.schedule,
      );
    }
    return Column(
      children: [
        for (final meal in meals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FarmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    FarmJson.text(meal['labelBn'], copy('খাবার', 'Meal')),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: FarmPalette.ink,
                    ),
                  ),
                  if (FarmJson.text(meal['fromBn']).isNotEmpty)
                    Text(
                      '${FarmJson.text(meal['fromBn'])}–${FarmJson.text(meal['toBn'])}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: FarmPalette.muted,
                      ),
                    ),
                  const SizedBox(height: 4),
                  for (final item in FarmJson.rows(meal, 'items'))
                    FarmKeyValue(
                      label: FarmJson.text(item['nameBn']),
                      value: _farmKgText(copy, item['kg']),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
