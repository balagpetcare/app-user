part of '../../main.dart';

class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
    this.profileOnly = false,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final bool profileOnly;
  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  Map<String, dynamic>? profile;
  bool failed = false;
  List<DateTime> upcomingSlots = const [];
  List<Map<String, dynamic>> reviewPreview = const [];
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() => failed = false);
    try {
      final result = await widget.api.publicDoctorProfile(widget.doctorId);
      ProviderTraffic.of(widget.api).opened('DOCTOR', widget.doctorId);
      if (mounted) setState(() => profile = result);
      loadExtras();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  /// Slots and the review preview are optional: the profile renders without them.
  Future<void> loadExtras() async {
    try {
      final data = await widget.api.publicDoctorProfile(
        widget.doctorId,
        slots: true,
      );
      final parsed =
          (data['slots'] as List? ?? [])
              .whereType<String>()
              .map(DateTime.tryParse)
              .whereType<DateTime>()
              .toList()
            ..sort();
      final reviews = await widget.api.doctorReviews(widget.doctorId, 0);
      if (!mounted) return;
      setState(() {
        upcomingSlots = parsed;
        reviewPreview = (reviews['reviews'] as List? ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      });
    } catch (_) {
      // Keep the profile usable even when these extras fail.
    }
  }

  void book(bool instant, [Map<String, dynamic>? service]) {
    final mode = service?['mode'];
    if (mode == null ||
        mode == 'ONLINE_CONSULTATION' ||
        mode == 'EMERGENCY_CALL') {
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute(
              builder: (_) => DoctorServiceAnimalPickerScreen(
                api: widget.api,
                language: widget.language,
                doctorId: widget.doctorId,
                doctorName: profile?['name']?.toString(),
                instantAvailable:
                    !widget.profileOnly && profile?['instantAvailable'] == true,
              ),
            ),
          )
          .then((_) {
            if (mounted) load();
          });
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DoctorBookingScreen(
              api: widget.api,
              language: widget.language,
              doctorId: widget.doctorId,
              doctorName: profile?['name']?.toString(),
              instant: instant,
              service: service,
              // The fee comes exclusively from the server offering; there is no
              // generic profile-fee fallback (onlineFeeBdt/emergencyFeeBdt).
              fee: service?['priceBdt']?.toString(),
            ),
          ),
        )
        .then((_) {
          if (mounted) load();
        });
  }

  Future<void> complain() async {
    var draft = '';
    var tooShort = false;
    final message = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('অভিযোগ জানান', 'Report a concern')),
          content: TextField(
            onChanged: (value) {
              draft = value;
              if (tooShort) setDialogState(() => tooShort = false);
            },
            maxLines: 5,
            maxLength: 4800,
            decoration: InputDecoration(
              labelText: t('অভিযোগের বিবরণ', 'Describe your concern'),
              errorText: tooShort
                  ? t('অন্তত ১০ অক্ষর লিখুন।', 'Enter at least 10 characters.')
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (draft.trim().length >= 10) {
                  Navigator.pop(context, draft.trim());
                } else {
                  setDialogState(() => tooShort = true);
                }
              },
              child: Text(t('জমা দিন', 'Submit')),
            ),
          ],
        ),
      ),
    );
    if (message == null || !mounted) return;
    try {
      await widget.api.createDoctorComplaint(widget.doctorId, message);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('অভিযোগ জমা হয়েছে।', 'Concern submitted.')),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'জমা দেওয়া যায়নি। সাইন ইন করে আবার চেষ্টা করুন।',
                'Could not submit. Sign in and try again.',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('ডাক্তার প্রোফাইল', 'Doctor profile'))),
    body: profile == null
        ? Center(
            child: failed
                ? TextButton.icon(
                    onPressed: load,
                    icon: const Icon(Icons.refresh),
                    label: Text(t('আবার চেষ্টা করুন', 'Retry')),
                  )
                : const CircularProgressIndicator(),
          )
        : RefreshIndicator(
            onRefresh: load,
            child: DoctorProfileContent(
              profile: widget.profileOnly
                  ? {...profile!, 'instantAvailable': false}
                  : profile!,
              english: widget.language == AppLanguage.english,
              upcomingSlots: upcomingSlots,
              reviewPreview: reviewPreview,
              onInstant: () => book(true),
              onSchedule: () => book(false),
              onService: (service, instant) => book(instant, service),
              onHomeService: (service) async {
                ProviderTraffic.of(widget.api)
                    .contacted('DOCTOR', widget.doctorId);
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => _onSiteBooking(
                      api: widget.api,
                      language: widget.language,
                      doctorId: widget.doctorId,
                      profile: profile!,
                      service: service,
                    ),
                  ),
                );
                if (mounted) load();
              },
              onComplaint: complain,
              onReviews: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DoctorReviewsScreen(
                    api: widget.api,
                    language: widget.language,
                    doctorId: widget.doctorId,
                  ),
                ),
              ),
            ),
          ),
  );
}

/// Home visits check the customer's area first; clinic services book directly.
Widget _onSiteBooking({
  required AuthApi api,
  required AppLanguage language,
  required String doctorId,
  required Map<String, dynamic> profile,
  required Map<String, dynamic> service,
}) {
  if (service['mode'] != 'CLINIC_VISIT') {
    return _DoctorHomeVisitCheckScreen(
      api: api,
      language: language,
      doctorId: doctorId,
      service: service,
    );
  }
  final clinic = profile['clinic'] as Map?;
  return _DiscoveryBookingScreen(
    api: api,
    language: language,
    item: {
      'offeringId': service['id'],
      'title': service['title'],
      'name': profile['name'],
      'clinicName': clinic?['name'],
      'clinicAddress': clinic?['address'],
    },
    species:
        (service['species'] as List? ?? []).whereType<String>().firstOrNull ??
        '',
    mode: 'CLINIC_VISIT',
  );
}

class ConsultationTypeScreen extends StatefulWidget {
  const ConsultationTypeScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
    required this.profile,
    this.initialService,
    this.initialInstant = false,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final Map<String, dynamic> profile;
  final Map<String, dynamic>? initialService;
  final bool initialInstant;
  @override
  State<ConsultationTypeScreen> createState() => _ConsultationTypeScreenState();
}

class _ConsultationTypeScreenState extends State<ConsultationTypeScreen> {
  late int mode = widget.initialInstant ? 2 : 0;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  void proceed() {
    if (mode != 2) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DoctorServiceAnimalPickerScreen(
            api: widget.api,
            language: widget.language,
            doctorId: widget.doctorId,
            doctorName: widget.profile['name']?.toString(),
            instantAvailable: widget.profile['instantAvailable'] == true,
          ),
        ),
      );
      return;
    }
    final service = widget.initialService;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DoctorBookingScreen(
          api: widget.api,
          language: widget.language,
          doctorId: widget.doctorId,
          doctorName: widget.profile['name']?.toString(),
          instant: true,
          service: service,
          consultationTypeLabel: t('জরুরি (এখনই)', 'Urgent (now)'),
          fee: instantFee(service),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _buildTelemedContent));

  Widget _buildTelemedContent(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final scheduled =
        widget.profile['scheduledEnabled'] == true &&
        widget.profile['hasHours'] == true;
    final urgent = widget.profile['instantAvailable'] == true;
    final modes = [if (scheduled) 0, if (scheduled) 1, if (urgent) 2];
    if (modes.isNotEmpty && !modes.contains(mode)) mode = modes.first;
    final name = widget.profile['name']?.toString() ?? t('ডাক্তার', 'Doctor');
    final labels = [
      t('চ্যাট পরামর্শ', 'Chat consultation'),
      t('ভিডিও কল', 'Video call'),
      t('জরুরি (এখনই)', 'Urgent (now)'),
    ];
    final descriptions = [
      t('অ্যাপয়েন্টমেন্টে চ্যাট করুন', 'Chat during your appointment'),
      t('সময় বেছে অ্যাপয়েন্টমেন্ট', 'Schedule an appointment'),
      t('ডাক্তারের সাড়ার অপেক্ষা করুন', 'Wait for the doctor to accept'),
    ];
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leading: BackButton(onPressed: () => Navigator.maybePop(context)),
        title: Text(t('পরামর্শ নিন', 'Get a consultation')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: s.primaryContainer,
                    foregroundColor: s.onPrimaryContainer,
                    child: Text(name.characters.firstOrNull ?? '?'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          widget.profile['specialization']?.toString() ??
                              t('পশু চিকিৎসক', 'Veterinarian'),
                        ),
                        if (widget.profile['rating'] != null)
                          Text(
                            t(
                              'রেটিং ${_numLabel(widget.profile['rating'], false)}',
                              'Rating ${widget.profile['rating']}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t('পরামর্শের ধরন', 'Consultation type'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          for (final m in modes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => mode = m),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: mode == m ? s.primaryContainer : s.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: mode == m ? s.primary : s.outlineVariant,
                      width: mode == m ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        [
                          Icons.chat_bubble_outline,
                          Icons.videocam_outlined,
                          Icons.warning_amber_outlined,
                        ][m],
                        color: s.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              labels[m],
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              descriptions[m],
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '৳${bookingMoney(widget.initialService?['priceBdt'], widget.language == AppLanguage.english)}',
                        style: TextStyle(
                          color: s.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: s.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              t(
                'অস্ত্রোপচার বা গুরুতর অবস্থায় টেলিমেডিসিন যথেষ্ট নয়। ডাক্তার সরাসরি দেখার পরামর্শ দিতে পারেন।',
                'Telemedicine may not be sufficient for surgery or serious conditions. Your doctor may recommend an in person visit.',
              ),
              style: TextStyle(color: s.onSecondaryContainer),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: modes.isEmpty ? null : proceed,
          child: Text(t('পরবর্তী', 'Next')),
        ),
      ),
    );
  }
}

class PaymentConsentScreen extends StatefulWidget {
  const PaymentConsentScreen({
    super.key,
    required this.language,
    required this.doctor,
    required this.animal,
    required this.type,
    required this.fee,
    this.balance,
    this.allowWallet = false,
  });
  final AppLanguage language;
  final String doctor, animal, type, fee;
  final num? balance;
  final bool allowWallet;
  @override
  State<PaymentConsentScreen> createState() => _PaymentConsentScreenState();
}

class _PaymentConsentScreenState extends State<PaymentConsentScreen> {
  late bool wallet =
      widget.allowWallet &&
      widget.balance != null &&
      widget.balance! >= (num.tryParse(widget.fee) ?? double.infinity);
  final consent = [false, false, false];
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  String get feeText =>
      _numLabel(widget.fee, widget.language == AppLanguage.english);
  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _buildTelemedContent));

  Widget _buildTelemedContent(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    Widget method(
      bool value,
      IconData icon,
      String title,
      String subtitle,
    ) => InkWell(
      onTap:
          value &&
              (!widget.allowWallet ||
                  widget.balance == null ||
                  widget.balance! <
                      (num.tryParse(widget.fee) ?? double.infinity))
          ? null
          : () => setState(() => wallet = value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: wallet == value ? s.primaryContainer : s.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: wallet == value ? s.primary : s.outlineVariant,
            width: wallet == value ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: s.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            if (wallet == value) Icon(Icons.check, color: s.primary),
          ],
        ),
      ),
    );
    final checks = [
      t(
        'চ্যাট ও কল অ্যাপের ভেতরেই হবে। ফোন নম্বর, WhatsApp বা Facebook শেয়ার করা যাবে না।',
        'Keep chats and calls in the app. Do not share phone numbers or social accounts.',
      ),
      t(
        'টেলিমেডিসিন পরামর্শের সীমা বুঝেছি। জরুরি অবস্থায় সরাসরি ডাক্তার দরকার হতে পারে।',
        'I understand the limits of telemedicine. Urgent conditions may require an in person visit.',
      ),
      t(
        'পেমেন্টের শর্ত ও ফেরতের নিয়ম বুঝেছি।',
        'I understand the payment and refund terms.',
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leading: BackButton(onPressed: () => Navigator.maybePop(context)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('পেমেন্ট ও সম্মতি', 'Payment and consent')),
            Text(
              t('ধাপ ২ / ৩', 'Step 2 / 3'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  for (final row in [
                    (t('ডাক্তার', 'Doctor'), widget.doctor),
                    (t('প্রাণী', 'Animal'), widget.animal),
                    (t('ধরন', 'Type'), widget.type),
                    (t('ফি', 'Fee'), '৳$feeText'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.$1,
                              style: TextStyle(color: s.onSurfaceVariant),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              row.$2,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t('পরিশোধের মাধ্যম', 'Payment method'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          if (widget.allowWallet)
            method(
              true,
              Icons.account_balance_wallet_outlined,
              t('ওয়ালেট', 'Wallet'),
              t(
                'ব্যালান্স ৳ ${_numLabel(widget.balance ?? 0, false)}',
                'Balance ৳ ${widget.balance ?? '—'}',
              ),
            ),
          method(
            false,
            Icons.lock_outline,
            t('অনলাইন পেমেন্ট', 'Online payment'),
            t('কার্ড / মোবাইল ব্যাংকিং', 'Card / mobile banking'),
          ),
          const SizedBox(height: 8),
          Text(
            t('সম্মতি', 'Consent'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < checks.length; i++)
                  CheckboxListTile(
                    value: consent[i],
                    onChanged: (v) => setState(() => consent[i] = v ?? false),
                    title: Text(
                      checks[i],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
              ],
            ),
          ),
          if (widget.allowWallet)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t(
                  'ওয়ালেটের টাকা শুধু প্ল্যাটফর্মের সেবা ব্যবহার করা যায়, তোলা যায় না।',
                  'Wallet funds can be used for platform services and cannot be withdrawn.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: consent.every((v) => v)
              ? () => Navigator.pop(context, wallet)
              : null,
          icon: const Icon(Icons.lock_outline),
          label: Text(t('৳ $feeText পরিশোধ করুন', 'Pay ৳ $feeText')),
        ),
      ),
    );
  }
}

/// Presentation uses only public profile data returned by the server.
String _numLabel(Object value, bool english) {
  final text = '$value';
  if (english) return text;
  return text.split('').map((ch) {
    final index = '0123456789'.indexOf(ch);
    return index >= 0 ? '০১২৩৪৫৬৭৮৯'[index] : ch;
  }).join();
}

/// Slots and dates are shown in Bangladesh time, whatever the phone's zone is.
DateTime _toDhaka(DateTime value) =>
    value.toUtc().add(const Duration(hours: 6));

String _timeLabel(DateTime local, bool english) {
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  if (english) {
    return '$hour12:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
  }
  final period = switch (local.hour) {
    < 5 => 'রাত',
    < 12 => 'সকাল',
    < 16 => 'দুপুর',
    < 18 => 'বিকাল',
    < 20 => 'সন্ধ্যা',
    _ => 'রাত',
  };
  return '$period ${_numLabel('$hour12:$minute', false)}';
}

String _dayLabel(DateTime local, bool english) {
  final now = _toDhaka(DateTime.now());
  final today = DateTime.utc(now.year, now.month, now.day);
  final day = DateTime.utc(local.year, local.month, local.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return english ? 'Today' : 'আজ';
  if (diff == 1) return english ? 'Tomorrow' : 'আগামীকাল';
  return _numLabel('${local.day}/${local.month}', english);
}

String _weekdayShort(DateTime local, bool english) {
  const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const bn = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র', 'শনি', 'রবি'];
  return english ? en[local.weekday - 1] : bn[local.weekday - 1];
}

const _dpGreen = Color(0xFF1F6B4F);
const _dpInk = Color(0xFF18211E);
const _dpSub = Color(0xFF2B3732);
const _dpMuted = Color(0xFF5B6661);
const _dpFaint = Color(0xFF8A948F);
const _dpBorder = Color(0xFFE1E7E4);
const _dpLine = Color(0xFFEEF2F0);
const _dpPage = Color(0xFFF4F6F5);
const _dpSoft = Color(0xFFE7F4EE);
const _dpAvatarBg = Color(0xFFDDEFE7);
const _dpAmberBg = Color(0xFFFFF6E0);
const _dpAmberFg = Color(0xFF7A5200);
const _dpRedBg = Color(0xFFFBECEC);
const _dpRed = Color(0xFF8E2A2A);
const _dpSlateBg = Color(0xFFEEF2F7);
const _dpSlate = Color(0xFF334155);
const _dpChipBorder = Color(0xFFCBD5D0);

TextStyle _dpStyle(
  double size, {
  FontWeight w = FontWeight.w400,
  Color? color,
  double? height,
}) => TextStyle(
  fontSize: size,
  fontWeight: w,
  color: color ?? _dpInk,
  height: height,
);

BoxDecoration _dpCard({double radius = 16}) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _dpBorder),
);

Widget _dpChip(String label, {required Color bg, required Color fg}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: _dpStyle(12, w: FontWeight.w500, color: fg),
      ),
    );

Widget _dpAvatar(String? url) => Container(
  width: 88,
  height: 88,
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: _dpAvatarBg,
    border: Border.all(color: Colors.white, width: 4),
  ),
  child: url == null
      ? const Icon(Icons.person_outline, size: 40, color: _dpGreen)
      : Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.person_outline, size: 40, color: _dpGreen),
        ),
);

Widget _dpSecondaryButton(IconData icon, String label) => Container(
  height: 40,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    border: Border.all(color: _dpChipBorder),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: _dpInk),
      const SizedBox(width: 6),
      Text(label, style: _dpStyle(13, w: FontWeight.w500)),
    ],
  ),
);

Widget _dpPrimaryButton(String label, VoidCallback? onTap, {IconData? icon}) =>
    SizedBox(
      width: double.infinity,
      height: 46,
      child: icon == null
          ? FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: _dpGreen,
                disabledBackgroundColor: _dpLine,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                label,
                style: _dpStyle(
                  15,
                  w: FontWeight.w500,
                  color: onTap == null ? _dpMuted : Colors.white,
                ),
              ),
            )
          : FilledButton.icon(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: _dpGreen,
                disabledBackgroundColor: _dpLine,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: Icon(
                icon,
                size: 20,
                color: onTap == null ? _dpMuted : Colors.white,
              ),
              label: Text(
                label,
                style: _dpStyle(
                  15,
                  w: FontWeight.w500,
                  color: onTap == null ? _dpMuted : Colors.white,
                ),
              ),
            ),
    );

List<DateTime> _dpSlotsOn(DateTime day, List<DateTime> slots) =>
    slots.where((slot) {
      final local = _toDhaka(slot);
      return local.year == day.year &&
          local.month == day.month &&
          local.day == day.day;
    }).toList();

int _dpHour12(int hour) => hour % 12 == 0 ? 12 : hour % 12;

String _dpRange(List<DateTime> slots, bool english) {
  final first = _toDhaka(slots.first);
  final last = _toDhaka(slots.last).add(const Duration(minutes: 20));
  return '${_numLabel(_dpHour12(first.hour), english)}–'
      '${_numLabel(_dpHour12(last.hour), english)}';
}

String _dpAreaName(Map<String, dynamic> area, bool english) => english
    ? '${area['name'] ?? ''}'
    : '${area['nameBn'] ?? area['name'] ?? ''}';

String _dpAgo(String? iso, bool english) {
  final parsed = iso == null ? null : DateTime.tryParse(iso);
  if (parsed == null) return '';
  final days = DateTime.now().difference(parsed).inDays;
  if (days <= 0) return english ? 'Today' : 'আজ';
  return english ? '$days days ago' : '${_numLabel(days, false)} দিন আগে';
}

double _dpShare(List<Map<String, dynamic>> reviews, int star) {
  if (reviews.isEmpty) return 0;
  final count = reviews
      .where((r) => (r['rating'] as num?)?.round() == star)
      .length;
  return count / reviews.length;
}

Widget _dpBar(int star, double share, bool english) => Row(
  children: [
    SizedBox(
      width: 10,
      child: Text(
        _numLabel(star, english),
        style: _dpStyle(11, color: _dpMuted),
      ),
    ),
    const SizedBox(width: 6),
    Expanded(
      child: Container(
        height: 6,
        decoration: BoxDecoration(
          color: _dpLine,
          borderRadius: BorderRadius.circular(3),
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: share,
          child: Container(
            decoration: BoxDecoration(
              color: _dpGreen,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  ],
);

Widget _dpReviewRow(Map<String, dynamic> review, bool english) {
  final comment = review['comment']?.toString().trim() ?? '';
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Icon(Icons.star_rounded, size: 16, color: _dpGreen),
          const SizedBox(width: 4),
          Text(
            _numLabel(review['rating'] ?? '', english),
            style: _dpStyle(13, w: FontWeight.w500),
          ),
          const Spacer(),
          Text(
            _dpAgo(review['createdAt']?.toString(), english),
            style: _dpStyle(11, color: _dpMuted),
          ),
        ],
      ),
      if (comment.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(comment, style: _dpStyle(13, color: _dpSub, height: 1.6)),
      ],
    ],
  );
}

class DoctorProfileContent extends StatelessWidget {
  const DoctorProfileContent({
    super.key,
    required this.profile,
    required this.english,
    required this.onInstant,
    required this.onSchedule,
    required this.onService,
    required this.onComplaint,
    this.onReviews,
    this.onHomeService,
    this.upcomingSlots = const [],
    this.reviewPreview = const [],
  });
  final Map<String, dynamic> profile;
  final List<DateTime> upcomingSlots;
  final List<Map<String, dynamic>> reviewPreview;
  final bool english;
  final VoidCallback onInstant, onSchedule, onComplaint;
  final VoidCallback? onReviews;
  final void Function(Map<String, dynamic>, bool) onService;

  /// Books a home visit or a clinic service.
  final void Function(Map<String, dynamic>)? onHomeService;
  String t(String bn, String en) => english ? en : bn;
  String? text(String key) {
    final value = profile[key]?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Widget build(BuildContext context) {
    final online = profile['online'] == true;
    final instant = profile['instantAvailable'] == true;
    final scheduled =
        profile['scheduledEnabled'] == true && profile['hasHours'] == true;
    final services = (profile['services'] as List? ?? [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    final areas = (profile['areas'] as List? ?? [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    final ratingCount = profile['ratingCount'] as num? ?? 0;
    final rating = num.tryParse('${profile['rating'] ?? ''}');
    final experience = text('experienceYears');
    final bio = text('bio');
    final registrationNo = text('registrationNo');
    final photoUrl = text('photoUrl');
    final name = text('name') ?? t('ডাক্তার', 'Doctor');
    final identity = [
      text('degree'),
      text('specialization'),
    ].whereType<String>().join(' · ');
    final locationLine = [
      if (areas.isNotEmpty) _dpAreaName(areas.first, english),
      if (experience != null)
        t(
          '${_numLabel(experience, false)} বছর অভিজ্ঞতা',
          '${_numLabel(experience, true)} years experience',
        ),
    ].where((part) => part.isNotEmpty).join(' · ');

    final now = DateTime.now();
    final futureSlots = upcomingSlots.where((s) => s.isAfter(now)).toList();
    final nextSlot = futureSlots.isEmpty ? null : futureSlots.first;
    final today = _toDhaka(now);
    final startDay = DateTime.utc(today.year, today.month, today.day);
    final week = [
      for (var i = 0; i < 7; i++)
        (
          date: startDay.add(Duration(days: i)),
          slots: _dpSlotsOn(startDay.add(Duration(days: i)), futureSlots),
        ),
    ];

    final ctaLabel = instant
        ? t('জরুরি কল বুক করুন', 'Book urgent call')
        : scheduled
        ? t('সময় নিয়ে বুক করুন', 'Schedule a consultation')
        : t('বুকিং বন্ধ', 'Booking closed');
    final VoidCallback? ctaAction = instant
        ? onInstant
        : scheduled
        ? onSchedule
        : null;
    final statusLabel = online
        ? t('অনলাইনে আছে', 'Online now')
        : t('অফলাইন', 'Offline');
    final statusFg = online ? _dpGreen : _dpMuted;
    final statusBg = online ? _dpSoft : _dpLine;
    final ratingLabel = rating != null && ratingCount > 0
        ? '★ ${_numLabel(rating.toStringAsFixed(1), english)} · '
              '${_numLabel(ratingCount, english)} ${t('রিভিউ', 'reviews')}'
        : '★ ${t('এখনও রেটিং নেই', 'No ratings yet')}';

    final header = Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _dpBorder)),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 96,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_dpGreen, Color.lerp(_dpGreen, Colors.black, 0.22)!],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 52, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dpAvatar(photoUrl),
                const SizedBox(height: 10),
                Text(
                  name,
                  style: _dpStyle(21, w: FontWeight.w500, height: 1.3),
                ),
                if (identity.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    identity,
                    style: _dpStyle(13, color: _dpMuted, height: 1.5),
                  ),
                ],
                if (locationLine.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(locationLine, style: _dpStyle(12, color: _dpMuted)),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _dpChip(ratingLabel, bg: _dpAmberBg, fg: _dpAmberFg),
                    if (registrationNo != null)
                      _dpChip(
                        t(
                          'রেজিস্ট্রেশন নম্বর $registrationNo',
                          'Registration no. $registrationNo',
                        ),
                        bg: _dpPage,
                        fg: _dpSub,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final actionCard = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _dpCard(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusFg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusLabel,
                    style: _dpStyle(12, w: FontWeight.w500, color: statusFg),
                  ),
                ],
              ),
            ),
            if (nextSlot != null) ...[
              const SizedBox(height: 8),
              Text(
                t(
                  'পরবর্তী স্লট: ${_dayLabel(_toDhaka(nextSlot), false)} ${_timeLabel(_toDhaka(nextSlot), false)}',
                  'Next slot: ${_dayLabel(_toDhaka(nextSlot), true)} ${_timeLabel(_toDhaka(nextSlot), true)}',
                ),
                style: _dpStyle(12, color: _dpMuted),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dpSecondaryButton(
                    Icons.chat_bubble_outline,
                    t('বার্তা', 'Message'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _dpSecondaryButton(
                    Icons.favorite_border,
                    t('অনুসরণ', 'Follow'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _dpPrimaryButton(
              ctaLabel,
              ctaAction,
              icon: instant ? Icons.videocam_outlined : null,
            ),
          ],
        ),
      ),
    );

    Widget stat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: _dpCard(radius: 12),
        child: Column(
          children: [
            Text(value, style: _dpStyle(18, w: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: _dpStyle(11, color: _dpMuted),
            ),
          ],
        ),
      ),
    );

    final statsRow = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          stat(_numLabel(services.length, english), t('সেবা', 'Services')),
          const SizedBox(width: 8),
          stat(
            experience == null ? '—' : _numLabel(experience, english),
            t('বছর অভিজ্ঞতা', 'Years experience'),
          ),
          const SizedBox(width: 8),
          stat(_numLabel(ratingCount, english), t('রিভিউ', 'Reviews')),
        ],
      ),
    );

    Widget serviceCard(Map<String, dynamic> service) {
      final mode = service['mode'];
      final isHome =
          (mode == 'HOME_VISIT' || mode == 'CLINIC_VISIT') &&
          onHomeService != null;
      final isUrgent = mode == 'EMERGENCY_CALL' && instant;
      return _ProfileServiceTile(
        service: service,
        english: english,
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _DoctorServiceDetailScreen(
              service: service,
              english: english,
              instant: instant,
              scheduled: scheduled,
              onService: onService,
              onHomeService: onHomeService,
            ),
          ),
        ),
        actionLabel: isHome
            ? t('সময় নির্বাচন করুন', 'Choose a time')
            : isUrgent
            ? t('জরুরি কল বুক করুন', 'Book urgent call')
            : null,
        actionColor: isUrgent ? _dpRed : _dpGreen,
        onAction: isHome
            ? () => onHomeService!(service)
            : isUrgent
            ? () => onService(service, true)
            : null,
      );
    }

    final servicesSection = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  t('সেবাসমূহ', 'Services'),
                  style: _dpStyle(16, w: FontWeight.w500),
                ),
              ),
              Text(
                t(
                  '${_numLabel(services.length, false)}টি সক্রিয়',
                  '${_numLabel(services.length, true)} active',
                ),
                style: _dpStyle(12, color: _dpMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // This page keeps a light palette in both themes.
          Theme(
            data: PraniDoctorUserApp.themeFor(Brightness.light),
            child: _ProfileServices(
              services: services,
              english: english,
              clinic: profile['clinic'] as Map?,
              card: serviceCard,
            ),
          ),
        ],
      ),
    );

    final plan = (profile['homePlan'] as List? ?? []).whereType<Map>().toList();
    final homePlan = plan.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Theme(
              data: PraniDoctorUserApp.themeFor(Brightness.light),
              child: _HomePlanSection(plan: plan, english: english),
            ),
          );

    final availability = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('প্রাপ্যতা', 'Availability'),
            style: _dpStyle(16, w: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _dpCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (final day in week)
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _weekdayShort(day.date, english),
                              style: _dpStyle(11, color: _dpMuted),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: day.slots.isEmpty ? _dpPage : _dpSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                day.slots.isEmpty
                                    ? t('বন্ধ', 'Off')
                                    : _dpRange(day.slots, english),
                                textAlign: TextAlign.center,
                                style: _dpStyle(
                                  11,
                                  w: FontWeight.w500,
                                  color: day.slots.isEmpty
                                      ? _dpFaint
                                      : _dpGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'অনলাইন স্ট্যাটাস বন্ধ থাকলে নতুন অনুরোধ আসবে না।',
                    'New requests will not come in while online status is off.',
                  ),
                  style: _dpStyle(12, color: _dpMuted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final about = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('ডাক্তার সম্পর্কে', 'About the doctor'),
            style: _dpStyle(16, w: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _dpCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (bio != null)
                  Text(bio, style: _dpStyle(14, color: _dpSub, height: 1.65)),
                if (areas.isNotEmpty) ...[
                  if (bio != null) const SizedBox(height: 12),
                  Text(
                    t('সেবার এলাকা', 'Service areas'),
                    style: _dpStyle(12, w: FontWeight.w500, color: _dpMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final area in areas)
                        _dpChip(
                          _dpAreaName(area, english),
                          bg: _dpPage,
                          fg: _dpSub,
                        ),
                    ],
                  ),
                ],
                if (bio == null && areas.isEmpty)
                  Text(
                    t('এখনও তথ্য দেওয়া হয়নি।', 'No details added yet.'),
                    style: _dpStyle(13, color: _dpMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final reviewsSection = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  t('রিভিউ', 'Reviews'),
                  style: _dpStyle(16, w: FontWeight.w500),
                ),
              ),
              if (onReviews != null)
                InkWell(
                  onTap: onReviews,
                  child: Text(
                    t('রিভিউ দেখুন', 'View reviews'),
                    style: _dpStyle(12, w: FontWeight.w500, color: _dpGreen),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _dpCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Column(
                        children: [
                          Text(
                            rating == null
                                ? '—'
                                : _numLabel(rating.toStringAsFixed(1), english),
                            style: _dpStyle(30, w: FontWeight.w500),
                          ),
                          Text(
                            t(
                              '${_numLabel(ratingCount, false)} রিভিউ',
                              '${_numLabel(ratingCount, true)} reviews',
                            ),
                            style: _dpStyle(11, color: _dpMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: [
                          for (final star in [5, 4, 3, 2, 1])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: _dpBar(
                                star,
                                _dpShare(reviewPreview, star),
                                english,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (reviewPreview.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.only(top: 12),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _dpBorder)),
                    ),
                    child: _dpReviewRow(reviewPreview.first, english),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final complaint = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Center(
        child: TextButton.icon(
          onPressed: onComplaint,
          icon: const Icon(Icons.flag_outlined, size: 16, color: _dpMuted),
          label: Text(
            t('অভিযোগ জানান', 'Report a concern'),
            style: _dpStyle(13, w: FontWeight.w500, color: _dpMuted),
          ),
        ),
      ),
    );

    return ColoredBox(
      color: _dpPage,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          header,
          actionCard,
          statsRow,
          servicesSection,
          homePlan,
          availability,
          about,
          reviewsSection,
          complaint,
        ],
      ),
    );
  }
}

class _ProfileIdRow extends StatelessWidget {
  const _ProfileIdRow({
    required this.label,
    required this.value,
    required this.english,
  });
  final String label, value;
  final bool english;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: english ? 'Copy ID' : 'আইডি কপি করুন',
          icon: const Icon(Icons.copy_outlined, size: 20),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: value));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(english ? 'ID copied' : 'আইডি কপি হয়েছে'),
                ),
              );
            }
          },
        ),
      ],
    );
  }
}

/// Services grouped as online, home visit and clinic, filtered by animal.
class _ProfileServices extends StatefulWidget {
  const _ProfileServices({
    required this.services,
    required this.english,
    required this.card,
    this.clinic,
  });
  final List<Map<String, dynamic>> services;
  final bool english;
  final Map? clinic;
  final Widget Function(Map<String, dynamic>) card;
  @override
  State<_ProfileServices> createState() => _ProfileServicesState();
}

class _ProfileServicesState extends State<_ProfileServices> {
  String? chosen;
  List<String> speciesOf(Map s) =>
      (s['species'] as List? ?? []).whereType<String>().toList();
  String modeOf(Map s) => switch (s['mode']) {
    'ONLINE_CONSULTATION' || 'HOME_VISIT' || 'CLINIC_VISIT' => '${s['mode']}',
    _ => 'EMERGENCY',
  };

  @override
  Widget build(BuildContext context) {
    final species = {for (final s in widget.services) ...speciesOf(s)};
    final selected = species.contains(chosen) ? chosen : null;
    final visible = widget.services
        .where((s) => selected == null || speciesOf(s).contains(selected))
        .toList();
    final address = [
      widget.clinic?['name'],
      widget.clinic?['address'],
    ].whereType<String>().join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (species.length > 1)
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(widget.english ? 'All animals' : 'সব প্রাণী'),
                selected: selected == null,
                onSelected: (_) => setState(() => chosen = null),
              ),
              for (final code in species)
                ChoiceChip(
                  label: Text(_profileSpeciesName(code, widget.english)),
                  selected: selected == code,
                  onSelected: (_) => setState(() => chosen = code),
                ),
            ],
          ),
        for (final mode in const [
          'ONLINE_CONSULTATION',
          'HOME_VISIT',
          'CLINIC_VISIT',
          'EMERGENCY',
        ])
          if (visible.any((s) => modeOf(s) == mode)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(
                careModeName(mode, widget.english),
                style: _dpStyle(14, w: FontWeight.w500, color: _dpSub),
              ),
            ),
            if (mode == 'CLINIC_VISIT' && address.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(address, style: _dpStyle(12, color: _dpMuted)),
              ),
            for (final s in visible.where((s) => modeOf(s) == mode))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: widget.card(s),
              ),
          ],
      ],
    );
  }
}

/// Where and when the doctor makes home visits over the coming month.
class _HomePlanSection extends StatefulWidget {
  const _HomePlanSection({required this.plan, required this.english});
  final List<Map> plan;
  final bool english;
  @override
  State<_HomePlanSection> createState() => _HomePlanSectionState();
}

class _HomePlanSectionState extends State<_HomePlanSection> {
  static const preview = 5;
  bool all = false;
  String t(String bn, String en) => widget.english ? en : bn;
  String time(int minute) =>
      _timeLabel(DateTime.utc(2000, 1, 1, 0, minute), widget.english);

  @override
  Widget build(BuildContext context) {
    final rows = all ? widget.plan : widget.plan.take(preview).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('হোম ভিজিটের শিডিউল', 'Home visit schedule'),
          style: _dpStyle(16, w: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: _dpCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const Divider(height: 20, color: _dpLine),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            planDateLabel('${row['date']}', widget.english),
                            style: _dpStyle(14, w: FontWeight.w500),
                          ),
                          Text(
                            '${time(row['startMinute'] as int)} – ${time(row['endMinute'] as int)}',
                            style: _dpStyle(12, color: _dpMuted, height: 1.5),
                          ),
                          Text(
                            (row['area'] as Map)[widget.english
                                    ? 'name'
                                    : 'nameBn']
                                .toString(),
                            style: _dpStyle(13, color: _dpSub, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    row['freeSlots'] == 0
                        ? _dpChip(
                            t('ফাঁকা নেই', 'Full'),
                            bg: _dpPage,
                            fg: _dpSub,
                          )
                        : _dpChip(
                            t(
                              '${_numLabel(row['freeSlots'], false)}টি সময় ফাঁকা',
                              '${row['freeSlots']} free',
                            ),
                            bg: _dpSoft,
                            fg: _dpGreen,
                          ),
                  ],
                ),
              ],
              if (!all && widget.plan.length > preview)
                TextButton(
                  onPressed: () => setState(() => all = true),
                  child: Text(t('পুরো শিডিউল দেখুন', 'Show full schedule')),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

IconData _serviceIcon(dynamic mode) => switch (mode) {
  'CLINIC_VISIT' => Icons.local_hospital_outlined,
  'HOME_VISIT' || 'EMERGENCY_HOME' => Icons.home_outlined,
  'EMERGENCY_CALL' => Icons.bolt_outlined,
  'ONLINE_CONSULTATION' => Icons.videocam_outlined,
  _ => Icons.medical_services_outlined,
};

/// Friendly Bengali/English names for service species codes. Unknown codes
/// (e.g. new bird species) fall back to a readable form so nothing raw shows.
String _profileSpeciesName(String code, bool english) => switch (code) {
  'cat' => english ? 'Cat' : 'বিড়াল',
  'dog' => english ? 'Dog' : 'কুকুর',
  'rabbit' => english ? 'Rabbit' : 'খরগোশ',
  'bird' => english ? 'Bird' : 'পাখি',
  'reptile' => english ? 'Reptile' : 'সরীসৃপ',
  'other_pet' => english ? 'Other pet' : 'অন্য পোষা',
  'cow' => english ? 'Cow' : 'গরু',
  'goat' => english ? 'Goat' : 'ছাগল',
  'hen' => english ? 'Hen' : 'মুরগি',
  'duck' => english ? 'Duck' : 'হাঁস',
  _ =>
    code.startsWith('bird_')
        ? english
              ? code.substring(5).replaceAll('_', ' ')
              : 'পাখি'
        : code,
};

({String label, Color bg, Color fg, IconData icon}) _dpModeStyle(
  dynamic mode,
  bool english,
) => switch (mode) {
  'ONLINE_CONSULTATION' => (
    label: english ? 'Online' : 'অনলাইন',
    bg: _dpSoft,
    fg: _dpGreen,
    icon: Icons.videocam_outlined,
  ),
  'HOME_VISIT' => (
    label: english ? 'Home visit' : 'হোম ভিজিট',
    bg: _dpSlateBg,
    fg: _dpSlate,
    icon: Icons.home_outlined,
  ),
  'CLINIC_VISIT' => (
    label: english ? 'Clinic' : 'ক্লিনিক',
    bg: _dpSlateBg,
    fg: _dpSlate,
    icon: Icons.local_hospital_outlined,
  ),
  'EMERGENCY_HOME' => (
    label: english ? 'Urgent' : 'জরুরি',
    bg: _dpRedBg,
    fg: _dpRed,
    icon: Icons.bolt,
  ),
  'EMERGENCY_CALL' => (
    label: english ? 'Urgent call' : 'তাৎক্ষণিক',
    bg: _dpRedBg,
    fg: _dpRed,
    icon: Icons.bolt,
  ),
  _ => (
    label: english ? 'Service' : 'সেবা',
    bg: _dpPage,
    fg: _dpSub,
    icon: Icons.medical_services_outlined,
  ),
};

String _priceText(dynamic raw, bool english) => bookingMoney(raw, english);

/// True when calling now costs something else than a scheduled consultation.
bool separateInstantFee(Map service) =>
    service['mode'] == 'ONLINE_CONSULTATION' &&
    acceptsBooking(service, 'INSTANT') &&
    num.tryParse('${instantFee(service)}') !=
        num.tryParse('${service['priceBdt']}');

class _ProfileServiceTile extends StatelessWidget {
  const _ProfileServiceTile({
    required this.service,
    required this.english,
    required this.onTap,
    this.actionLabel,
    this.actionColor = _dpGreen,
    this.onAction,
  });
  final Map<String, dynamic> service;
  final bool english;
  final VoidCallback onTap;
  final String? actionLabel;
  final Color actionColor;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final style = _dpModeStyle(service['mode'], english);
    final title =
        service['title']?.toString() ?? (english ? 'Service' : 'সেবা');
    final description = service['description']?.toString().trim();
    final duration = service['durationMinutes'];
    final includes = (service['includes'] as List? ?? [])
        .map((e) => e.toString())
        .take(3)
        .toList();
    final species = (service['species'] as List? ?? [])
        .whereType<String>()
        .map((s) => _profileSpeciesName(s, english))
        .toList();
    return Container(
      decoration: _dpCard(),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: style.bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(style.icon, size: 22, color: style.fg),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: _dpStyle(15, w: FontWeight.w500),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: style.bg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                style.label,
                                style: _dpStyle(
                                  11,
                                  w: FontWeight.w500,
                                  color: style.fg,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (description != null && description.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _dpStyle(12, color: _dpMuted, height: 1.5),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (species.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in species.take(4))
                      _dpChip(name, bg: _dpSlateBg, fg: _dpSlate),
                  ],
                ),
              ],
              if (includes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in includes)
                      _dpChip(item, bg: _dpPage, fg: _dpSub),
                  ],
                ),
              ],
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: _dpLine)),
                ),
                child: Row(
                  children: [
                    Text(
                      '৳${_priceText(service['priceBdt'], english)}',
                      style: _dpStyle(18, w: FontWeight.w500),
                    ),
                    if (separateInstantFee(service))
                      Flexible(
                        child: Text(
                          english
                              ? ' · Call now ৳${_priceText(instantFee(service), true)}'
                              : ' · এখনই কল ৳${_priceText(instantFee(service), false)}',
                          style: _dpStyle(12, color: _dpMuted),
                        ),
                      )
                    else if (duration != null)
                      Text(
                        english
                            ? ' · $duration min'
                            : ' · ${_numLabel(duration, false)} মিনিট',
                        style: _dpStyle(12, color: _dpMuted),
                      ),
                    const Spacer(),
                    if (actionLabel == null)
                      Text(
                        english ? 'Details ›' : 'বিস্তারিত ›',
                        style: _dpStyle(
                          12,
                          w: FontWeight.w500,
                          color: _dpGreen,
                        ),
                      ),
                  ],
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: onAction,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: actionColor),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      actionLabel!,
                      style: _dpStyle(
                        13,
                        w: FontWeight.w500,
                        color: actionColor,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DoctorServiceDetailScreen extends StatelessWidget {
  const _DoctorServiceDetailScreen({
    required this.service,
    required this.english,
    required this.instant,
    required this.scheduled,
    required this.onService,
    this.onHomeService,
  });
  final Map<String, dynamic> service;
  final bool english, instant, scheduled;
  final void Function(Map<String, dynamic>, bool) onService;
  final void Function(Map<String, dynamic>)? onHomeService;
  String t(String bn, String en) => english ? en : bn;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final mode = service['mode'];
    final home = mode == 'HOME_VISIT' || mode == 'EMERGENCY_HOME';
    final modes = service['bookingModes'] as List? ?? [];
    final canInstant =
        instant &&
        (mode == 'EMERGENCY_CALL' || mode == 'ONLINE_CONSULTATION') &&
        (modes.isEmpty || modes.contains('INSTANT'));
    final canSchedule =
        scheduled &&
        mode == 'ONLINE_CONSULTATION' &&
        (modes.isEmpty || modes.contains('SCHEDULED'));
    return Scaffold(
      appBar: AppBar(title: Text(t('সেবার বিস্তারিত', 'Service details'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _serviceIcon(mode),
                          color: c.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        service['title']?.toString() ?? t('সেবা', 'Service'),
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: c.outlineVariant),
                      if (service['id'] != null)
                        _ProfileIdRow(
                          label: t('সেবা আইডি', 'Service ID'),
                          value: service['id'].toString(),
                          english: english,
                        ),
                      Text(
                        t('সেবার ফি', 'Service fee'),
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        '৳${bookingMoney(service['priceBdt'], english)}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: c.primary,
                        ),
                      ),
                      if (separateInstantFee(service))
                        Text(
                          '${t('এখনই কল', 'Call now')}: ৳${bookingMoney(instantFee(service), english)}',
                          style: theme.textTheme.titleMedium,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                t('সেবার বিবরণ', 'Service information'),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final image
                  in (service['images'] as List? ?? []).whereType<String>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (context) => Dialog(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                tooltip: t('বন্ধ করুন', 'Close'),
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close),
                              ),
                            ),
                            Flexible(
                              child: InteractiveViewer(
                                child: Image(
                                  image: publicMediaImage(
                                    Uri.parse(AppConfig.apiBaseUrl)
                                        .resolve(image)
                                        .toString(),
                                  ),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) =>
                                      const Icon(Icons.broken_image_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image(
                        image: publicMediaImage(
                          Uri.parse(AppConfig.apiBaseUrl)
                              .resolve(image)
                              .toString(),
                        ),
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              if (service['videoUrl'] is String)
                OutlinedButton.icon(
                  icon: const Icon(Icons.play_circle_outline),
                  label: Text(t('সেবার ভিডিও দেখুন', 'Watch service video')),
                  onPressed: () async {
                    final ok = await openServiceVideo(
                      Uri.parse(AppConfig.apiBaseUrl)
                          .resolve(service['videoUrl'] as String),
                    );
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            t('ভিডিও চালানো যায়নি।', 'Could not play video.'),
                          ),
                        ),
                      );
                    }
                  },
                ),
              if (service['description'] is String)
                Text(serviceDescriptionPlain(service['description'] as String)),
              if (service['durationMinutes'] != null)
                Text(
                  t(
                    'সময়কাল ${service['durationMinutes']} মিনিট',
                    'Duration ${service['durationMinutes']} minutes',
                  ),
                ),
              if ((service['species'] as List? ?? []).isNotEmpty)
                Text(
                  (service['species'] as List)
                      .whereType<String>()
                      .map((s) => _profileSpeciesName(s, english))
                      .join(' · '),
                ),
              for (final item in (service['includes'] as List? ?? []))
                Text('• $item'),

              if (home)
                Text(
                  t(
                    'আপনার অবস্থান অনুযায়ী সেবার প্রাপ্যতা যাচাই করা হবে।',
                    'Availability depends on your location.',
                  ),
                ),
              if (canInstant) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => onService(service, true),
                  icon: Icon(
                    mode == 'ONLINE_CONSULTATION'
                        ? Icons.videocam_outlined
                        : Icons.bolt_outlined,
                  ),
                  label: Text(
                    mode == 'ONLINE_CONSULTATION'
                        ? t('এখনই বুক করুন', 'Book now')
                        : t('জরুরি কল বুক করুন', 'Book urgent call'),
                  ),
                ),
              ],
              if (canSchedule) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => onService(service, false),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(t('সময় নির্বাচন করুন', 'Choose a time')),
                ),
              ],
              if (home && onHomeService != null && mode == 'HOME_VISIT') ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => onHomeService!(service),
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(t('এলাকা যাচাই করুন', 'Check area')),
                ),
              ],
              if (onHomeService != null && mode == 'CLINIC_VISIT') ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => onHomeService!(service),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(t('সময় নির্বাচন করুন', 'Choose a time')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DoctorHomeVisitCheckScreen extends StatefulWidget {
  const _DoctorHomeVisitCheckScreen({
    required this.api,
    required this.language,
    required this.doctorId,
    required this.service,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final Map<String, dynamic> service;
  @override
  State<_DoctorHomeVisitCheckScreen> createState() =>
      _DoctorHomeVisitCheckState();
}

class _DoctorHomeVisitCheckState extends State<_DoctorHomeVisitCheckScreen> {
  List<Map<String, dynamic>>? animals;
  String? species;
  bool failed = false, busy = false, noMatch = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      failed = false;
      animals = null;
    });
    try {
      final result = await widget.api.telemedRequest(
        'GET',
        '/api/telemed/instant/species',
      );
      final rows = (result['species'] as List? ?? [])
          .whereType<Map>()
          .expand(
            (row) => row['children'] is List
                ? (row['children'] as List).whereType<Map>()
                : [row],
          )
          .map(Map<String, dynamic>.from)
          .where((row) => row['bookingSpecies'] is String)
          .toList();
      // A service is for one animal, so only that animal needs to be shown.
      final covered = widget.service['species'] as List? ?? const [];
      final own = rows
          .where((row) => covered.contains(row['bookingSpecies']))
          .toList();
      if (mounted) {
        setState(() {
          animals = own.isEmpty ? rows : own;
          if (own.length == 1) species = own.first['bookingSpecies'] as String;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> check() async {
    if (species == null || busy) return;
    final area = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryAreaScreen(api: widget.api, language: widget.language),
      ),
    );
    if (!mounted || area == null) return;
    final pin = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryPinScreen(language: widget.language),
      ),
    );
    if (!mounted || pin == null) return;
    setState(() {
      busy = true;
      failed = false;
      noMatch = false;
    });
    try {
      final result = await widget.api.discoverDoctorServices(
        species: species!,
        mode: 'HOME_VISIT',
        areaId: area['id'] as String?,
        lat: pin['lat'] as double?,
        lng: pin['lng'] as double?,
      );
      if (!mounted) return;
      final matches = (result['items'] as List? ?? []).whereType<Map>().where(
        (item) =>
            item['doctorId'] == widget.doctorId &&
            item['offeringId'] == widget.service['id'],
      );
      if (matches.isEmpty) {
        setState(() => noMatch = true);
      } else {
        final item = Map<String, dynamic>.from(matches.first);
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _DiscoveryBookingScreen(
              api: widget.api,
              language: widget.language,
              item: item,
              species: species!,
              mode: 'HOME_VISIT',
              area: area,
              pin: pin,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('হোম ভিজিট যাচাই', 'Check home visit'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.service['title']?.toString() ?? t('হোম ভিজিট', 'Home visit'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (animals == null && !failed)
            const Center(child: CircularProgressIndicator()),
          if (failed)
            OutlinedButton.icon(
              onPressed: animals == null ? load : check,
              icon: const Icon(Icons.refresh),
              label: Text(t('আবার চেষ্টা করুন', 'Retry')),
            ),
          if (animals != null && animals!.isEmpty)
            Text(t('প্রাণীর ধরন পাওয়া যায়নি।', 'No animal types available.')),
          if (animals != null && animals!.isNotEmpty)
            for (final animal in animals!)
              ListTile(
                leading: Icon(
                  species == animal['bookingSpecies']
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                selected: species == animal['bookingSpecies'],
                onTap: busy
                    ? null
                    : () => setState(() {
                        species = animal['bookingSpecies'] as String;
                        noMatch = false;
                      }),
                title: Text(
                  (widget.language == AppLanguage.english
                              ? animal['labelEn']
                              : animal['labelBn'])
                          ?.toString() ??
                      animal['bookingSpecies'].toString(),
                ),
              ),
          if (noMatch)
            Text(
              t(
                'এই প্রাণী ও এলাকায় সেবাটি পাওয়া যাচ্ছে না। অন্য অবস্থান যাচাই করতে পারেন।',
                'This service is unavailable for this animal and location. You can check another location.',
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: species == null || busy ? null : check,
            icon: const Icon(Icons.location_on_outlined),
            label: Text(
              t('এলাকা ও অবস্থান যাচাই করুন', 'Check area and location'),
            ),
          ),
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}

class DoctorReviewsScreen extends StatefulWidget {
  const DoctorReviewsScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  @override
  State<DoctorReviewsScreen> createState() => _DoctorReviewsScreenState();
}

class _DoctorReviewsScreenState extends State<DoctorReviewsScreen> {
  final reviews = <Map<String, dynamic>>[];
  bool loading = false, failed = false, hasMore = true;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (loading || !hasMore) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final response = await widget.api.doctorReviews(
        widget.doctorId,
        reviews.length,
      );
      if (!mounted) return;
      setState(() {
        reviews.addAll(
          (response['reviews'] as List? ?? []).whereType<Map>().map(
            Map<String, dynamic>.from,
          ),
        );
        hasMore = response['hasMore'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('ডাক্তারের রিভিউ', 'Doctor reviews'))),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final review in reviews)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.star,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${review['rating']} / 5',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  if (review['comment']?.toString().trim().isNotEmpty ==
                      true) ...[
                    const SizedBox(height: 8),
                    Text(review['comment'].toString()),
                  ],
                ],
              ),
            ),
          ),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (failed)
          TextButton(
            onPressed: load,
            child: Text(t('আবার চেষ্টা করুন', 'Retry')),
          )
        else if (reviews.isEmpty)
          Text(t('এখনও কোনো রিভিউ নেই।', 'No reviews yet.'))
        else if (hasMore)
          TextButton(onPressed: load, child: Text(t('আরও দেখুন', 'Load more'))),
      ],
    ),
  );
}

class _LiveStreetMap extends StatelessWidget {
  const _LiveStreetMap({required this.location});
  final Map<String, dynamic> location;
  static const _zoom = 14;
  static const _tileSize = 256.0;

  double x(double lng) => (lng + 180) / 360 * (1 << _zoom) * _tileSize;
  double y(double lat) {
    final r = lat * math.pi / 180;
    return (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) /
        2 *
        (1 << _zoom) *
        _tileSize;
  }

  @override
  Widget build(BuildContext context) {
    final lat = (location['lat'] as num?)?.toDouble();
    final lng = (location['lng'] as num?)?.toDouble();
    final pin = location['servicePin'] is Map
        ? Map<String, dynamic>.from(location['servicePin'] as Map)
        : null;
    if (lat == null || lng == null) return const SizedBox.shrink();
    final cx = x(lng), cy = y(lat);
    return SizedBox(
      height: 220,
      child: LayoutBuilder(
        builder: (context, c) {
          final tx = cx ~/ _tileSize, ty = cy ~/ _tileSize;
          final tiles = <Widget>[];
          for (var yy = ty - 1; yy <= ty + 1; yy++) {
            for (var xx = tx - 1; xx <= tx + 1; xx++) {
              final max = 1 << _zoom;
              final wx = ((xx % max) + max) % max;
              tiles.add(
                Positioned(
                  left: xx * _tileSize - cx + c.maxWidth / 2,
                  top: yy * _tileSize - cy + 110,
                  width: _tileSize,
                  height: _tileSize,
                  child: Image.network(
                    'https://tile.openstreetmap.org/$_zoom/$wx/$yy.png',
                    headers: const {
                      'User-Agent':
                          'PraniDoctor/1.0 (map tiles; contact project owner)',
                    },
                    filterQuality: FilterQuality.low,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                    ),
                  ),
                ),
              );
            }
          }
          Widget marker(
            double a,
            double b,
            IconData icon,
            Color color,
            String label,
          ) => Positioned(
            left: x(b) - cx + c.maxWidth / 2 - 20,
            top: y(a) - cy + 90,
            child: Semantics(
              label: label,
              image: true,
              child: Icon(icon, size: 40, color: color),
            ),
          );
          return ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  boundaryMargin: const EdgeInsets.all(240),
                  child: SizedBox(
                    width: c.maxWidth,
                    height: 220,
                    child: Stack(
                      children: [
                        ...tiles,
                        marker(
                          lat,
                          lng,
                          Icons.directions_car,
                          Theme.of(context).colorScheme.primary,
                          'Provider current location',
                        ),
                        if (pin != null &&
                            pin['lat'] is num &&
                            pin['lng'] is num)
                          marker(
                            (pin['lat'] as num).toDouble(),
                            (pin['lng'] as num).toDouble(),
                            Icons.home,
                            Theme.of(context).colorScheme.secondary,
                            'Service location',
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .88),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 10, color: Colors.black87),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class LiveBookingTracking extends StatefulWidget {
  const LiveBookingTracking({
    super.key,
    required this.api,
    required this.language,
    required this.bookingId,
  });
  final AuthApi api;
  final AppLanguage language;
  final String bookingId;
  @override
  State<LiveBookingTracking> createState() => _LiveBookingTrackingState();
}

class _LiveBookingTrackingState extends State<LiveBookingTracking> {
  Timer? timer;
  Map<String, dynamic>? location;
  String? error;
  bool loading = true;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void stopPolling() {
    timer?.cancel();
    timer = null;
  }

  Future<void> refresh() async {
    try {
      final value = await widget.api.bookingLocation(widget.bookingId);
      if (mounted) {
        final status = value['status']?.toString();
        if ({
          'COMPLETED',
          'CANCELLED',
          'REJECTED',
          'EXPIRED',
          'REFUNDED',
        }.contains(status)) {
          stopPolling();
        }
        setState(() {
          location = value;
          error = null;
          loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        if (e.statusCode == 404 || e.statusCode == 409 || e.statusCode == 403) {
          stopPolling();
        }
        setState(() {
          error =
              friendlyTelemedError(e, widget.language == AppLanguage.english) ??
              e.message;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = t('সংযোগ নেই। আবার চেষ্টা করুন।', 'Offline. Try again.');
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final age = (location?['ageSec'] as num?)?.toInt();
    final stale = age != null && age > 120;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t('ডাক্তারের লাইভ অবস্থান', 'Doctor live location'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: refresh,
                  tooltip: t('আবার চেষ্টা করুন', 'Refresh'),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (loading)
              const LinearProgressIndicator()
            else if (error != null)
              Text(error!)
            else ...[
              Semantics(
                label: t('লাইভ অবস্থান মানচিত্র', 'Live location map'),
                child: _LiveStreetMap(location: location!),
              ),
              const SizedBox(height: 8),
              Text(
                location!['status']?.toString() == 'COMPLETED'
                    ? t('সেবা সম্পন্ন হয়েছে।', 'Service completed.')
                    : stale
                    ? t('শেষ অবস্থান পুরোনো।', 'Last location is stale.')
                    : t('অবস্থান আপডেট হচ্ছে।', 'Location is updating.'),
              ),
              Text(
                t(
                  'শেষ আপডেট: ${age ?? 0} সেকেন্ড আগে',
                  'Last updated: ${age ?? 0} seconds ago',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DoctorBookingScreen extends StatefulWidget {
  const DoctorBookingScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
    required this.instant,
    this.service,
    this.fee,
    this.initialSpecies,
    this.initialAnimal,
    this.doctorName,
    this.consultationTypeLabel,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final bool instant;
  final Map<String, dynamic>? service;
  final String? fee;
  final String? initialSpecies;
  final Map<String, dynamic>? initialAnimal;
  final String? doctorName;
  final String? consultationTypeLabel;
  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen>
    with WidgetsBindingObserver {
  final problem = TextEditingController();

  /// Bookable types from `GET /instant/species`, pet birds nested.
  List<BookingSpecies> species = const [];

  /// The owner's registered animals from `GET /animals`.
  List<BookingAnimal> animals = const [];

  /// The animal this booking is for: a registered one, or a species picked
  /// before one was registered.
  BookingAnimal? animal;
  List<String> recentAnimalIds = const [];
  String? bookingId;

  /// The chosen start of a scheduled appointment, UTC ISO.
  String? slotStart;

  bool busy = false, loading = true, failed = false, paid = false;
  num? balance;
  String? topUpId;
  String? paymentUrl, paymentReturnUrl, topUpUrl, topUpReturnUrl;
  String? error;
  String? currentFee;

  /// The gig being booked. It changes with the animal, because every species
  /// has its own gig and fee.
  Map<String, dynamic>? currentService;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get english => widget.language == AppLanguage.english;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    problem.addListener(_onProblemChanged);
    currentFee = widget.fee;
    currentService = widget.service;
    ProviderTraffic.of(widget.api).contacted('DOCTOR', widget.doctorId);
    load();
  }

  /// The scheduled path
  /// has to rebuild as the field is typed.
  void _onProblemChanged() {
    if (mounted) setState(() {});
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    final data = BookingData(widget.api);
    try {
      // The animal list is what this screen is for, so a failure there is fatal
      // and the operator gets the retry card. The species list only feeds the
      // filters and the add-animal flow, and the wallet only decorates the
      // instant path, so both degrade instead of blocking the form.
      final rows = await data.loadSpecies().catchError(
        (Object _) => const <BookingSpecies>[],
      );
      final owned = await data.loadAnimals();
      final wallet = widget.instant
          ? await data.loadWalletBalance().catchError((Object _) => null)
          : null;
      final recent = await data.loadRecentAnimalIds().catchError(
        (Object _) => const <String>[],
      );
      if (!mounted) return;
      setState(() {
        species = rows;
        animals = owned;
        balance = wallet;
        recentAnimalIds = recent;
        _attachPreselection();
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  /// First registered animal, or the species the caller arrived with.
  void _attachPreselection() {
    if (animal != null) return;
    final seeded = widget.initialAnimal;
    if (seeded != null) {
      final parsed = BookingAnimal.parse(seeded);
      if (parsed != null) {
        animal = parsed;
        return;
      }
    }
    final wanted = widget.initialSpecies;
    if (wanted != null) {
      for (final row in species.expand((entry) => entry.flatten())) {
        if (row.code == wanted || row.bookingSpecies == wanted) {
          animal = BookingAnimal.species(row, widget.language);
          return;
        }
      }
    }
    if (animals.isNotEmpty) animal = animals.first;
  }

  Future<void> chooseAnimal() async {
    final picked = await showBookingAnimalPicker(
      context,
      api: widget.api,
      language: widget.language,
      animals: animals,
      species: species,
      selected: animal,
      recentIds: recentAnimalIds,
    );
    if (picked == null || !mounted) return;
    setState(() => animal = picked);
    if (widget.service != null) {
      try {
        final profile = await widget.api.publicDoctorProfile(
          widget.doctorId,
          species: picked.bookingSpecies,
        );
        final options = (profile['services'] as List? ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .where((s) {
              final modes = (s['bookingModes'] as List? ?? []);
              return (s['mode'] == 'ONLINE_CONSULTATION' ||
                      (widget.instant && s['mode'] == 'EMERGENCY_CALL')) &&
                  (modes.isEmpty ||
                      modes.contains(widget.instant ? 'INSTANT' : 'SCHEDULED'));
            })
            .toList();
        final next =
            options
                .where((s) => s['id'] == widget.service?['id'])
                .firstOrNull ??
            options
                .where((s) => s['mode'] == widget.service?['mode'])
                .firstOrNull ??
            options.firstOrNull;
        if (!mounted) return;
        setState(() {
          currentService = next;
          currentFee = widget.instant
              ? instantFee(next)
              : next?['priceBdt']?.toString();
          error = next == null
              ? t('এই প্রাণীর জন্য এই সেবা নেই', 'No service for this animal')
              : null;
        });
      } catch (_) {
        if (mounted) {
          setState(
            () => error = t(
              'সেবা যাচাই করা যায়নি।',
              'Could not verify service.',
            ),
          );
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && bookingId != null && !paid) {
      verify();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    problem.removeListener(_onProblemChanged);
    problem.dispose();
    super.dispose();
  }

  /// Screen 4 owns the slot grid; this only carries the result forward.
  Future<void> chooseTime() async {
    if (busy || bookingId != null) return;
    if (!_problemOk) {
      setState(
        () => error = t(
          'কমপক্ষে ৩ অক্ষরে সমস্যাটি লিখুন।',
          'Describe the problem in at least 3 characters.',
        ),
      );
      return;
    }
    final chosen = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => BookingTimeScreen(
          api: widget.api,
          language: widget.language,
          doctorId: widget.doctorId,
          doctorName: widget.doctorName,
          animalLabel: animal == null
              ? t('প্রাণী বাছা হয়নি', 'No animal chosen')
              : [
                  if (animal!.hasName) animal!.name!,
                  animal!.speciesLabel(widget.language),
                ].join(' · '),
          serviceLabel:
              currentService?['title']?.toString() ??
              (widget.consultationTypeLabel ??
                  t('অনলাইন কনসালটেশন', 'Online consultation')),
          fee: currentFee,
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      slotStart = chosen;
      error = null;
    });
    await reviewPayment();
  }

  bool get _problemOk => problem.text.trim().length >= 3;

  Future<void> openPayment(String url, {String? returnUrl}) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException('Invalid payment URL');
    }
    if (widget.instant) {
      if (returnUrl == null || Uri.tryParse(returnUrl)?.scheme != 'https') {
        throw const FormatException(
          'A secure payment return address is required',
        );
      }
      await const MethodChannel('pranidoctor/payment')
          .invokeMethod<String>('checkout', {
            'url': url,
            'apiOrigin': returnUrl,
            'title': t('পেমেন্ট', 'Payment'),
            'allowedHosts':
                const String.fromEnvironment('EPS_CHECKOUT_ALLOWED_HOSTS')
                    .split(',')
                    .map((host) => host.trim().toLowerCase())
                    .where((host) => host.isNotEmpty)
                    .toList(),
          });
    } else {
      await const MethodChannel('pranidoctor/payment')
          .invokeMethod<void>('open', url);
    }
  }

  Future<void> verifyTopUp() async {
    if (topUpId == null) return;
    final result = await widget.api.telemedRequest(
      'POST',
      '/api/telemed/wallet/topups/$topUpId/verify',
    );
    if (!mounted) return;
    final status = result['status'];
    if (status == 'CREDITED' || status == 'FAILED') {
      setState(() {
        topUpId = null;
        topUpUrl = null;
        topUpReturnUrl = null;
        error = status == 'FAILED'
            ? t('টাকা যোগ করা যায়নি।', 'Top up failed.')
            : null;
      });
      await load();
    } else {
      setState(
        () => error = t(
          'পেমেন্ট যাচাই বাকি আছে। আবার যাচাই করুন।',
          'Payment is pending. Verify again.',
        ),
      );
    }
  }

  Future<void> resumePayment({bool topUp = false}) async {
    final url = topUp ? topUpUrl : paymentUrl;
    if (busy || url == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await openPayment(
        url,
        returnUrl: topUp ? topUpReturnUrl : paymentReturnUrl,
      );
      if (!mounted) return;
      setState(() => busy = false);
      if (topUp) {
        await verifyTopUp();
      } else {
        await verify();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'পেমেন্ট খোলা যায়নি। আবার চেষ্টা করুন।',
            'Could not open payment. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> topUp() async {
    if (busy || topUpId != null) return;
    final amount = await showDialog<String>(
      context: context,
      builder: (context) => _WalletTopUpDialog(language: widget.language),
    );
    if (!mounted || amount == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.telemedRequest(
        'POST',
        '/api/telemed/wallet/topups',
        {'amountBdt': amount},
      );
      if (!mounted) return;
      setState(() {
        topUpId = result['id'] as String;
        topUpUrl = result['redirectUrl'] as String?;
        topUpReturnUrl = result['returnUrl'] as String?;
      });
      await openPayment(
        result['redirectUrl'] as String,
        returnUrl: result['returnUrl'] as String?,
      );
      if (mounted) await verifyTopUp();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'টাকা যোগ করা যায়নি। আবার যাচাই করুন।',
            'Could not complete the top up. Check its status.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Design 3.5: before anything is charged the server re-verifies that the
  /// doctor really takes instant calls right now (`GET /instant/offer` uses the
  /// same gate as `POST /instant/requests`). A network failure is never proof of
  /// unavailability — the server still re-checks when the request is created.
  Future<bool> _checkInstantOffer() async {
    try {
      // The fee and the instant permission belong to one gig for one species.
      final code = animal?.speciesCode ?? widget.initialSpecies;
      final query = Uri(
        queryParameters: {
          'doctorProfileId': widget.doctorId,
          if (currentService?['id'] != null)
            'offeringId': currentService!['id'].toString(),
          if (code != null) 'animalSpeciesCode': code,
        },
      ).query;
      final result = await widget.api.telemedRequest(
        'GET',
        '/api/telemed/instant/offer?$query',
      );
      return result['available'] == true;
    } catch (_) {
      return true;
    }
  }

  /// Clear message + alternative when the doctor just went offline (design 3.5).
  Future<void> _offerScheduledFallback() async {
    final goScheduled = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('ডাক্তার এখন অনলাইনে নেই', 'Doctor is offline now')),
        content: Text(
          t(
            'ডাক্তার এই মুহূর্তে জরুরি কল নিচ্ছেন না। চাইলে সময় নির্ধারণ করে বুক করতে পারেন।',
            'The doctor is not taking urgent calls right now. You can book a scheduled consultation instead.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('ফিরে যান', 'Back')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('সময় নিন', 'Schedule')),
          ),
        ],
      ),
    );
    if (goScheduled != true || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DoctorBookingScreen(
          api: widget.api,
          language: widget.language,
          doctorId: widget.doctorId,
          doctorName: widget.doctorName,
          instant: false,
          service: currentService,
          fee: currentService?['priceBdt']?.toString() ?? currentFee,
          initialSpecies: animal?.speciesCode ?? widget.initialSpecies,
          initialAnimal: widget.initialAnimal,
          consultationTypeLabel: widget.consultationTypeLabel,
        ),
      ),
    );
  }

  Future<void> reviewPayment() async {
    if (busy || bookingId != null) return;
    if (widget.instant && animal == null) {
      setState(
        () =>
            error = t('প্রাণী বাছুন বা যোগ করুন।', 'Choose or add an animal.'),
      );
      return;
    }
    if (!widget.instant && !_problemOk) {
      setState(
        () => error = t(
          'কমপক্ষে ৩ অক্ষরে সমস্যাটি লিখুন।',
          'Describe the problem in at least 3 characters.',
        ),
      );
      return;
    }
    if (widget.instant && !await _checkInstantOffer()) {
      await _offerScheduledFallback();
      return;
    }
    final chosen = animal;
    final animalLabel = chosen == null
        ? t('প্রাণী বাছা হয়নি', 'No animal chosen')
        : chosen.hasName
        ? '${chosen.name!} (${chosen.speciesLabel(widget.language)})'
        : chosen.speciesLabel(widget.language);
    final wallet = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaymentConsentScreen(
          language: widget.language,
          doctor: widget.doctorName ?? '—',
          animal: animalLabel,
          type:
              widget.consultationTypeLabel ??
              (widget.instant
                  ? t('জরুরি', 'Urgent')
                  : t('পরামর্শ', 'Consultation')),
          fee: currentFee ?? '—',
          balance: widget.instant ? balance : null,
          allowWallet: widget.instant,
        ),
      ),
    );
    if (wallet != null && mounted) await submit(useWallet: wallet);
  }

  Future<void> submit({bool useWallet = false}) async {
    if (busy || bookingId != null) return;
    if ((widget.instant && animal == null) ||
        (!widget.instant && (!_problemOk || slotStart == null))) {
      setState(
        () => error = t(
          'প্রাণীর ধরন বা প্রযোজ্য তথ্য বাছুন।',
          'Choose the animal type or required booking details.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final chosen = animal;
    final breedLine = chosen?.breedLabel(widget.language);
    // `problem` is the only free-text field the doctor receives, so the animal
    // name, breed and age ride along with it. The server caps it at 500.
    final description = [
      problem.text.trim(),
      if (chosen != null && chosen.hasName) chosen.name!,
      if (breedLine != null) '${t('জাত', 'Breed')}: $breedLine',
      if (chosen?.ageMonths != null)
        '${t('বয়স', 'Age')}: ${bookingAgeLabel(chosen!.ageMonths, english)}',
    ].where((part) => part.isNotEmpty).join('\n');
    try {
      final data = await widget.api.telemedRequest(
        'POST',
        widget.instant
            ? '/api/telemed/instant/requests'
            : '/api/telemed/appointments',
        {
          'doctorProfileId': widget.doctorId,
          'problem': description.length <= 500
              ? description
              : description.substring(0, 500),
          // Instant keeps the discovery code the doctor is shown; the scheduled
          // route validates `/^[a-z0-9_]{2,40}$/` and silently drops codes it
          // does not find in the catalog.
          if (widget.instant && chosen != null)
            'animalSpeciesCode': chosen.speciesCode,
          if (widget.instant && chosen?.registered == true)
            'animalId': chosen!.id,
          if (!widget.instant && chosen != null)
            'animalSpeciesCode': chosen.speciesCode,
          if (widget.instant) 'payWith': useWallet ? 'WALLET' : 'GATEWAY',
          if (!widget.instant) 'start': slotStart,
          if (currentService != null) 'offeringId': currentService!['id'],
        },
      );
      if (!mounted) return;
      setState(() {
        bookingId = (data['id'] ?? data['consultationId']) as String;
        paymentUrl = data['redirectUrl'] as String?;
        paymentReturnUrl = data['returnUrl'] as String?;
      });
      if (data['status'] == 'AWAITING_DOCTOR' ||
          data['status'] == 'IN_PROGRESS') {
        if (mounted) setState(() => paid = true);
      } else if (data['status'] == 'REFUNDED') {
        if (mounted) {
          setState(() {
            bookingId = null;
            error = t(
              'ডাক্তার এখন অনুপলব্ধ। টাকা ওয়ালেটে ফেরত দেওয়া হয়েছে।',
              'Doctor unavailable. Your payment was returned to your wallet.',
            );
          });
        }
      } else {
        await openPayment(
          data['redirectUrl'] as String,
          returnUrl: data['returnUrl'] as String?,
        );
        if (widget.instant && mounted) {
          setState(() => busy = false);
          await verify();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error =
              friendlyTelemedError(e, widget.language == AppLanguage.english) ??
              (e is ApiException && e.statusCode == 402
                  ? t(
                      'ওয়ালেটে পর্যাপ্ত টাকা নেই।',
                      'Insufficient wallet balance.',
                    )
                  : e is ApiException && e.statusCode == 401
                  ? t('বুকিংয়ের জন্য সাইন ইন করুন।', 'Sign in to book.')
                  : t(
                      'বুকিং বা পেমেন্ট খোলা যায়নি। অ্যাপয়েন্টমেন্ট তালিকা যাচাই করুন।',
                      'Could not open booking or payment. Check your appointments.',
                    )),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify() async {
    if (busy || bookingId == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final path = widget.instant
          ? '/api/telemed/instant/consultations/$bookingId/verify-payment'
          : '/api/telemed/appointments/$bookingId/verify-payment';
      final result = await widget.api.telemedRequest('POST', path);
      final status = result['status'];
      if (mounted) {
        setState(() {
          paid = [
            'SCHEDULED',
            'AWAITING_DOCTOR',
            'IN_PROGRESS',
          ].contains(status);
          if (!paid) {
            if (status == 'PAYMENT_FAILED' ||
                status == 'REFUNDED' ||
                status == 'DOCTOR_DECLINED' ||
                status == 'EXPIRED') {
              bookingId = null;
            }
            error = status == 'PAYMENT_FAILED'
                ? t('পেমেন্ট ব্যর্থ হয়েছে।', 'Payment failed.')
                : status == 'REFUNDED'
                ? t(
                    'টাকা আপনার ওয়ালেটে ফেরত দেওয়া হয়েছে।',
                    'Your payment was returned to your wallet.',
                  )
                : t(
                    'পেমেন্ট এখনও যাচাই হয়নি। পরে আবার চেষ্টা করুন।',
                    'Payment is still unverified. Try again later.',
                  );
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'পেমেন্ট যাচাই করা যায়নি।',
            'Could not verify payment.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _buildBookingScreen));

  /// Screen 1, and the two states that stand in for it once a request exists:
  /// payment pending, and paid.
  Widget _buildBookingScreen(BuildContext context) {
    if (paid) {
      if (widget.instant && bookingId != null) {
        return InstantWaitingScreen(
          api: widget.api,
          id: bookingId!,
          language: widget.language,
          doctorName: widget.doctorName,
        );
      }
      return _buildConfirmed(context);
    }
    if (bookingId != null) return _buildPaymentPending(context);
    final chosen = animal;
    final canAdvance = widget.instant
        ? chosen != null
        : _problemOk && !loading && !failed;
    return BookingScreenView(
      api: widget.api,
      language: widget.language,
      instant: widget.instant,
      title: widget.instant
          ? t('জরুরি কল বুকিং', 'Urgent call booking')
          : t('অ্যাপয়েন্টমেন্ট বুকিং', 'Appointment booking'),
      subtitle: widget.instant ? null : t('ধাপ ১ / ৩', 'Step 1 / 3'),
      doctorName: widget.doctorName,
      doctorDetail:
          currentService?['title']?.toString() ??
          (widget.instant
              ? t('জরুরি অনলাইন পরামর্শ', 'Urgent online consultation')
              : t('অনলাইন কনসালটেশন', 'Online consultation')),
      animal: chosen,
      fee: currentFee,
      onChangeAnimal: chooseAnimal,
      problem: problem,
      problemRequired: !widget.instant,
      problemOk: _problemOk,
      balance: widget.instant ? balance : null,
      onTopUp: topUp,
      busy: busy,
      loading: loading,
      failed: failed,
      onRetry: load,
      error: error,
      actionLabel: _actionLabel(chosen),
      onAction: !canAdvance
          ? null
          : widget.instant
          ? reviewPayment
          : chooseTime,
      onBack: () => Navigator.maybePop(context),
    );
  }

  String _actionLabel(BookingAnimal? chosen) {
    if (widget.instant) {
      if (chosen == null) return t('প্রাণী বাছুন', 'Choose an animal');
      final fee = currentFee;
      final start = t('জরুরি কল শুরু করুন', 'Start urgent call');
      return fee == null || fee.trim().isEmpty
          ? start
          : '$start · ৳${bookingMoney(fee, english)}';
    }
    return t('পরবর্তী · সময়', 'Next · Time');
  }

  /// Paid: the money left the wallet, the appointment is on the doctor's list.
  Widget _buildConfirmed(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: BookingHeader(
        language: widget.language,
        title: widget.instant
            ? t('জরুরি কল বুকিং', 'Urgent call booking')
            : t('অ্যাপয়েন্টমেন্ট বুকিং', 'Appointment booking'),
        onBack: () => Navigator.maybePop(context),
      ),
      body: BookingBody(
        children: [
          const SizedBox(height: TelemedTokens.spaceXL),
          Center(
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_outline,
                size: 36,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: TelemedTokens.spaceLG),
          Text(
            t('পেমেন্ট নিশ্চিত হয়েছে।', 'Payment confirmed.'),
            textAlign: TextAlign.center,
            style: BookingType.headerTitle(context),
          ),
          const SizedBox(height: TelemedTokens.spaceSM),
          Text(
            widget.instant
                ? t(
                    'আপনার জরুরি পরামর্শের অবস্থা এখানে দেখা যাবে।',
                    'Your urgent consultation status will appear here.',
                  )
                : t(
                    'নির্ধারিত সময়ের আগে অ্যাপয়েন্টমেন্ট তালিকায় বিস্তারিত দেখুন।',
                    'See the details in your appointments before the scheduled time.',
                  ),
            textAlign: TextAlign.center,
            style: BookingType.body(context)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: BookingPrimaryAction(
          label: t('অ্যাপয়েন্টমেন্ট দেখুন', 'View appointments'),
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => TelemedAppointmentsPage(
                request: widget.api.telemedRequest,
                download: widget.api.telemedDownload,
                english: english,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A request exists but its money has not landed yet.
  Widget _buildPaymentPending(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: BookingHeader(
        language: widget.language,
        title: t('পেমেন্ট যাচাই', 'Verify payment'),
        subtitle: t('ধাপ ৩ / ৩', 'Step 3 / 3'),
        onBack: () => Navigator.maybePop(context),
      ),
      body: BookingBody(
        children: [
          const SizedBox(height: TelemedTokens.spaceXL),
          Icon(Icons.hourglass_top, size: 40, color: scheme.primary),
          const SizedBox(height: TelemedTokens.spaceMD),
          Text(
            t(
              'পেমেন্ট সম্পন্ন করে যাচাই করুন।',
              'Complete payment, then verify it here.',
            ),
            textAlign: TextAlign.center,
            style: BookingType.body(context),
          ),
          if (paymentUrl != null) ...[
            const SizedBox(height: TelemedTokens.spaceSM),
            Text(
              t(
                'পেমেন্ট উইন্ডো বন্ধ হয়ে গেলে আবার খুলুন।',
                'If the payment window closed, open it again.',
              ),
              textAlign: TextAlign.center,
              style: BookingType.meta(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: TelemedTokens.spaceLG),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: BookingType.body(context).copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (paymentUrl != null) ...[
              SizedBox(
                height: BookingMetrics.primaryActionHeight,
                child: OutlinedButton(
                  onPressed: busy ? null : () => resumePayment(),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        TelemedTokens.radiusCard,
                      ),
                    ),
                    textStyle: BookingType.action(context),
                  ),
                  child: Text(
                    t('পেমেন্ট চালিয়ে যান', 'Continue payment'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: TelemedTokens.spaceSM),
            ],
            BookingPrimaryAction(
              label: busy
                  ? t('যাচাই হচ্ছে…', 'Verifying…')
                  : t('পেমেন্ট যাচাই', 'Verify payment'),
              onPressed: busy ? null : verify,
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletTopUpDialog extends StatefulWidget {
  const _WalletTopUpDialog({required this.language});
  final AppLanguage language;
  @override
  State<_WalletTopUpDialog> createState() => _WalletTopUpDialogState();
}

class _WalletTopUpDialogState extends State<_WalletTopUpDialog> {
  final amount = TextEditingController();
  String? error;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final english = widget.language == AppLanguage.english;
    String t(String bn, String en) => english ? en : bn;
    return AlertDialog(
      title: Text(t('ওয়ালেটে টাকা যোগ করুন', 'Add money to wallet')),
      content: SingleChildScrollView(
        child: TextField(
          controller: amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: t('পরিমাণ (৳)', 'Amount (৳)'),
            helperText: t('৳৫০ থেকে ৳৫০,০০০', '৳50 to ৳50,000'),
            errorText: error,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('বাতিল', 'Cancel')),
        ),
        FilledButton(
          onPressed: () {
            final value = amount.text.trim();
            final n = num.tryParse(value);
            if (!RegExp(r'^\d{1,5}(\.\d{1,2})?$').hasMatch(value) ||
                n == null ||
                n < 50 ||
                n > 50000) {
              setState(
                () => error = t('সঠিক পরিমাণ লিখুন।', 'Enter a valid amount.'),
              );
            } else {
              Navigator.pop(context, value);
            }
          },
          child: Text(t('পেমেন্টে যান', 'Continue to payment')),
        ),
      ],
    );
  }
}

class InstantWaitingScreen extends StatefulWidget {
  const InstantWaitingScreen({
    super.key,
    required this.api,
    required this.id,
    required this.language,
    this.doctorName,
  });
  final AuthApi api;
  final String id;
  final AppLanguage language;
  final String? doctorName;
  @override
  State<InstantWaitingScreen> createState() => _InstantWaitingScreenState();
}

class _InstantWaitingScreenState extends State<InstantWaitingScreen> {
  Timer? timer;
  DateTime? deadline;
  int responseWindowSeconds = 600;
  Duration serverOffset = Duration.zero;
  bool loaded = false;
  String status = 'AWAITING_DOCTOR';
  bool failed = false, fetching = false;
  int ticks = 0;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => ticks++);
      if (ticks % 5 == 0) load();
    });
  }

  Future<void> load() async {
    if (fetching) return;
    fetching = true;
    try {
      final data = await widget.api.telemedRequest(
        'GET',
        '/api/telemed/instant/consultations/${widget.id}',
      );
      final nextStatus = data['status']?.toString();
      if (nextStatus == null || nextStatus.isEmpty) {
        throw const FormatException('Invalid instant consultation status.');
      }
      if (!mounted) return;
      setState(() {
        status = nextStatus;
        loaded = true;
        final serverNow = DateTime.tryParse(
          data['serverNow']?.toString() ?? '',
        );
        if (serverNow != null) {
          serverOffset = serverNow.difference(DateTime.now());
        }
        deadline = DateTime.tryParse(data['respondBy']?.toString() ?? '');
        responseWindowSeconds =
            (data['responseWindowSeconds'] as num?)?.toInt() ?? 600;
        failed = false;
      });
      if ([
        'IN_PROGRESS',
        'REFUNDED',
        'PAYMENT_FAILED',
        'COMPLETED',
        'CANCELLED',
      ].contains(status)) {
        timer?.cancel();
      }
    } on ApiException catch (_) {
      if (mounted) setState(() => failed = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      fetching = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _buildTelemedContent));

  Widget _buildTelemedContent(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final seconds = math.max(
      0,
      ((deadline?.difference(DateTime.now().add(serverOffset)).inMilliseconds ??
                  0) /
              1000)
          .ceil(),
    );
    final time = _numLabel(
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
      widget.language == AppLanguage.english,
    );
    final accepted = status == 'IN_PROGRESS';
    final ended = [
      'REFUNDED',
      'REFUND_PENDING',
      'EXPIRED',
      'DOCTOR_DECLINED',
      'CANCELLED',
      'PAYMENT_FAILED',
    ].contains(status);
    final labels = [
      t('পেমেন্ট সম্পন্ন', 'Payment complete'),
      t('অনুরোধ পাঠানো হয়েছে', 'Request sent'),
      t('ডাক্তারের সাড়া', 'Doctor response'),
      t('চ্যাট শুরু', 'Chat starts'),
    ];
    void openAppointments() => Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TelemedAppointmentsPage(
          request: widget.api.telemedRequest,
          download: widget.api.telemedDownload,
          english: widget.language == AppLanguage.english,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(t('ডাক্তারের সাড়ার অপেক্ষা', 'Waiting for the doctor')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!loaded && !failed) const LinearProgressIndicator(),
          if (loaded && !ended && !accepted) ...[
            Center(
              child: SizedBox(
                width: 166,
                height: 166,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (seconds / math.max(1, responseWindowSeconds))
                            .clamp(0.0, 1.0),
                        strokeWidth: 8,
                        backgroundColor: s.primaryContainer,
                        color: s.primary,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          time,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          t('মিনিট বাকি', 'Minutes left'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                widget.doctorName == null
                    ? t(
                        'ডাক্তারের কাছে অনুরোধ পাঠানো হয়েছে',
                        'Request sent to the doctor',
                      )
                    : t(
                        '${widget.doctorName}কে অনুরোধ পাঠানো হয়েছে',
                        'Request sent to ${widget.doctorName}',
                      ),
              ),
            ),
          ] else if (loaded)
            Text(
              accepted
                  ? t('ডাক্তার গ্রহণ করেছেন', 'Doctor accepted')
                  : status == 'REFUNDED'
                  ? t(
                      'টাকা ওয়ালেটে ফেরত দেওয়া হয়েছে',
                      'Refunded to your wallet',
                    )
                  : status == 'REFUND_PENDING' ||
                        status == 'EXPIRED' ||
                        status == 'DOCTOR_DECLINED'
                  ? t(
                      'টাকা ফেরত দেওয়ার প্রক্রিয়া চলছে',
                      'Refund is being processed',
                    )
                  : status == 'PAYMENT_FAILED'
                  ? t('পেমেন্ট ব্যর্থ হয়েছে', 'Payment failed')
                  : t('অনুরোধের অবস্থা: $status', 'Request status: $status'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < labels.length; i++)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: i < 2 || accepted
                          ? s.primaryContainer
                          : s.surfaceContainerHighest,
                      child: Icon(
                        i < 2 || accepted ? Icons.check : Icons.schedule,
                        color: s.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      labels[i],
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    dense: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!ended && !accepted)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: s.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                t(
                  'সাড়া এলে অ্যাপ থেকে চ্যাট শুরু করতে পারবেন।',
                  'You can start chatting when the doctor accepts.',
                ),
                style: TextStyle(color: s.onSecondaryContainer),
              ),
            ),
          if (failed)
            TextButton(
              onPressed: load,
              child: Text(t('আবার চেষ্টা করুন', 'Retry')),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: OutlinedButton(
          onPressed: openAppointments,
          child: Text(t('অ্যাপয়েন্টমেন্ট দেখুন', 'View appointments')),
        ),
      ),
    );
  }
}

class DoctorServiceAnimalPickerScreen extends StatefulWidget {
  const DoctorServiceAnimalPickerScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
    this.doctorName,
    this.instantAvailable = false,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final String? doctorName;

  /// Whether the doctor takes instant calls right now.
  final bool instantAvailable;
  @override
  State<DoctorServiceAnimalPickerScreen> createState() =>
      _DoctorServiceAnimalPickerScreenState();
}

class _DoctorServiceAnimalPickerScreenState
    extends State<DoctorServiceAnimalPickerScreen> {
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final raw = await widget.api.publicAnimalServices(widget.doctorId);
      final parsed =
          (raw['offerings'] is List ? raw['offerings'] : raw['animals'])
              as List? ??
          const [];
      final next = parsed.whereType<Map>().map(Map<String, dynamic>.from).where(
        (row) {
          final price = num.tryParse(row['priceBdt']?.toString() ?? '');
          return row['offeringId'] is String &&
              row['species'] is String &&
              price != null &&
              price > 0;
        },
      ).toList();
      if (mounted) {
        setState(() {
          rows = next;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = t('লোড করা যায়নি।', 'Could not load services.');
          loading = false;
        });
      }
    }
  }

  void book(Map<String, dynamic> row, {bool callNow = false}) {
    final species = row['species']?.toString() ?? '';
    final instant =
        callNow ||
        row['mode'] == 'EMERGENCY_CALL' ||
        !acceptsBooking(row, 'SCHEDULED');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorBookingScreen(
          api: widget.api,
          language: widget.language,
          doctorId: widget.doctorId,
          doctorName: widget.doctorName,
          instant: instant,
          service: {...row, 'id': row['offeringId']},
          fee: instant ? instantFee(row) : row['priceBdt']?.toString(),
          initialSpecies: species,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('প্রাণী বাছুন', 'Choose animal'))),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: TextButton(
              onPressed: load,
              child: Text(t('আবার চেষ্টা করুন', 'Retry')),
            ),
          )
        : rows.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t(
                      'এই ডাক্তার এখনো কোনো প্রাণীর অনলাইন সেবা চালু করেননি',
                      'This doctor has no animal-specific online service yet.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(t('অন্য ডাক্তার দেখুন', 'See other doctors')),
                  ),
                  TextButton(
                    onPressed: () =>
                        Navigator.popUntil(context, (route) => route.isFirst),
                    child: Text(
                      t('জরুরি ডাক্তার খুঁজুন', 'Find an emergency doctor'),
                    ),
                  ),
                ],
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, index) {
              final row = rows[index];
              final english = widget.language == AppLanguage.english;
              final both =
                  widget.instantAvailable &&
                  row['mode'] == 'ONLINE_CONSULTATION' &&
                  acceptsBooking(row, 'SCHEDULED') &&
                  acceptsBooking(row, 'INSTANT');
              return Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text(
                        row[widget.language == AppLanguage.english
                                    ? 'speciesLabelEn'
                                    : 'speciesLabel']
                                ?.toString() ??
                            row['species']!.toString(),
                      ),
                      subtitle: Text(
                        row['mode'] == 'EMERGENCY_CALL'
                            ? t('জরুরি কল', 'Emergency call')
                            : t('অনলাইন পরামর্শ', 'Online consultation'),
                      ),
                      trailing: Text(
                        '৳${bookingMoney(acceptsBooking(row, 'SCHEDULED') ? row['priceBdt'] : instantFee(row), english)}',
                      ),
                      onTap: () => book(row),
                    ),
                    if (both)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => book(row),
                              icon: const Icon(Icons.schedule, size: 18),
                              label: Text(
                                '${t('শিডিউল নিন', 'Schedule')} ৳${bookingMoney(row['priceBdt'], english)}',
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () => book(row, callNow: true),
                              icon: const Icon(Icons.bolt, size: 18),
                              label: Text(
                                '${t('এখনই কল', 'Call now')} ৳${bookingMoney(instantFee(row), english)}',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
  );
}

class DoctorServiceListScreen extends StatefulWidget {
  const DoctorServiceListScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
    required this.animal,
    this.doctorName,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final BookingAnimal animal;
  final String? doctorName;
  @override
  State<DoctorServiceListScreen> createState() =>
      _DoctorServiceListScreenState();
}

class _DoctorServiceListScreenState extends State<DoctorServiceListScreen> {
  Map<String, dynamic>? profile;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final p = await widget.api.publicDoctorProfile(
        widget.doctorId,
        species: widget.animal.bookingSpecies,
      );
      if (mounted) setState(() => profile = p);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t('লোড করা যায়নি।', 'Could not load services.'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = (profile?['services'] as List? ?? [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .where(
          (s) =>
              s['mode'] == 'ONLINE_CONSULTATION' ||
              s['mode'] == 'HOME_VISIT' ||
              s['mode'] == 'CLINIC_VISIT',
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(t('সেবা বাছুন', 'Choose service'))),
      body: profile == null
          ? (error != null
                ? Center(
                    child: TextButton(
                      onPressed: load,
                      child: Text(t('আবার চেষ্টা করুন', 'Retry')),
                    ),
                  )
                : const Center(child: CircularProgressIndicator()))
          : services.isEmpty
          ? Center(
              child: Text(
                t('এই প্রাণীর জন্য এই সেবা নেই', 'No service for this animal'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.animal.speciesLabel(widget.language),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                for (final s in services)
                  Card(
                    child: ListTile(
                      title: Text(
                        s['title']?.toString() ?? t('পরামর্শ', 'Consultation'),
                      ),
                      subtitle: Text(
                        careModeName(
                          '${s['mode']}',
                          widget.language == AppLanguage.english,
                        ),
                      ),
                      trailing: Text(
                        '৳${bookingMoney(s['priceBdt'], widget.language == AppLanguage.english)}',
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => s['mode'] != 'ONLINE_CONSULTATION'
                              ? _onSiteBooking(
                                  api: widget.api,
                                  language: widget.language,
                                  doctorId: widget.doctorId,
                                  profile: profile!,
                                  service: s,
                                )
                              : DoctorBookingScreen(
                                  api: widget.api,
                                  language: widget.language,
                                  doctorId: widget.doctorId,
                                  doctorName: widget.doctorName,
                                  instant: false,
                                  service: s,
                                  fee: s['priceBdt']?.toString(),
                                  initialAnimal: {
                                    'id': '',
                                    'species': {
                                      'code': widget.animal.speciesCode,
                                      'labelBn': widget.animal.speciesLabelBn,
                                      'labelEn': widget.animal.speciesLabelEn,
                                    },
                                  },
                                ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
