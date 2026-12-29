part of '../../main.dart';

String _careEngineName(AppController c, dynamic engine) => switch (engine) {
  'VACCINE' => _planCopy(c, 'টিকা পরিকল্পনা', 'Vaccination plan'),
  'DEWORM' => _planCopy(c, 'কৃমিনাশক পরিকল্পনা', 'Deworming plan'),
  'FEED' => _planCopy(c, 'খাবারের পরিকল্পনা', 'Feed plan'),
  _ => _planCopy(c, 'পরিকল্পনা', 'Plan'),
};

String _careSetupStatus(AppController c, dynamic status) => switch (status) {
  'NEEDS_ANSWERS' => _planCopy(c, 'তথ্য প্রয়োজন', 'Needs information'),
  'WAITING_VET' => _planCopy(c, 'চিকিৎসকের অপেক্ষায়', 'Awaiting vet review'),
  'NOT_STARTED' => _planCopy(c, 'শুরু হয়নি', 'Not started'),
  'ACTIVE' => _planCopy(c, 'চালু', 'Active'),
  _ => _planCopy(c, 'পাওয়া যাচ্ছে না', 'Unavailable'),
};

String _identifierName(AppController c, dynamic kind) => switch (kind) {
  'EAR_TAG' => _planCopy(c, 'কানের ট্যাগ', 'Ear tag'),
  'RFID' => _planCopy(c, 'আরএফআইডি', 'RFID'),
  'FARM_CODE' => _planCopy(c, 'খামারের কোড', 'Farm code'),
  _ => _planCopy(c, 'অন্যান্য', 'Other'),
};

String _reproName(AppController c, dynamic event) => switch (event) {
  'HEAT' => _planCopy(c, 'হিট দেখা গেছে', 'Heat observed'),
  'PREGNANCY_CONFIRMED' => _planCopy(c, 'গর্ভ নিশ্চিত', 'Pregnancy confirmed'),
  'PREGNANCY_LOST' => _planCopy(c, 'গর্ভ নষ্ট', 'Pregnancy lost'),
  'CALVED' => _planCopy(c, 'বাচ্চা প্রসব', 'Calved'),
  'MILKING_STARTED' => _planCopy(c, 'দুধ দেওয়া শুরু', 'Milking started'),
  'DRY_OFF' => _planCopy(c, 'দুধ দেওয়া বন্ধ', 'Dry off'),
  _ => _planCopy(c, 'জানি না', 'Unknown'),
};

String _planUuid() {
  final random = math.Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}

class _AnimalPhoto extends StatefulWidget {
  const _AnimalPhoto({required this.controller, required this.path});
  final AppController controller;
  final String? path;
  @override
  State<_AnimalPhoto> createState() => _AnimalPhotoState();
}

class _AnimalPhotoState extends State<_AnimalPhoto> {
  late Future<Uint8List?> image = load();
  Future<Uint8List?> load() async {
    try {
      return widget.path == null
          ? null
          : await widget.controller.authApi.animalPhoto(widget.path!);
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant _AnimalPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) image = load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: image,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) {
        return Icon(
          Icons.pets_outlined,
          size: 48,
          color: Theme.of(context).colorScheme.primary,
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.memory(
          bytes,
          width: double.infinity,
          height: 160,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.pets_outlined, size: 48),
        ),
      );
    },
  );
}

class AnimalProfileScreen extends StatelessWidget {
  const AnimalProfileScreen({
    required this.controller,
    required this.animalId,
    this.farmId,
    super.key,
  });
  final AppController controller;
  final String animalId;
  final String? farmId;
  String tr(String bn, String en) => _planCopy(controller, bn, en);
  String get animalPath => '/animals/${_planId(animalId)}';
  String farmPath(String path) =>
      _planPath(farmId!, 'animals/${_planId(animalId)}/$path');

  Future<void> _write(
    BuildContext context,
    String method,
    String path,
    _PlanData? body,
    VoidCallback reload, {
    bool confirm = false,
  }) async {
    if (confirm &&
        !await _planConfirm(
          context,
          controller,
          tr('পরিবর্তন নিশ্চিত করুন', 'Confirm change'),
        )) {
      return;
    }
    if (!context.mounted) return;
    await _planAction(context, controller, reload, () async {
      await controller.authApi.planningRequest(method, path, body: body);
    });
  }

  Future<void> _edit(
    BuildContext context,
    _PlanData a,
    VoidCallback reload,
  ) async {
    final form = await _planForm(
      context,
      controller,
      tr('পরিচয় সম্পাদনা', 'Edit identity'),
      [
        _PlanField(
          'name',
          tr('নাম (ঐচ্ছিক)', 'Name (optional)'),
          initial: _planText(a['name']),
        ),
        _PlanField(
          'sex',
          tr('লিঙ্গ', 'Sex'),
          initial: _planText(a['sex']),
          options: {
            'UNKNOWN': tr('জানি না', 'Unknown'),
            'MALE': tr('পুরুষ', 'Male'),
            'FEMALE': tr('মাদি', 'Female'),
          },
        ),
        _PlanField(
          'color',
          tr('রং (ঐচ্ছিক)', 'Color (optional)'),
          initial: _planText(a['color']),
        ),
        _PlanField(
          'breedNote',
          tr('জাত (ঐচ্ছিক)', 'Breed note (optional)'),
          initial: _planText(a['breedNote']),
        ),
        _PlanField(
          'birth',
          tr('জন্মতারিখ (YYYY-MM-DD)', 'Birth date (YYYY-MM-DD)'),
          initial: _planText(a['dateOfBirth']).split('T').first,
        ),
        _PlanField(
          'notes',
          tr('নোট (ঐচ্ছিক)', 'Notes (optional)'),
          initial: _planText(a['notes']),
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    final birth = form.remove('birth');
    final oldBirth = _planText(a['dateOfBirth']).split('T').first;
    await _write(context, 'PATCH', animalPath, {
      ...form,
      if (form['sex']!.isEmpty) 'sex': 'UNKNOWN',
      if (birth != null && birth.isNotEmpty && birth != oldBirth)
        'dateOfBirth': birth,
    }, reload);
  }

  Future<void> _addId(BuildContext context, VoidCallback reload) async {
    final form = await _planForm(
      context,
      controller,
      tr('পরিচয় নম্বর যোগ', 'Add identifier'),
      [
        _PlanField(
          'kind',
          tr('পরিচয়ের ধরন', 'Identifier type'),
          required: true,
          options: {
            for (final k in ['EAR_TAG', 'RFID', 'FARM_CODE', 'OTHER'])
              k: _identifierName(controller, k),
          },
        ),
        _PlanField(
          'value',
          tr('পরিচয় নম্বর', 'Identifier value'),
          required: true,
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    await _write(context, 'POST', '$animalPath/identifiers', {...form}, reload);
  }

  Future<void> _addPhoto(BuildContext context, VoidCallback reload) async {
    final form = await _planForm(
      context,
      controller,
      tr('ছবির দিক', 'Photo angle'),
      [
        _PlanField(
          'angle',
          tr('দিক', 'Angle'),
          required: true,
          options: {
            'LEFT': tr('বাম', 'Left'),
            'RIGHT': tr('ডান', 'Right'),
            'FRONT': tr('সামনে', 'Front'),
            'REAR': tr('পেছনে', 'Rear'),
            'OTHER': tr('অন্যান্য', 'Other'),
          },
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    await _planAction(context, controller, reload, () async {
      final result = await const MethodChannel('pranidoctor/photo')
          .invokeMapMethod<String, dynamic>('pick');
      if (result == null ||
          result['bytes'] is! Uint8List ||
          result['mime'] is! String) {
        throw const FormatException('No photo selected.');
      }
      final id = await controller.authApi.uploadAnimalPhoto(
        result['bytes'] as Uint8List,
        result['mime'] as String,
      );
      await controller.authApi.planningRequest(
        'POST',
        '$animalPath/photos',
        body: {
          'photo': {'angle': form['angle'], 'mediaAssetId': id},
        },
      );
    });
  }

  Future<void> _weight(BuildContext context, VoidCallback reload) async {
    final form = await _planForm(
      context,
      controller,
      tr('ওজন লিখুন', 'Record weight'),
      [
        _PlanField(
          'kg',
          tr('মাপা ওজন (কেজি)', 'Measured weight (kg)'),
          number: true,
          required: true,
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    final kg = _feedNumber(form['kg']!)!;
    await _planAction(context, controller, reload, () async {
      try {
        await controller.authApi.animalWeight(animalId, knownKg: kg);
      } on ApiException catch (e) {
        if (e.code != 'WEIGHT_JUMP' || !context.mounted) rethrow;
        if (!await _planConfirm(
          context,
          controller,
          tr('ওজনের পরিবর্তন যাচাই করুন', 'Verify the weight change'),
        )) {
          rethrow;
        }
        await controller.authApi.confirmAnimalWeight(animalId, kg);
      }
    });
  }

  Future<void> _stage(
    BuildContext context,
    List<dynamic> allowed,
    String role,
    VoidCallback reload,
  ) async {
    final form = await _planForm(
      context,
      controller,
      tr('শ্রেণি পরিবর্তন', 'Change stage'),
      [
        _PlanField(
          'stage',
          tr('শ্রেণি', 'Stage'),
          required: true,
          options: {
            for (final s in allowed) s.toString(): _stageName(controller, s),
          },
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    if (role == 'OWNER') {
      await _write(
        context,
        'POST',
        farmPath('stage'),
        {'stage': form['stage']},
        reload,
        confirm: true,
      );
    } else {
      await _write(
        context,
        'POST',
        _planPath(farmId!, 'requests'),
        {
          'kind': 'STAGE_CHANGE',
          'animalId': animalId,
          'payload': {'stage': form['stage']},
        },
        reload,
        confirm: true,
      );
    }
  }

  void _findAiTechnician(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NearbyProviderScreen(
          language: controller.language,
          api: controller.authApi,
          animalId: animalId,
        ),
      ),
    );
  }

  /// The genetics behind one completed service: bull code and name, breed, and the pedigree line the certificate
  /// carries. Only the farmer's own animal's service appears here, and nothing about the technician or the company.
  Widget _aiServiceSummary(
    BuildContext context,
    Map<String, dynamic> followUp,
  ) {
    final bull = _planMap(followUp['bull']);
    final code = _planText(bull['code']);
    final name = _planText(bull['name']);
    final breed = _planText(followUp['breed'], _planText(bull['breed']));
    final date = _planText(followUp['serviceDate']).split('T').first;
    final straws = followUp['straws'];
    final head = [
      if (date.isNotEmpty) date,
      if (code.isNotEmpty) '${tr('ষাঁড়', 'Bull')} $code',
      if (name.isNotEmpty) name,
      if (breed.isNotEmpty) breed,
      if (straws != null)
        '${_planDigits(controller, straws)} ${tr('স্ট্র', 'straws')}',
    ].join(' · ');
    final pedigree = [
      if (_planText(bull['sire']).isNotEmpty)
        '${tr('পিতা', 'Sire')} ${_planText(bull['sire'])}',
      if (_planText(bull['dam']).isNotEmpty)
        '${tr('মাতা', 'Dam')} ${_planText(bull['dam'])}',
      if (_planText(bull['grandsire']).isNotEmpty)
        '${tr('দাদা', 'Grandsire')} ${_planText(bull['grandsire'])}',
    ].join(' · ');
    if (head.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(head, style: Theme.of(context).textTheme.bodyMedium),
          if (pedigree.isNotEmpty)
            Text(pedigree, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  void _optionalAiFollowUp(
    BuildContext context,
    Map<String, dynamic> followUp,
    VoidCallback reload,
  ) async {
    final pregnancyDate = followUp['pregnancyCheckDate'];
    final serviceDate = followUp['serviceDate'];
    if (pregnancyDate == null && serviceDate == null) return;
    final choice = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('ঐচ্ছিক প্রজনন নথি', 'Optional reproduction record')),
        content: Text(
          pregnancyDate != null
              ? tr(
                  'গর্ভধারণ পরীক্ষার ফল লিখবেন?',
                  'Log pregnancy-check result?',
                )
              : tr(
                  'প্রজনন করানো হয়েছে হিসেবে নথিভুক্ত করবেন?',
                  'Record as inseminated?',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('এখন নয়', 'Skip')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('নথিভুক্ত করুন', 'Record')),
          ),
        ],
      ),
    );
    if (choice != true || !context.mounted) return;
    final event = pregnancyDate != null ? 'PREGNANCY_CONFIRMED' : 'INSEMINATED';
    await _write(context, 'POST', farmPath('reproduction'), {
      'event': event,
      'date': (pregnancyDate ?? serviceDate).toString().split('T').first,
      'requestId': _planUuid(),
    }, reload);
  }

  Future<void> _reproduction(BuildContext context, VoidCallback reload) async {
    final form = await _planForm(
      context,
      controller,
      tr('প্রজনন ঘটনা', 'Reproductive event'),
      [
        _PlanField(
          'event',
          tr('নিশ্চিত ঘটনা', 'Confirmed event'),
          required: true,
          options: {
            for (final e in [
              'HEAT',
              'INSEMINATED',
              'PREGNANCY_CONFIRMED',
              'PREGNANCY_LOST',
              'CALVED',
              'MILKING_STARTED',
              'DRY_OFF',
            ])
              e: _reproName(controller, e),
          },
        ),
        _PlanField(
          'date',
          tr('ঘটনার তারিখ (YYYY-MM-DD)', 'Event date (YYYY-MM-DD)'),
          initial: _planToday(),
          required: true,
        ),
      ],
    );
    if (form == null || !context.mounted) return;
    String? calfId;
    if (form['event'] == 'CALVED' && farmId != null) {
      final sessionOwner = controller.user?.id;
      try {
        final rows = _planRows(
          (await controller.authApi.planningRequest(
            'GET',
            _planPath(farmId!, 'animals'),
          ))['animals'],
        );
        if (!context.mounted) return;
        final link = await _planForm(
          context,
          controller,
          tr('বাছুর যুক্ত করুন', 'Link a calf'),
          [
            _PlanField(
              'calf',
              tr('নিবন্ধিত বাছুর (ঐচ্ছিক)', 'Registered calf (optional)'),
              options: {
                for (final a in rows)
                  if (a['id'] != animalId &&
                      (a['stage'] == null || a['stage'] == 'CALF'))
                    a['id'].toString(): _planText(
                      a['name'],
                      _planText(a['tagNumber'], a['id'].toString()),
                    ),
              },
            ),
          ],
        );
        if (link == null || !context.mounted) return;
        if (link['calf']!.isNotEmpty) calfId = link['calf'];
      } catch (error) {
        await controller.expireSessionFor(sessionOwner, error);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr('বাছুরের তালিকা আনা যায়নি।', 'Could not load calves.'),
              ),
            ),
          );
        }
        return;
      }
    }
    if (!context.mounted) return;
    await _write(
      context,
      'POST',
      farmPath('reproduction'),
      {
        'event': form['event'],
        'date': form['date'],
        'requestId': _planUuid(),
        'calfId': ?calfId,
      },
      reload,
      confirm: true,
    );
  }

  Future<void> _setupCare(
    BuildContext context,
    String? speciesCode,
    VoidCallback reload,
  ) async {
    final choice = await _planForm(
      context,
      controller,
      tr('পরিচর্যা সেটআপ', 'Care setup'),
      [
        _PlanField(
          'kind',
          tr('পরিচর্যার ধরন', 'Care type'),
          required: true,
          options: {
            'vaccination': tr('টিকা', 'Vaccination'),
            'deworming': tr('কৃমিনাশক', 'Deworming'),
          },
        ),
      ],
    );
    if (choice == null || !context.mounted) return;
    final kind = choice['kind']!;
    final owner = controller.user?.id;
    try {
      final path = '/$kind/animals/${_planId(animalId)}/setup';
      final setup = await controller.authApi.planningRequest('GET', path);
      final groups = <String, String>{};
      if (kind == 'vaccination' && speciesCode != null) {
        final catalog = await controller.authApi.planningRequest(
          'GET',
          '/vaccination/groups?unit=ANIMAL',
        );
        for (final group in _planRows(catalog['groups'])) {
          if (group['speciesCode'] == speciesCode) {
            groups[group['code'].toString()] = _registryLabel(
              group,
              controller.language,
            );
          }
        }
      }
      if (!context.mounted || owner != controller.user?.id) return;
      final currentGroup = setup['groupCode']?.toString();
      final form = await _planForm(
        context,
        controller,
        tr('পরিচর্যার তথ্য', 'Care settings'),
        [
          if (groups.isNotEmpty)
            _PlanField(
              'groupCode',
              tr('প্রাণীর দল (ঐচ্ছিক)', 'Animal group (optional)'),
              initial: groups.containsKey(currentGroup) ? currentGroup! : '',
              options: groups,
            ),
          _PlanField(
            'historyDeclaration',
            tr('আগের পরিচর্যার তথ্য', 'Previous care history'),
            initial: _planText(setup['historyDeclaration']),
            required: true,
            options: {
              'NONE_GIVEN': tr('দেওয়া হয়নি', 'None given'),
              'SOME_GIVEN': tr('আগে দেওয়া হয়েছে', 'Some given'),
              'UNKNOWN': tr('জানি না', 'Unknown'),
            },
          ),
        ],
      );
      if (form == null || !context.mounted || owner != controller.user?.id) {
        return;
      }
      await _write(
        context,
        'PUT',
        path,
        {
          'historyDeclaration': form['historyDeclaration'],
          if ((form['groupCode'] ?? '').isNotEmpty)
            'groupCode': form['groupCode'],
        },
        reload,
        confirm: true,
      );
    } catch (error) {
      await controller.expireSessionFor(owner, error);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'পরিচর্যার তথ্য আনা যায়নি। আবার চেষ্টা করুন।',
              'Could not load care settings. Please retry.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _recordCare(BuildContext context, VoidCallback reload) async {
    final choice = await _planForm(
      context,
      controller,
      tr('নথি যোগ', 'Add record'),
      [
        _PlanField(
          'kind',
          tr('নথির ধরন', 'Record type'),
          required: true,
          options: {
            'VACCINE': tr('দেওয়া টিকা', 'Vaccination given'),
            'DEWORM': tr('দেওয়া কৃমিনাশক', 'Deworming given'),
            'HEALTH': tr('স্বাস্থ্য পর্যবেক্ষণ', 'Health observation'),
            'TREATMENT': tr('চিকিৎসার নথি', 'Treatment record'),
            'MILK': tr('দুধের নথি', 'Milk record'),
          },
        ),
      ],
    );
    if (choice == null || !context.mounted) return;
    final kind = choice['kind'];
    _PlanData catalog = {};
    if (kind == 'VACCINE' || kind == 'DEWORM') {
      final sessionOwner = controller.user?.id;
      try {
        catalog = await controller.authApi.planningRequest(
          'GET',
          kind == 'VACCINE'
              ? '/vaccination/animals/${_planId(animalId)}/history-options'
              : '/deworming/animals/${_planId(animalId)}/history',
        );
      } catch (error) {
        await controller.expireSessionFor(sessionOwner, error);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'তালিকা আনা যায়নি। আবার চেষ্টা করুন।',
                  'Could not load the catalog. Please retry.',
                ),
              ),
            ),
          );
        }
        return;
      }
      if (!context.mounted) return;
      if (_planRows(catalog[kind == 'VACCINE' ? 'diseases' : 'targets'])
          .isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'অনুমোদিত তালিকা পাওয়া যায়নি।',
                'The required catalog is unavailable.',
              ),
            ),
          ),
        );
        return;
      }
    }
    if (!context.mounted) return;
    final form = await _planForm(
      context,
      controller,
      tr('নথির তথ্য', 'Record details'),
      [
        if (kind == 'VACCINE' || kind == 'DEWORM')
          _PlanField(
            'code',
            tr('তালিকা থেকে বাছুন', 'Select from catalog'),
            required: true,
            options: {
              for (final row in _planRows(
                catalog[kind == 'VACCINE' ? 'diseases' : 'targets'],
              ))
                row['code'].toString(): _registryLabel(
                  row,
                  controller.language,
                ),
            },
          ),
        if (kind == 'HEALTH')
          _PlanField(
            'eventType',
            tr('পর্যবেক্ষণের ধরন', 'Observation type'),
            required: true,
            options: {
              'SYMPTOM': tr('লক্ষণ', 'Symptom'),
              'CHECKUP': tr('পরীক্ষা', 'Checkup'),
            },
          ),
        if (kind == 'HEALTH' || kind == 'TREATMENT')
          _PlanField('title', tr('শিরোনাম', 'Title'), required: true),
        if (kind == 'TREATMENT')
          _PlanField(
            'status',
            tr('চিকিৎসার অবস্থা', 'Treatment status'),
            required: true,
            options: {
              'ACTIVE': tr('চলছে', 'Active'),
              'COMPLETED': tr('সম্পন্ন', 'Completed'),
              'CANCELLED': tr('বাতিল', 'Cancelled'),
            },
          ),
        if (kind == 'MILK') ...[
          _PlanField(
            'session',
            tr('দুধের বেলা', 'Milk session'),
            required: true,
            options: {
              'MORNING': tr('সকাল', 'Morning'),
              'EVENING': tr('বিকাল', 'Evening'),
            },
          ),
          _PlanField(
            'liters',
            tr('মাপা লিটার', 'Measured liters'),
            required: true,
            number: true,
          ),
        ],
        _PlanField(
          'date',
          tr('ঘটনার তারিখ (YYYY-MM-DD)', 'Record date (YYYY-MM-DD)'),
          required: true,
        ),
        _PlanField('note', tr('নোট (ঐচ্ছিক)', 'Note (optional)')),
      ],
    );
    if (form == null || !context.mounted) return;
    final notes = form['note']!.isEmpty ? null : form['note'];
    final path = switch (kind) {
      'VACCINE' => '/vaccination/animals/${_planId(animalId)}/events',
      'DEWORM' => '/deworming/animals/${_planId(animalId)}/events',
      'HEALTH' => '/health/history',
      'TREATMENT' => '/treatments',
      'MILK' => '/milk',
      _ => '',
    };
    if (path.isEmpty) return;
    final body = <String, dynamic>{
      if (kind == 'VACCINE') ...{
        'diseaseCode': form['code'],
        'administeredOnKey': form['date'],
        'datePrecision': 'EXACT',
        'notes': ?notes,
      },
      if (kind == 'DEWORM') ...{
        'targetCode': form['code'],
        'administeredOnKey': form['date'],
        'datePrecision': 'EXACT',
        'notes': ?notes,
      },
      if (kind == 'HEALTH') ...{
        'animalId': animalId,
        'eventType': form['eventType'],
        'title': form['title'],
        'recordedDate': form['date'],
        'notes': ?notes,
      },
      if (kind == 'TREATMENT') ...{
        'animalId': animalId,
        'title': form['title'],
        'startDate': form['date'],
        'status': form['status'],
        'notes': ?notes,
      },
      if (kind == 'MILK') ...{
        'animalId': animalId,
        'recordedDate': form['date'],
        'session': form['session'],
        'quantityLiters': _feedNumber(form['liters']!),
        'notes': ?notes,
      },
    };
    await _write(context, 'POST', path, body, reload, confirm: true);
  }

  Future<void> _checkin(BuildContext context, VoidCallback reload) async {
    final form = await _planForm(
      context,
      controller,
      tr('আজকের স্বাস্থ্য', 'Today’s health'),
      [
        _PlanField(
          'status',
          tr('অবস্থা', 'Status'),
          options: {
            'WELL': tr('স্বাভাবিক', 'Well'),
            'LESS_APPETITE': tr('খাওয়া কম', 'Less appetite'),
            'SICK': tr('অসুস্থ', 'Sick'),
          },
        ),
        _PlanField('note', tr('নোট (ঐচ্ছিক)', 'Note (optional)')),
      ],
    );
    if (form == null || !context.mounted || form['status']!.isEmpty) return;
    await _write(context, 'PUT', '/care/animals/${_planId(animalId)}/checkin', {
      'status': form['status'],
      if (form['note']!.isNotEmpty) 'note': form['note'],
    }, reload);
  }

  String _dailyKind(dynamic kind) => switch (kind) {
    'MILK' => tr('দুধ', 'Milk'),
    'FEED' => tr('খাবার', 'Feed'),
    'HEALTH' => tr('স্বাস্থ্য', 'Health'),
    'MEDICINE' => tr('ওষুধের নথি', 'Medicine record'),
    _ => tr('নোট', 'Note'),
  };

  String _checkinLabel(dynamic status) => switch (status) {
    'WELL' => tr('স্বাভাবিক', 'Well'),
    'LESS_APPETITE' => tr('খাওয়া কম', 'Less appetite'),
    'SICK' => tr('অসুস্থ', 'Sick'),
    _ => tr('জানি না', 'Unknown'),
  };

  Widget _historyCard(
    _PlanData h, {
    BuildContext? context,
    VoidCallback? reload,
  }) => _DashboardPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _planText(h['title']),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          '${_planText(h['at']).split('T').first} · ${_planText(h['summary'])}',
        ),
        for (final f in _planRows(h['facts']))
          Text('${_planText(f['label'])} · ${_planText(f['value'])}'),
        if (context != null &&
            reload != null &&
            h['verified'] != true &&
            h['kind'] == 'VACCINE')
          TextButton(
            onPressed: () => _write(
              context,
              'DELETE',
              '/vaccination/records/${_planId(_planText(h['id']).split(':').last)}',
              null,
              reload,
              confirm: true,
            ),
            child: Text(tr('ভুল ছিল, লুকান', 'Hide mistake')),
          ),
        if (context != null && h['kind'] == 'DEWORM')
          TextButton(
            onPressed: () => Navigator.pushNamed(
              context,
              '/deworming/animals/$animalId/events',
            ),
            child: Text(tr('কৃমিনাশকের নথি দেখুন', 'View deworming events')),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _PlanPage(
    controller: controller,
    title: tr('প্রাণীর প্রোফাইল', 'Animal profile'),
    load: () async => controller.authApi.planningRequest(
      'GET',
      farmId == null ? '$animalPath/profile' : farmPath('profile'),
    ),
    builder: (data, reload) {
      final a = _planMap(data['animal']);
      final role = data['role'];
      final owner = role == 'OWNER' && a['status'] == 'ACTIVE';
      final weightData = _planMap(data['weight']);
      final current = _planMap(weightData['current']);
      final gain = _planMap(weightData['gain']);
      final repro = _planMap(data['reproduction']);
      final care = _planMap(data['care']);
      final ids = _planRows(data['identifiers']);
      final history = _planRows(data['history']);
      String yesNo(dynamic v) => v == true
          ? tr('হ্যাঁ', 'Yes')
          : v == false
          ? tr('না', 'No')
          : tr('জানি না', 'Unknown');
      void openFeed(String page) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => FeedWorkspace(
            controller: controller,
            page: page,
            farmId: farmId,
            initialAnimalId: animalId,
          ),
        ),
      );
      return [
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AnimalPhoto(
                controller: controller,
                path: a['photoUrl'] as String?,
              ),
              const SizedBox(height: 12),
              Text(
                _planText(
                  a['name'],
                  _registryLabel(_planMap(a['species']), controller.language),
                ),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                '${_registryLabel(_planMap(a['species']), controller.language)} · ${_sexLabel(_planText(a['sex']), controller.language)}',
              ),
              Text(
                '${tr('বয়স', 'Age')} · ${data['ageMonths'] == null ? tr('জানি না', 'Unknown') : _planDigits(controller, data['ageMonths']) + tr(' মাস', ' months')}',
              ),
              Text(
                '${tr('শ্রেণি', 'Stage')} · ${_stageName(controller, a['stage'])}',
              ),
              Text('${tr('সিস্টেম আইডি', 'System ID')} · $animalId'),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: animalId)),
                    child: Text(tr('আইডি কপি', 'Copy ID')),
                  ),
                  if (owner)
                    TextButton(
                      onPressed: () => _edit(context, a, reload),
                      child: Text(tr('সম্পাদনা', 'Edit')),
                    ),
                  if (owner)
                    TextButton(
                      onPressed: () => _addPhoto(context, reload),
                      child: Text(tr('ছবি যোগ', 'Add photo')),
                    ),
                ],
              ),
            ],
          ),
        ),
        _planHeading(context, tr('পরিচয় নম্বর', 'Identifiers')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (a['tagNumber'] != null)
                Text(
                  '${tr('পুরোনো ট্যাগ', 'Legacy tag')} · ${_planText(a['tagNumber'])}',
                ),
              for (final id in ids)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_planText(id['value'])),
                  subtitle: Text(_identifierName(controller, id['kind'])),
                  trailing: owner
                      ? IconButton(
                          tooltip: tr('ভুল ছিল, লুকান', 'Hide mistake'),
                          icon: const Icon(Icons.visibility_off_outlined),
                          onPressed: () => _write(
                            context,
                            'DELETE',
                            '$animalPath/identifiers/${_planId(id['id'])}',
                            null,
                            reload,
                            confirm: true,
                          ),
                        )
                      : null,
                ),
              if (ids.isEmpty && a['tagNumber'] == null)
                Text(tr('কোনো ট্যাগ নেই।', 'No physical identifiers.')),
              if (owner)
                TextButton(
                  onPressed: () => _addId(context, reload),
                  child: Text(tr('পরিচয় নম্বর যোগ', 'Add identifier')),
                ),
            ],
          ),
        ),
        if (farmId != null) ...[
          _planHeading(context, tr('খামার ও দল', 'Farm and group')),
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr('বিভাগ', 'Section')} · ${_planText(_planMap(a['farm'])['name'], tr('জানি না', 'Unknown'))}',
                ),
                Text(
                  '${tr('শেড', 'Shed')} · ${_planText(_planMap(a['shed'])['name'], tr('জানি না', 'Unknown'))}',
                ),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => FarmSectionScreen(
                        controller: controller,
                        farmId: farmId!,
                        name: _planText(
                          _planMap(a['farm'])['name'],
                          tr('খামারের বিভাগ', 'Farm section'),
                        ),
                      ),
                    ),
                  ),
                  child: Text(tr('বিভাগ দেখুন', 'View section')),
                ),
                if ((owner || role == 'MANAGER' || role == 'WORKER') &&
                    (data['allowedStages'] as List? ?? []).isNotEmpty)
                  TextButton(
                    onPressed: () => _stage(
                      context,
                      data['allowedStages'] as List,
                      role.toString(),
                      reload,
                    ),
                    child: Text(
                      owner
                          ? tr('শ্রেণি বদলান', 'Change stage')
                          : tr('পরিবর্তনের অনুরোধ', 'Request stage change'),
                    ),
                  ),
              ],
            ),
          ),
        ],
        _planHeading(context, tr('ওজন ও বৃদ্ধি', 'Weight and growth')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                current['kg'] == null
                    ? tr('ওজন জানা নেই', 'Weight unknown')
                    : '${_planDigits(controller, current['kg'])}${tr(' কেজি', ' kg')}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (current['measuredAt'] != null)
                Text(_planText(current['measuredAt']).split('T').first),
              if (current['status'] == 'STALE')
                Text(tr('নতুন ওজন প্রয়োজন।', 'A new weight is needed.')),
              if (gain['gPerDay'] != null)
                Text(
                  '${tr('দৈনিক পরিবর্তন', 'Daily change')} · ${_planDigits(controller, gain['gPerDay'])}${tr(' গ্রাম', ' g')}',
                ),
              if (owner)
                TextButton(
                  onPressed: () => _weight(context, reload),
                  child: Text(tr('ওজন লিখুন', 'Record weight')),
                ),
            ],
          ),
        ),
        _planHeading(context, tr('কৃমিনাশক পরিকল্পনা', 'Deworming schedule')),
        _DashboardPanel(
          child: ProviderScope(
            overrides: [
              dewormAuthApiProvider.overrideWithValue(controller.authApi),
            ],
            child: DewormPlanSummary(animalId: animalId),
          ),
        ),
        _planHeading(context, tr('স্বাস্থ্য ও পরিচর্যা', 'Health and care')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in _planRows(care['setup']))
                Text(
                  '${_careEngineName(controller, s['engine'])} · ${_careSetupStatus(controller, s['status'])}',
                ),
              for (final b in _planRows(care['buckets']))
                for (final t in _planRows(
                  b['tasks'],
                ).where((t) => t['kind'] == 'VACCINE' || t['kind'] == 'DEWORM'))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_note_outlined),
                    title: Text(_planText(t['titleBn'])),
                    subtitle: Text(_planText(t['dueKey'])),
                  ),
              if (owner)
                TextButton(
                  onPressed: () => _setupCare(
                    context,
                    _planMap(a['species'])['code']?.toString(),
                    reload,
                  ),
                  child: Text(tr('পরিচর্যা সেটআপ', 'Care setup')),
                ),
              if (owner)
                TextButton(
                  onPressed: () => _recordCare(context, reload),
                  child: Text(
                    tr('পরিচর্যার নথি যোগ', 'Add care or milk record'),
                  ),
                ),
              if (owner)
                TextButton(
                  onPressed: () => _checkin(context, reload),
                  child: Text(
                    tr('আজকের অবস্থা লিখুন', 'Record today’s health'),
                  ),
                ),
            ],
          ),
        ),
        _planHeading(context, tr('প্রজনন ও দুধ', 'Reproduction and milk')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${tr('গর্ভবতী', 'Pregnant')} · ${yesNo(repro['pregnant'])}',
              ),
              Text(
                '${tr('দুধ দিচ্ছে', 'Lactating')} · ${yesNo(repro['lactating'])}',
              ),
              for (final m in _planRows(data['milk']).take(5))
                Text(
                  '${_planText(m['recordedDate']).split('T').first} · ${_planDigits(controller, m['quantityLiters'])}${tr(' লিটার', ' L')}',
                ),
              for (final group in ['dams', 'calves'])
                for (final relative in _planRows(
                  _planMap(data['family'])[group],
                ))
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => AnimalProfileScreen(
                          controller: controller,
                          animalId: relative['id'].toString(),
                          farmId: relative['farmId'] as String?,
                        ),
                      ),
                    ),
                    child: Text(
                      '${group == 'dams' ? tr('মা', 'Dam') : tr('বাছুর', 'Calf')} · ${_planText(relative['name'], relative['id'].toString())}',
                    ),
                  ),
              for (final followUp in _planRows(data['aiServiceFollowUps'])) ...[
                _aiServiceSummary(context, followUp),
                TextButton(
                  onPressed: () =>
                      _optionalAiFollowUp(context, followUp, reload),
                  child: Text(
                    tr(
                      'প্রজননের ফল নথিভুক্ত করুন (ঐচ্ছিক)',
                      'Record reproduction result (optional)',
                    ),
                  ),
                ),
              ],
              if (owner && farmId != null && a['sex'] == 'FEMALE') ...[
                TextButton(
                  onPressed: () => _reproduction(context, reload),
                  child: Text(tr('হিট দেখছি?', 'Heat observed?')),
                ),
                TextButton(
                  onPressed: () => _findAiTechnician(context),
                  child: Text(
                    tr('AI টেকনিশিয়ান খুঁজুন', 'Find AI technician'),
                  ),
                ),
              ],
            ],
          ),
        ),
        _planHeading(context, tr('রেশন ও খরচ', 'Ration and costs')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data['ration'] == null)
                Text(tr('ব্যক্তিগত রেশন নেই।', 'No saved individual ration.')),
              if (_planMap(data['ration'])['costPerDayTk'] != null)
                Text(
                  '${tr('দৈনিক খরচ', 'Daily cost')} · ${_planDigits(controller, _planMap(data['ration'])['costPerDayTk'])}',
                ),
              if (data['ledger'] != null) ...[
                Text(
                  '${tr('আয়', 'Income')} · ${_planDigits(controller, _planMap(data['ledger'])['incomeTk'])}',
                ),
                Text(
                  '${tr('ব্যয়', 'Expense')} · ${_planDigits(controller, _planMap(data['ledger'])['expenseTk'])}',
                ),
              ],
              if ((owner || role == 'MANAGER') && farmId != null)
                TextButton(
                  onPressed: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => FarmOperationScreen(
                          controller: controller,
                          farmId: farmId!,
                          page: 'ledger',
                        ),
                      ),
                    );
                    reload();
                  },
                  child: Text(tr('বিভাগের হিসাব', 'Section ledger')),
                ),
              if (owner && farmId != null) ...[
                TextButton(
                  onPressed: () => openFeed('analyze'),
                  child: Text(tr('রেশন দেখুন', 'Open ration')),
                ),
                TextButton(
                  onPressed: () => openFeed('formula'),
                  child: Text(tr('বিভাগের রেশন', 'Section rations')),
                ),
              ],
            ],
          ),
        ),
        _planHeading(
          context,
          tr('স্বাস্থ্য ও কার্যক্রমের ইতিহাস', 'Health and activity history'),
        ),
        for (final d in _planRows(data['daily']).take(10))
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_dailyKind(d['kind'])} · ${_planText(d['loggedOn']).split('T').first}',
                ),
                if (d['quantity'] != null)
                  Text(
                    '${_planDigits(controller, d['quantity'])} ${_planText(d['unit'])}',
                  ),
                if (d['title'] != null) Text(_planText(d['title'])),
                if (d['note'] != null) Text(_planText(d['note'])),
              ],
            ),
          ),
        for (final s in _planRows(data['stages']).take(5))
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_stageName(controller, s['stage'])} · ${_planText(s['setOn']).split('T').first}',
                ),
                if (owner && farmId != null)
                  TextButton(
                    onPressed: () => _write(
                      context,
                      'DELETE',
                      '${farmPath('stage-history')}/${_planId(s['id'])}',
                      null,
                      reload,
                      confirm: true,
                    ),
                    child: Text(tr('ভুল ছিল, লুকান', 'Hide mistake')),
                  ),
              ],
            ),
          ),
        for (final e in _planRows(data['checkinEvents']).take(5))
          _DashboardPanel(
            child: Text(
              '${_planText(_planMap(e['payload'])['dayKey'])} · ${_checkinLabel(_planMap(e['payload'])['status'])}',
            ),
          ),
        for (final h in _planRows(data['health']).take(3))
          Text(
            '${_planText(h['title'])} · ${_planText(h['recordedDate']).split('T').first}',
          ),
        for (final t in _planRows(data['treatments']).take(3))
          Text(
            '${_planText(t['title'])} · ${_planText(t['startDate']).split('T').first}',
          ),
        for (final r in _planRows(data['reproductionEvents']).take(5))
          Text(
            '${_reproName(controller, r['event'])} · ${_planText(r['date'])}',
          ),
        for (final h in history.take(5))
          _historyCard(
            h,
            context: owner ? context : null,
            reload: owner ? reload : null,
          ),
        if (history.length > 5)
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (historyContext) => Scaffold(
                  appBar: AppBar(title: Text(tr('ইতিহাস', 'History'))),
                  body: _DashboardScroll(
                    children: [
                      for (final h in history)
                        _historyCard(
                          h,
                          context: owner ? historyContext : null,
                          reload: owner
                              ? () {
                                  Navigator.of(historyContext).pop();
                                  reload();
                                }
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            child: Text(tr('সব ইতিহাস', 'View full history')),
          ),
      ];
    },
  );
}
