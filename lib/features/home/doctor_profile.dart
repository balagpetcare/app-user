part of '../../main.dart';

class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    super.key,
    required this.api,
    required this.language,
    required this.doctorId,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  Map<String, dynamic>? profile;
  bool failed = false;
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
      if (mounted) setState(() => profile = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void book(bool instant, [Map<String, dynamic>? service]) {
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
              fee:
                  service?['priceBdt']?.toString() ??
                  profile?[instant ? 'emergencyFeeBdt' : 'onlineFeeBdt']
                      ?.toString(),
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
    appBar: AppBar(title: Text(t('ডাক্তারের প্রোফাইল', 'Doctor profile'))),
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
              profile: profile!,
              english: widget.language == AppLanguage.english,
              onInstant: () => book(true),
              onSchedule: () => book(false),
              onService: (service, instant) => book(instant, service),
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

/// Presentation uses only public profile data returned by the server.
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
  });
  final Map<String, dynamic> profile;
  final bool english;
  final VoidCallback onInstant, onSchedule, onComplaint;
  final VoidCallback? onReviews;
  final void Function(Map<String, dynamic>, bool) onService;
  String t(String bn, String en) => english ? en : bn;
  String? text(String key) {
    final value = profile[key]?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final online = profile['online'] == true;
    final instant = profile['instantAvailable'] == true;
    final scheduled =
        profile['scheduledEnabled'] == true && profile['hasHours'] == true;
    final scheduledDefault =
        scheduled && (num.tryParse(text('onlineFeeBdt') ?? '') ?? 0) > 0;
    final services = (profile['services'] as List? ?? []).whereType<Map>().map(
      Map<String, dynamic>.from,
    );
    final photo = text('photoUrl');
    final uri = photo == null
        ? null
        : Uri.tryParse(AppConfig.apiBaseUrl)?.resolve(photo);
    Widget avatar() => CircleAvatar(
      radius: 36,
      backgroundColor: colors.primaryContainer,
      child: Icon(
        Icons.person_outline,
        size: 38,
        color: colors.onPrimaryContainer,
      ),
    );
    Widget panel(Widget child) => Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (uri != null &&
                              (uri.scheme == 'https' || uri.scheme == 'http'))
                            ClipOval(
                              child: Image(
                                image: publicMediaImage(uri.toString()),
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => avatar(),
                              ),
                            )
                          else
                            avatar(),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  text('name') ??
                                      t('ভেটেরিনারিয়ান', 'Veterinarian'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                if (text('degree') != null)
                                  Text(text('degree')!),
                                if (text('specialization') != null)
                                  Text(text('specialization')!),
                                for (final area
                                    in (profile['areas'] as List? ?? [])
                                        .whereType<Map>()
                                        .take(3))
                                  Text(
                                    (english
                                                ? area['name']
                                                : area['nameBn'] ??
                                                      area['name'])
                                            ?.toString() ??
                                        '',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            avatar: Icon(
                              Icons.circle,
                              size: 12,
                              color: online
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            label: Text(
                              online
                                  ? t('অনলাইন', 'Online')
                                  : t('অফলাইন', 'Offline'),
                            ),
                            backgroundColor: online
                                ? colors.primaryContainer
                                : colors.surfaceContainerHighest,
                          ),
                          Chip(
                            avatar: const Icon(Icons.star_outline, size: 18),
                            label: Text(
                              (profile['ratingCount'] as num? ?? 0) > 0
                                  ? '${text('rating')} · ${text('ratingCount')}'
                                  : t('এখনও রেটিং নেই', 'No ratings yet'),
                            ),
                          ),
                          if (text('experienceYears') != null)
                            Chip(
                              label: Text(
                                t(
                                  '${text('experienceYears')} বছরের অভিজ্ঞতা',
                                  '${text('experienceYears')} years experience',
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if ((profile['ratingCount'] as num? ?? 0) > 0 &&
                          onReviews != null)
                        TextButton.icon(
                          onPressed: onReviews,
                          icon: const Icon(Icons.reviews_outlined),
                          label: Text(t('রিভিউ দেখুন', 'View reviews')),
                        ),
                      FilledButton.icon(
                        onPressed: instant ? onInstant : null,
                        icon: const Icon(Icons.bolt_outlined),
                        label: Text(t('জরুরি কল বুক করুন', 'Book urgent call')),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: scheduledDefault ? onSchedule : null,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          t('সময় নিয়ে বুক করুন', 'Schedule a consultation'),
                        ),
                      ),
                      if (!instant)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            t(
                              'জরুরি পরামর্শের জন্য ডাক্তারকে অনলাইনে ও প্রস্তুত থাকতে হবে।',
                              'Instant consultations require the doctor to be online and available.',
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (!scheduled)
                        Text(
                          t(
                            'নির্ধারিত সময় বর্তমানে পাওয়া যাচ্ছে না।',
                            'Scheduled times are currently unavailable.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (scheduled && !scheduledDefault)
                        Text(
                          t(
                            'সাধারণ বুকিংয়ের ফি নির্ধারিত নেই। তালিকাভুক্ত সেবা দেখুন।',
                            'The general booking fee is unavailable. Check the listed services.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (text('bio') != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    t('ডাক্তার সম্পর্কে', 'About the doctor'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  panel(Text(text('bio')!)),
                ],
                const SizedBox(height: 20),
                Text(
                  t('সেবাসমূহ', 'Services'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (services.isEmpty)
                  panel(
                    Text(
                      t(
                        'এখনও কোনো সেবা প্রকাশিত হয়নি।',
                        'No services have been published yet.',
                      ),
                    ),
                  ),
                for (final service in services) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    child: ExpansionTile(
                      title: Text(service['title']?.toString() ?? ''),
                      subtitle: Text('৳${service['priceBdt'] ?? '—'}'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final image
                            in (service['images'] as List? ?? [])
                                .whereType<String>()
                                .take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image(
                                image: publicMediaImage(Uri.parse(AppConfig.apiBaseUrl)
                                    .resolve(image)
                                    .toString()),
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stack) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        if (service['description'] is String)
                          Text(service['description'] as String),
                        if (service['durationMinutes'] != null)
                          Text(
                            t(
                              'সময়কাল ${service['durationMinutes']} মিনিট',
                              'Duration ${service['durationMinutes']} minutes',
                            ),
                          ),
                        if ((service['species'] as List? ?? []).isNotEmpty)
                          Text((service['species'] as List).join(' · ')),
                        for (final item in (service['includes'] as List? ?? []))
                          Text('• $item'),
                        if (service['mode'] == 'EMERGENCY_CALL' && instant &&
                            ((service['bookingModes'] as List? ?? []).isEmpty ||
                             (service['bookingModes'] as List).contains('INSTANT')))
                          FilledButton(
                            onPressed: () => onService(service, true),
                            child: Text(t('জরুরি বুকিং', 'Book instantly')),
                          ),
                        if (service['mode'] == 'ONLINE_CONSULTATION') ...[
                          const SizedBox(height: 12),
                          if (instant &&
                              ((service['bookingModes'] as List? ?? [])
                                      .isEmpty ||
                                  (service['bookingModes'] as List).contains(
                                    'INSTANT',
                                  )))
                            FilledButton(
                              onPressed: () => onService(service, true),
                              child: Text(t('জরুরি বুকিং', 'Book instantly')),
                            ),
                          if (scheduled &&
                              ((service['bookingModes'] as List? ?? [])
                                      .isEmpty ||
                                  (service['bookingModes'] as List).contains(
                                    'SCHEDULED',
                                  )))
                            OutlinedButton(
                              onPressed: () => onService(service, false),
                              child: Text(t('সময় বাছুন', 'Choose a time')),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: onComplaint,
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(t('অভিযোগ জানান', 'Report a concern')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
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
    this.doctorName,
  });
  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final bool instant;
  final Map<String, dynamic>? service;
  final String? fee;
  final String? initialSpecies;
  final String? doctorName;
  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen>
    with WidgetsBindingObserver {
  final problem = TextEditingController();
  List<String> slots = [];
  String? selected, bookingId;
  bool busy = false, loading = true, failed = false, paid = false;
  List<Map<String, dynamic>> species = [];
  String? speciesCode;
  num? balance;
  bool instantLoading = false, instantFailed = false;
  String? topUpId;
  String? paymentUrl, paymentReturnUrl, topUpUrl, topUpReturnUrl;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.instant) {
      loading = false;
      loadInstant();
    } else {
      loadSlots();
    }
  }

  Future<void> loadInstant() async {
    if (mounted) {
      setState(() {
        instantLoading = true;
        instantFailed = false;
      });
    }
    try {
      final data = await Future.wait([
        widget.api.telemedRequest('GET', '/api/telemed/instant/species'),
        widget.api.telemedRequest('GET', '/api/telemed/instant/wallet'),
      ]);
      if (!mounted) return;
      final rows = (data[0]['species'] as List? ?? [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      setState(() {
        species = rows;
        balance = data[1]['balanceBdt'] as num?;
        if (speciesCode == null && widget.initialSpecies != null) {
          for (final row in rows) {
            if (row['code'] == widget.initialSpecies ||
                row['bookingSpecies'] == widget.initialSpecies) {
              speciesCode = row['code'] as String;
              break;
            }
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => instantFailed = true);
    } finally {
      if (mounted) setState(() => instantLoading = false);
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
    problem.dispose();
    super.dispose();
  }

  Future<void> loadSlots() async {
    if (mounted) {
      setState(() {
        loading = true;
        failed = false;
      });
    }
    try {
      final data = await widget.api.publicDoctorProfile(
        widget.doctorId,
        slots: true,
      );
      if (mounted) {
        setState(() {
          slots = (data['slots'] as List).whereType<String>().toList();
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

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
      await const MethodChannel('pranidoctor/payment').invokeMethod<String>(
        'checkout',
        {
          'url': url,
          'apiOrigin': returnUrl,
          'title': t('পেমেন্ট', 'Payment'),
          'allowedHosts': const String.fromEnvironment('EPS_CHECKOUT_ALLOWED_HOSTS')
              .split(',')
              .map((host) => host.trim().toLowerCase())
              .where((host) => host.isNotEmpty)
              .toList(),
        },
      );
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
      await loadInstant();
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

  Future<void> submit({bool useWallet = false}) async {
    if (busy || bookingId != null) return;
    if ((widget.instant && speciesCode == null) ||
        (!widget.instant && problem.text.trim().length < 3) ||
        (!widget.instant && selected == null)) {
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
    try {
      final data = await widget.api.telemedRequest(
        'POST',
        widget.instant
            ? '/api/telemed/instant/requests'
            : '/api/telemed/appointments',
        {
          'doctorProfileId': widget.doctorId,
          'problem': problem.text.trim(),
          if (widget.instant) 'animalSpeciesCode': speciesCode,
          if (widget.instant) 'payWith': useWallet ? 'WALLET' : 'GATEWAY',
          if (!widget.instant) 'start': selected,
          if (widget.service != null) 'offeringId': widget.service!['id'],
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
          () => error = e is ApiException && e.statusCode == 402
              ? t('ওয়ালেটে পর্যাপ্ত টাকা নেই।', 'Insufficient wallet balance.')
              : e is ApiException && e.statusCode == 401
              ? t('বুকিংয়ের জন্য সাইন ইন করুন।', 'Sign in to book.')
              : t(
                  'বুকিং বা পেমেন্ট খোলা যায়নি। অ্যাপয়েন্টমেন্ট তালিকা যাচাই করুন।',
                  'Could not open booking or payment. Check your appointments.',
                ),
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

  String slotLabel(String value) {
    final d = DateTime.parse(value).toUtc().add(const Duration(hours: 6));
    const en = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const bn = ['রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহস্পতি', 'শুক্র', 'শনি'];
    return '${(widget.language == AppLanguage.english ? en : bn)[d.weekday % 7]} ${d.day}/${d.month} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.instant
            ? t('জরুরি কল বুকিং', 'Urgent call booking')
            : t('অ্যাপয়েন্টমেন্ট', 'Appointment'),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (paid) ...[
          Icon(
            Icons.check_circle_outline,
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
          Text(
            t('পেমেন্ট নিশ্চিত হয়েছে।', 'Payment confirmed.'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (widget.instant)
            _InstantWaitingCard(
              api: widget.api,
              id: bookingId!,
              language: widget.language,
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => TelemedAppointmentsPage(
                  request: widget.api.telemedRequest,
                  download: widget.api.telemedDownload,
                  english: widget.language == AppLanguage.english,
                ),
              ),
            ),
            child: Text(t('অ্যাপয়েন্টমেন্ট দেখুন', 'View appointments')),
          ),
        ] else if (bookingId != null) ...[
          Text(
            t(
              'পেমেন্ট সম্পন্ন করে যাচাই করুন।',
              'Complete payment, then verify it here.',
            ),
          ),
          FilledButton(
            onPressed: busy ? null : verify,
            child: Text(t('পেমেন্ট যাচাই', 'Verify payment')),
          ),
          if (paymentUrl != null)
            OutlinedButton(
              onPressed: busy ? null : () => resumePayment(),
              child: Text(t('পেমেন্ট চালিয়ে যান', 'Continue payment')),
            ),
        ] else if (widget.instant) ...[
          if (instantLoading)
            const LinearProgressIndicator()
          else if (instantFailed)
            _DashboardError(language: widget.language, onRetry: loadInstant)
          else ...[
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bolt_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t(
                              'জরুরি অনলাইন পরামর্শ',
                              'Emergency online consultation',
                            ),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    if (widget.doctorName?.isNotEmpty == true) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            child: const Icon(Icons.person_outline),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.doctorName!,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (widget.service?['title'] is String)
                      Text(widget.service!['title'] as String),
                    const SizedBox(height: 8),
                    Text(
                      t(
                        'পরামর্শ ফি ৳${widget.fee ?? '—'}',
                        'Consultation fee ৳${widget.fee ?? '—'}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t(
                        'ডাক্তার গ্রহণ করার জন্য সর্বোচ্চ ১০ মিনিট সময় পাবেন।',
                        'The doctor has up to 10 minutes to accept.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t('কোন প্রাণীর জন্য?', 'Which animal?'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (species.isEmpty)
              Text(
                t(
                  'এখন কোনো প্রাণীর ধরন পাওয়া যাচ্ছে না।',
                  'No animal types are available.',
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final row in species.where(
                    (row) =>
                        widget.initialSpecies == null ||
                        row['code'] == speciesCode,
                  ))
                    if (widget.initialSpecies != null)
                      Chip(
                        avatar: const Icon(
                          Icons.check_circle_outline,
                          size: 18,
                        ),
                        label: Text(
                          (widget.language == AppLanguage.english
                                  ? row['labelEn']
                                  : row['labelBn'])
                              .toString(),
                        ),
                      )
                    else
                      ChoiceChip(
                        label: Text(
                          (widget.language == AppLanguage.english
                                  ? row['labelEn']
                                  : row['labelBn'])
                              .toString(),
                        ),
                        selected: speciesCode == row['code'],
                        onSelected: busy || widget.initialSpecies != null
                            ? null
                            : (_) => setState(
                                () => speciesCode = row['code'] as String,
                              ),
                      ),
                ],
              ),
            const SizedBox(height: 16),
            TextField(
              controller: problem,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: t(
                  'সমস্যার বিবরণ (ঐচ্ছিক)',
                  'Problem description (optional)',
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t('ওয়ালেট ব্যালেন্স', 'Wallet balance'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text('৳${balance?.toStringAsFixed(2) ?? '—'}'),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: busy || topUpId != null ? null : topUp,
                      icon: const Icon(Icons.add),
                      label: Text(
                        t('ওয়ালেটে টাকা যোগ করুন', 'Add money to wallet'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (topUpId != null)
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await verifyTopUp();
                        } catch (_) {
                          if (mounted) {
                            setState(
                              () => error = t(
                                'যাচাই করা যায়নি।',
                                'Could not verify payment.',
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => busy = false);
                        }
                      },
                child: Text(t('টাকা যোগের অবস্থা যাচাই', 'Verify top up')),
              ),
            if (topUpId != null && topUpUrl != null)
              TextButton(
                onPressed: busy ? null : () => resumePayment(topUp: true),
                child: Text(t('পেমেন্ট চালিয়ে যান', 'Continue payment')),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: busy || speciesCode == null || topUpId != null
                  ? null
                  : () => submit(useWallet: true),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: Text(t('ওয়ালেট দিয়ে বুক করুন', 'Book with wallet')),
            ),
            OutlinedButton.icon(
              onPressed: busy || speciesCode == null || topUpId != null
                  ? null
                  : () => submit(),
              icon: const Icon(Icons.payments_outlined),
              label: Text(t('অনলাইনে পেমেন্ট করুন', 'Pay online')),
            ),
          ],
        ] else ...[
          if (widget.service?['title'] is String)
            Text(
              widget.service!['title'] as String,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          if (widget.fee != null)
            Text(t('ফি ৳${widget.fee}', 'Fee ৳${widget.fee}')),
          if (!widget.instant) ...[
            Text(
              t(
                'সময় বাছুন · প্রতি স্লট ২০ মিনিট',
                'Choose a time · 20-minute slots',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              t(
                'সময় বাংলাদেশ সময় অনুযায়ী।',
                'Times are shown in Bangladesh time.',
              ),
            ),
            if (loading)
              const LinearProgressIndicator()
            else if (failed)
              TextButton(
                onPressed: loadSlots,
                child: Text(t('আবার চেষ্টা করুন', 'Retry')),
              )
            else if (slots.isEmpty)
              Text(t('এই সপ্তাহে সময় নেই।', 'No times available this week.'))
            else
              Wrap(
                spacing: 8,
                children: [
                  for (final slot in slots)
                    ChoiceChip(
                      label: Text(slotLabel(slot)),
                      selected: selected == slot,
                      onSelected: (_) => setState(() => selected = slot),
                    ),
                ],
              ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: problem,
            maxLines: 4,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: t('সমস্যার সংক্ষিপ্ত বিবরণ', 'Describe the problem'),
            ),
          ),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(t('পেমেন্টে যান', 'Continue to payment')),
          ),
        ],
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );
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

class _InstantWaitingCard extends StatefulWidget {
  const _InstantWaitingCard({
    required this.api,
    required this.id,
    required this.language,
  });
  final AuthApi api;
  final String id;
  final AppLanguage language;
  @override
  State<_InstantWaitingCard> createState() => _InstantWaitingCardState();
}

class _InstantWaitingCardState extends State<_InstantWaitingCard> {
  Timer? timer;
  DateTime? deadline;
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
      if (!mounted) return;
      setState(() {
        status = data['status'] as String;
        deadline = DateTime.tryParse(data['respondBy']?.toString() ?? '');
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
  Widget build(BuildContext context) {
    final remaining = deadline?.difference(DateTime.now()).inSeconds;
    final seconds = (remaining ?? 0).clamp(0, 600);
    final time =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final label = switch (status) {
      'IN_PROGRESS' => t('ডাক্তার গ্রহণ করেছেন', 'Doctor accepted'),
      'REFUNDED' => t(
        'টাকা ওয়ালেটে ফেরত দেওয়া হয়েছে',
        'Refunded to your wallet',
      ),
      'REFUND_PENDING' ||
      'EXPIRED' ||
      'DOCTOR_DECLINED' => t('ফেরত প্রক্রিয়াধীন', 'Refund in progress'),
      _ => t('ডাক্তারের উত্তরের অপেক্ষায়', 'Waiting for the doctor'),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleMedium),
            if (status == 'AWAITING_DOCTOR' && deadline != null)
              Text(time, style: Theme.of(context).textTheme.headlineSmall),
            if (failed)
              TextButton(
                onPressed: load,
                child: Text(t('আবার চেষ্টা করুন', 'Retry')),
              ),
          ],
        ),
      ),
    );
  }
}
