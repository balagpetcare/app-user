part of '../../main.dart';

/// The five-step "start your farm" wizard (design: Reg1–Reg6).
///
/// Every step writes a local draft, so leaving halfway and coming back keeps
/// the work. The site is created when the farm details are saved, or when the
/// last step finishes if that save was skipped.
class FarmRegistrationWizard extends StatefulWidget {
  const FarmRegistrationWizard({required this.scope, super.key});
  final FarmScope scope;

  /// One draft per account: a shared key showed one user's text to the next.
  static String draftKey(String? userId) =>
      'farm.onboarding.draft.${userId ?? 'guest'}';

  @override
  State<FarmRegistrationWizard> createState() => _FarmRegistrationWizardState();
}

class _FarmRegistrationWizardState extends State<FarmRegistrationWizard> {
  int step = 0;
  bool loading = true;
  bool saving = false;
  String? error;

  final name = TextEditingController();
  final village = TextEditingController();
  final line = TextEditingController();
  final memberPhone = TextEditingController();
  final memberName = TextEditingController();

  /// The server stores address ids, so the wizard keeps the picked union
  /// rather than a typed address.
  String? unionId;
  String? unionLabel;

  final sections = <String>{};
  var memberRole = 'WORKER';
  String? memberSection;

  /// The server's section catalog, loaded once with the draft.
  List<FarmSectionOption> choices = const [];

  FarmCopy get copy => widget.scope.copy;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    name.dispose();
    village.dispose();
    line.dispose();
    memberPhone.dispose();
    memberName.dispose();
    super.dispose();
  }

  String get _draftKey =>
      FarmRegistrationWizard.draftKey(widget.scope.controller.user?.id);

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('farm.onboarding.draft');
    final raw = prefs.getString(_draftKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = FarmJson.map(jsonDecode(raw));
        name.text = FarmJson.text(data['name']);
        village.text = FarmJson.text(data['village']);
        line.text = FarmJson.text(data['line']);
        unionId = FarmJson.optional(data['unionId']);
        unionLabel = FarmJson.optional(data['unionLabel']);
        memberName.text = FarmJson.text(data['memberName']);
        memberPhone.text = FarmJson.text(data['memberPhone']);
        memberRole = FarmJson.text(data['memberRole'], 'WORKER');
        memberSection = FarmJson.optional(data['memberSection']);
        sections
          ..clear()
          ..addAll(
            (data['sections'] is List ? data['sections'] as List : const [])
                .map((v) => v.toString()),
          );
        step = FarmJson.integer(data['step']) ?? 1;
      } catch (_) {
        // A corrupt draft is dropped rather than blocking the wizard.
        await prefs.remove(_draftKey);
      }
    }
    if (mounted) setState(() => loading = false);
    try {
      final loaded = await farmSectionChoices(widget.scope.api);
      if (mounted) setState(() => choices = loaded);
    } catch (_) {
      // The sections step shows its own "could not load" notice; the rest of
      // the wizard still works without it.
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKey,
      jsonEncode({
        'step': step,
        'name': name.text,
        'village': village.text,
        'line': line.text,
        'unionId': unionId,
        'unionLabel': unionLabel,
        'sections': sections.toList(),
        'memberName': memberName.text,
        'memberPhone': memberPhone.text,
        'memberRole': memberRole,
        'memberSection': memberSection,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return FarmScaffold(
        copy: copy,
        title: copy('খামার চালু করুন', 'Start your farm'),
        onBack: () => Navigator.of(context).pop(),
        children: [
          FarmLoading(label: copy('ড্রাফট আনা হচ্ছে…', 'Loading draft…')),
        ],
      );
    }
    if (step == 0) return _welcome();
    return FarmScaffold(
      copy: copy,
      title: copy('খামার চালু করুন', 'Start your farm'),
      subtitle: copy(
        'ধাপ ${copy.digits('$step')} / ${copy.digits('5')}',
        'Step $step of 5',
      ),
      onBack: () => Navigator.of(context).pop(),
      footer: _footer(),
      children: [
        FarmStepBar(current: step, total: 5),
        const SizedBox(height: 12),
        ...switch (step) {
          1 => _infoStep(),
          2 => _sectionsStep(),
          3 => _animalsStep(),
          4 => _teamStep(),
          _ => _doneStep(),
        },
      ],
    );
  }

  Widget _welcome() => FarmScaffold(
    copy: copy,
    title: copy('খামার চালু করুন', 'Start your farm'),
    onBack: () => Navigator.of(context).pop(),
    footer: FarmButton(
      label: copy('শুরু করুন', 'Start'),
      icon: Icons.arrow_forward,
      onPressed: () async {
        setState(() => step = 1);
        await _persist();
      },
    ),
    children: [
      FarmCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FarmChip(
              icon: Icons.check_circle_outline,
              label: copy('নিবন্ধন সম্পন্ন', 'Registration complete'),
              tone: FarmTone.primary,
            ),
            const SizedBox(height: 8),
            Text(
              copy('এখন খামার সাজান', 'Now set up the farm'),
              style: const TextStyle(
                fontSize: 20,
                height: 28 / 20,
                fontWeight: FontWeight.w700,
                color: FarmPalette.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              copy(
                '৫টি ছোট ধাপে খামার সাজান। প্রাণী, খাবার, স্বাস্থ্য ও হিসাব সব এক জায়গায় থাকবে।',
                'Five short steps. Animals, feed, health and accounts all in one place.',
              ),
              style: const TextStyle(
                fontSize: 14,
                height: 20 / 14,
                color: FarmPalette.muted,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final row in [
        (
          '1',
          copy('খামারের তথ্য', 'Farm details'),
          copy('নাম, ছবি, ঠিকানা', 'Name, photo, address'),
        ),
        (
          '2',
          copy('কী কী পালন করেন', 'What you keep'),
          copy('গরু, ছাগল, মুরগি, হাঁস', 'Cattle, goat, poultry, duck'),
        ),
        (
          '3',
          copy('প্রাণী', 'Animals'),
          copy('এখনই যোগ করুন বা পরে', 'Add now or later'),
        ),
        (
          '4',
          copy('কর্মী ও ম্যানেজার', 'Workers and managers'),
          copy('ঐচ্ছিক, পরেও যোগ করা যায়', 'Optional, can be added later'),
        ),
        (
          '5',
          copy('প্রথম কাজের তালিকা', 'First task list'),
          copy('কোনটা আগে করবেন', 'What to do first'),
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FarmRow(
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: FarmPalette.light,
              child: Text(
                copy.digits(row.$1),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.primary,
                ),
              ),
            ),
            title: row.$2,
            subtitle: row.$3,
          ),
        ),
      FarmNotice(
        copy(
          'প্রতিটি তথ্য পরে বদলানো যাবে। কিছু না জানলে “জানি না” বা “পরে করব” বাছুন।',
          'Every detail can be changed later. Pick “I do not know” or “later” when unsure.',
        ),
        icon: Icons.info_outline,
        tone: FarmTone.neutral,
      ),
      const SizedBox(height: 12),
      FarmButton(
        label: copy('এখন নয়, অ্যাপ ঘুরে দেখব', 'Not now, I will look around'),
        kind: FarmButtonKind.ghost,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );

  Widget _footer() {
    if (step == 1) {
      return Row(
        children: [
          Expanded(
            child: FarmButton(
              label: copy('পরে করব', 'Later'),
              kind: FarmButtonKind.outline,
              onPressed: saving ? null : () => _go(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FarmButton(
              label: copy('পরের ধাপ', 'Next'),
              onPressed: saving ? null : _saveInfo,
            ),
          ),
        ],
      );
    }
    if (step == 5) {
      return FarmButton(
        label: saving
            ? copy('তৈরি হচ্ছে…', 'Creating…')
            : copy('খামারে যান', 'Go to the farm'),
        icon: Icons.arrow_forward,
        onPressed: saving ? null : _finish,
      );
    }
    return Row(
      children: [
        Expanded(
          child: FarmButton(
            label: copy('আগের ধাপ', 'Back'),
            kind: FarmButtonKind.outline,
            onPressed: saving ? null : () => _go(step - 1),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FarmButton(
            label: copy('পরের ধাপ', 'Next'),
            onPressed: saving ? null : () => _go(step + 1),
          ),
        ),
      ],
    );
  }

  /// `updateSiteBodySchema` is strict and address-only; `name` is what creates
  /// the site on the first save, so anything that needs a site posts this again.
  Map<String, Object?> _sitePayload() => {
    'name': name.text.trim(),
    if (unionId != null) ...{'unionId': unionId, 'locationLabel': unionLabel},
    'villageName': village.text.trim().isEmpty ? null : village.text.trim(),
    'line1': line.text.trim().isEmpty ? null : line.text.trim(),
  };

  void _go(int next) {
    setState(() => step = next);
    unawaited(_persist());
  }

  Future<void> _saveInfo() async {
    final scope = widget.scope;
    if (name.text.trim().isEmpty) {
      setState(
        () => error = copy('খামারের নাম লিখুন।', 'Enter the farm name.'),
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await scope.api.route('PUT', '/site', _sitePayload());
      _go(2);
    } catch (_) {
      setState(
        () => error = copy(
          'সংরক্ষণ করা যায়নি। পরে আবার চেষ্টা করুন।',
          'Could not save. Try again later.',
        ),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  List<Widget> _infoStep() => [
    FarmSectionHead(title: copy('খামারের তথ্য', 'Farm details')),
    FarmReadField(
      label: copy('ছবি', 'Photo'),
      value: copy('খামারের ছবি (ঐচ্ছিক)', 'Farm photo (optional)'),
      onTap: () => _photoNote(),
    ),
    FarmField(
      label: copy('খামারের নাম *', 'Farm name *'),
      controller: name,
      hint: copy('যেমন: রহমান ডেইরি ও ফার্ম', 'e.g. Rahman Dairy and Farm'),
    ),
    FarmReadField(
      label: copy('ইউনিয়ন *', 'Union *'),
      value: unionLabel ?? copy('ইউনিয়ন বাছুন', 'Pick a union'),
      onTap: () async {
        final picked = await farmPickUnion(context, widget.scope);
        if (picked == null || !mounted) return;
        setState(() {
          unionId = picked.id;
          unionLabel = picked.label;
        });
        unawaited(_persist());
      },
    ),
    FarmField(
      label: copy('গ্রাম / এলাকা (ঐচ্ছিক)', 'Village / area (optional)'),
      controller: village,
    ),
    FarmField(
      label: copy('ঠিকানা (ঐচ্ছিক)', 'Address (optional)'),
      controller: line,
    ),
    FarmNotice(
      copy(
        'ইউনিয়ন বাছলে কাছের ডাক্তার ও সেবা খুঁজে পাওয়া সহজ হয়। সংখ্যা ও ঠিকানা অন্য কেউ দেখবে না।',
        'A union makes nearby vets and services findable. Nobody else sees the number and address.',
      ),
      icon: Icons.place_outlined,
      tone: FarmTone.neutral,
    ),
    if (error != null)
      FarmNotice(error!, tone: FarmTone.error, icon: Icons.error_outline),
  ];

  void _photoNote() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copy(
            'ছবি যোগ করা পরের ধাপে (খামার সেটিংস) থেকে হবে।',
            'Photo upload comes with farm settings.',
          ),
        ),
      ),
    );
  }

  List<Widget> _sectionsStep() {
    return [
      FarmSectionHead(
        title: copy('আপনার খামারে কী কী আছে?', 'What do you keep?'),
      ),
      FarmNotice(
        copy(
          'যেগুলো আছে বাছুন। প্রতিটির জন্য আলাদা বিভাগ খোলা হবে।',
          'Choose what you keep; each gets its own section.',
        ),
        icon: Icons.info_outline,
        tone: FarmTone.neutral,
      ),
      if (choices.isEmpty)
        FarmEmpty(
          title: copy('ধরনগুলো আনা যায়নি', 'Section types did not load'),
          body: copy(
            'ইন্টারনেট দেখে আবার চেষ্টা করুন। খামার তৈরি হয়েছে, ধরন পরে সেটিংস থেকে বাছা যাবে।',
            'Check the connection and retry. The farm itself is saved; types can be picked later in settings.',
          ),
          icon: Icons.cloud_off_outlined,
        ),
      for (final option in choices)
        FarmChoiceTile(
          title: copy(option.labelBn, option.labelEn),
          subtitle: copy(option.hintBn ?? '', option.hintEn ?? ''),
          icon: Icons.grid_view_outlined,
          selected: sections.contains(option.key),
          trailing: sections.contains(option.key)
              ? const Icon(Icons.check_circle, color: FarmPalette.primary)
              : null,
          onTap: () => setState(() {
            if (!sections.remove(option.key)) sections.add(option.key);
            unawaited(_persist());
          }),
        ),
      FarmNotice(
        copy(
          'একই বিভাগ দুবার খোলা যায় না। পরে সেটিংস থেকে আরও বিভাগ যোগ করতে পারবেন।',
          'The same section cannot be added twice. More can be added from settings.',
        ),
        icon: Icons.info_outline,
        tone: FarmTone.neutral,
      ),
      Text(
        copy(
          '${copy.digits('${sections.length}')}টি বিভাগ বাছা হয়েছে',
          '${sections.length} sections chosen',
        ),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: FarmPalette.ink,
        ),
      ),
    ];
  }

  List<Widget> _animalsStep() => [
    FarmSectionHead(title: copy('প্রাণী যোগ করুন', 'Add animals')),
    FarmEmpty(
      title: copy('প্রাণী পরে যোগ করুন', 'Add animals after setup'),
      body: copy(
        'প্রাণী যোগ করতে ছবি, জাত ও ওজন লাগে। খামার চালু হলে “প্রাণী যোগ” থেকে ধাপে ধাপে দেওয়া যাবে।',
        'Adding an animal needs a photo, a breed and a weight. Once the farm exists, use “Add animal” for the guided form.',
      ),
      icon: Icons.pets_outlined,
    ),
    const SizedBox(height: 8),
    FarmNotice(
      copy(
        'খামার তৈরি হওয়ার পর এই ধাপটি খালি রাখলেও কোনো ক্ষতি নেই।',
        'Leaving this step empty costs nothing once the farm is created.',
      ),
      icon: Icons.info_outline,
      tone: FarmTone.neutral,
    ),
  ];

  List<Widget> _teamStep() => [
    FarmSectionHead(title: copy('কে কে কাজ করবে?', 'Who works here?')),
    FarmNotice(
      copy(
        'ঐচ্ছিক। ফোন নম্বর দিয়ে ডাকলে সে নিজের অ্যাপে খামার দেখবে।',
        'Optional. Invited by phone, they see the farm in their own app.',
      ),
      icon: Icons.person_add_alt,
      tone: FarmTone.neutral,
    ),
    FarmCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: FarmPalette.light,
            child: Text(
              FarmJson.text(
                widget.scope.controller.user?.name,
                'আ',
              ).substring(0, 1),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: FarmPalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FarmJson.text(
                    widget.scope.controller.user?.name,
                    copy('আপনি (মালিক)', 'You (owner)'),
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
                Text(
                  copy('সব কিছুর নিয়ন্ত্রণ', 'Full control'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: FarmPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          FarmChip(label: copy('মালিক', 'Owner'), tone: FarmTone.primary),
        ],
      ),
    ),
    const SizedBox(height: 12),
    FarmSectionHead(title: copy('সদস্য যোগ করুন', 'Add a member')),
    FarmField(
      label: copy('ফোন নম্বর', 'Phone number'),
      controller: memberPhone,
      keyboard: TextInputType.phone,
    ),
    FarmField(label: copy('নাম', 'Name'), controller: memberName),
    FarmFilters(
      values: [copy('কর্মী', 'Worker'), copy('ম্যানেজার', 'Manager')],
      index: memberRole == 'WORKER' ? 0 : 1,
      icons: const [Icons.person_outline, Icons.badge_outlined],
      onChanged: (v) =>
          setState(() => memberRole = v == 0 ? 'WORKER' : 'MANAGER'),
    ),
    const SizedBox(height: 12),
    FarmNotice(
      copy(
        'আর্থিক হিসাব ও রেশন শুধু মালিক দেখে ও বদলায়। ম্যানেজার চাইলে আর্থিক দেখার অনুমতি পরে দেওয়া যাবে।',
        'Finance and rations stay with the owner; a manager can be granted finance access later.',
      ),
      icon: Icons.lock_outline,
      tone: FarmTone.neutral,
    ),
  ];

  List<Widget> _doneStep() => [
    FarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy('খামার তৈরি হয়েছে', 'Your farm is ready'),
            style: const TextStyle(
              fontSize: 20,
              height: 28 / 20,
              fontWeight: FontWeight.w700,
              color: FarmPalette.ink,
            ),
          ),
          Text(
            [
              name.text.trim(),
              copy(
                '${copy.digits('${sections.length}')}টি বিভাগ',
                '${sections.length} sections',
              ),
            ].where((v) => v.isNotEmpty).join(' · '),
            style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    FarmSectionHead(title: copy('প্রথম ৫ মিনিটের কাজ', 'First five minutes')),
    for (final row in [
      (
        '1',
        copy('প্রাণীর ওজন দিন', 'Weigh the animals'),
        copy('রেশন ও ডোজের জন্য দরকার', 'Needed for rations and doses'),
      ),
      (
        '2',
        copy('খাদ্য ভাণ্ডার ভরুন', 'Fill the feed store'),
        copy('কী আছে, কী কিনবেন', 'What you have and what to buy'),
      ),
      (
        '3',
        copy('প্রথম রেশন বানান', 'Build the first ration'),
        copy('৩টি রেশন থেকে একটি বাছুন', 'Pick one of three rations'),
      ),
      (
        '4',
        copy('টিকা ও কৃমিনাশক সূচি দেখুন', 'Open the care schedule'),
        copy('কবে কোনটি দিতে হবে', 'What is due and when'),
      ),
      (
        '5',
        copy('আজকের আপডেট লিখুন', 'Write today’s update'),
        copy('দুধ, খাবার, সমস্যা', 'Milk, feed, problems'),
      ),
    ])
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FarmRow(
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: FarmPalette.light,
            child: Text(
              copy.digits(row.$1),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: FarmPalette.primary,
              ),
            ),
          ),
          title: row.$2,
          subtitle: row.$3,
        ),
      ),
    FarmNotice(
      copy(
        'ড্যাশবোর্ডে এই তালিকা আজকের কাজ হয়ে থাকবে। শেষ হলে নিজে নিজে সরে যাবে।',
        'These become today’s tasks on the dashboard and clear themselves when done.',
      ),
      icon: Icons.checklist_rtl,
      tone: FarmTone.neutral,
    ),
    if (error != null)
      FarmNotice(error!, tone: FarmTone.error, icon: Icons.error_outline),
  ];

  Future<void> _finish() async {
    final scope = widget.scope;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      // Step 1 is the only place the server's address requirement is met:
      // `PUT /site` accepts a name alone, but `POST /site/sections` refuses a
      // site with no union (SITE_ADDRESS_REQUIRED), so finishing without it
      // would fail on the last tap with the operator's work already done.
      final missing = name.text.trim().isEmpty
          ? copy('খামারের নাম লিখুন।', 'Enter the farm name.')
          : unionId == null
          ? copy('ইউনিয়ন বাছুন।', 'Pick a union.')
          : null;
      if (missing != null) {
        setState(() {
          saving = false;
          step = 1;
          error = missing;
        });
        unawaited(_persist());
        return;
      }
      // Skipping step 1 leaves no site, and sections cannot be added without
      // one — the server answers SITE_NOT_FOUND. Posting the details here
      // creates it, so finishing works however the operator walked the steps.
      await scope.api.route('PUT', '/site', _sitePayload());
      var farmId = scope.farmId;
      for (final key in sections) {
        final parts = key.split(':');
        final created = await scope.api.route('POST', '/site/sections', {
          'type': parts.first,
          if (parts.length > 1 && parts[1].isNotEmpty) 'subType': parts[1],
        });
        final id = FarmJson.text(FarmJson.map(created['section'])['id']);
        if (id.isNotEmpty) farmId = id;
      }
      // Animals are added from the farm's own "Add animal" flow once a section
      // exists: `POST /animals` demands a species code and a photo, which this
      // wizard does not collect, so nothing is sent from here.
      final phone = memberPhone.text.trim();
      if (phone.isNotEmpty && farmId.isNotEmpty) {
        // `inviteSchema` is strict: `displayName`, not `name`.
        await scope.api.post(farmId, 'members', {
          'phone': phone,
          'displayName': memberName.text.trim().isEmpty
              ? phone
              : memberName.text.trim(),
          'role': memberRole,
        });
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => error = _farmFail(e, copy));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}
