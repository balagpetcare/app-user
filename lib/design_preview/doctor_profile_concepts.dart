import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../main.dart' show PraniDoctorUserApp;

class _ContourPainter extends CustomPainter {
  const _ContourPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(Offset(size.width + 32, -32), 48 + i * 14.0, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ContourPainter oldDelegate) => color != oldDelegate.color;
}

// A local design review surface. All identities and prices below are examples.
enum ProfileConcept { overview, tabs, service }

enum ProfilePreviewState {
  available,
  doctorOffline,
  empty,
  loading,
  error,
  disconnected,
}

void main() => runApp(const DoctorProfilePreviewApp());

class DoctorProfilePreviewApp extends StatefulWidget {
  const DoctorProfilePreviewApp({super.key});

  @override
  State<DoctorProfilePreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<DoctorProfilePreviewApp> {
  bool english = false;
  bool dark = false;
  ProfilePreviewState dataState = ProfilePreviewState.available;

  String stateLabel(ProfilePreviewState state) => switch (state) {
    ProfilePreviewState.available => english ? 'Available' : 'প্রাপ্য',
    ProfilePreviewState.doctorOffline =>
      english ? 'Doctor offline' : 'ডাক্তার অফলাইন',
    ProfilePreviewState.empty => english ? 'No services' : 'সেবা নেই',
    ProfilePreviewState.loading => english ? 'Loading' : 'লোড হচ্ছে',
    ProfilePreviewState.error => english ? 'Server error' : 'সার্ভার ত্রুটি',
    ProfilePreviewState.disconnected => english ? 'No connection' : 'সংযোগ নেই',
  };

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PraniDoctorUserApp.themeFor(Brightness.light),
    darkTheme: PraniDoctorUserApp.themeFor(Brightness.dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(english ? 'Design review' : 'ডিজাইন পর্যালোচনা'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SwitchListTile(
              title: const Text('English'),
              value: english,
              onChanged: (v) => setState(() => english = v),
            ),
            SwitchListTile(
              title: Text(english ? 'Dark mode' : 'ডার্ক মোড'),
              value: dark,
              onChanged: (v) => setState(() => dark = v),
            ),
            DropdownButtonFormField<ProfilePreviewState>(
              initialValue: dataState,
              decoration: InputDecoration(
                labelText: english ? 'Sample state' : 'নমুনা অবস্থা',
              ),
              items: [
                for (final value in ProfilePreviewState.values)
                  DropdownMenuItem(
                    value: value,
                    child: Text(stateLabel(value)),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => dataState = value ?? dataState),
            ),
            const SizedBox(height: 16),
            for (final concept in [
              ProfileConcept.overview,
              ProfileConcept.tabs,
            ])
              Card(
                child: ListTile(
                  title: Text(
                    concept == ProfileConcept.overview
                        ? (english ? 'A · Single page' : 'A · এক পৃষ্ঠা')
                        : (english ? 'B · Tabs' : 'B · ট্যাব'),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (routeContext) => DoctorProfileConceptPreview(
                        initial: concept,
                        english: english,
                        dataState: dataState,
                        onExit: () => Navigator.of(routeContext).pop(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ExampleService {
  const _ExampleService(
    this.bn,
    this.en,
    this.id,
    this.fee,
    this.icon,
    this.home,
  );
  final String bn, en, id, fee;
  final IconData icon;
  final bool home;
}

const _services = [
  _ExampleService(
    'অনলাইন পরামর্শ',
    'Online consultation',
    'SV-10291',
    '৫৫০',
    Icons.videocam_outlined,
    false,
  ),
  _ExampleService(
    'হোম ভিজিট',
    'Home visit',
    'SV-10292',
    '১,০০০',
    Icons.home_outlined,
    true,
  ),
];

/// Interactive concepts with example data; no network or booking is performed.
class DoctorProfileConceptPreview extends StatefulWidget {
  const DoctorProfileConceptPreview({
    super.key,
    this.initial = ProfileConcept.overview,
    this.english = false,
    this.startOnServicesTab = false,
    this.initialService = 0,
    this.dataState = ProfilePreviewState.available,
    this.onExit,
  });
  final ProfileConcept initial;
  final bool english;
  final bool startOnServicesTab;
  final int initialService;
  final ProfilePreviewState dataState;
  final VoidCallback? onExit;

  @override
  State<DoctorProfileConceptPreview> createState() => _PreviewState();
}

class _PreviewState extends State<DoctorProfileConceptPreview> {
  late ProfileConcept page = widget.initial;
  late ProfilePreviewState dataState = widget.dataState;
  ProfileConcept previous = ProfileConcept.overview;
  late int selected = widget.initialService;
  late bool servicesTab = widget.startOnServicesTab;
  final servicesKey = GlobalKey();
  String t(String bn, String en) => widget.english ? en : bn;
  String get name => t('ডা. সামিরা রহমান', 'Dr. Samira Rahman');
  String get master => 'PD-004281';

  Future<void> copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('আইডি কপি হয়েছে', 'ID copied'))),
      );
    }
  }

  void openService(int index) {
    setState(() {
      previous = page;
      selected = index;
      page = ProfileConcept.service;
    });
  }

  void back() {
    if (page != ProfileConcept.service && widget.onExit != null) {
      widget.onExit!();
      return;
    }
    setState(() {
      page = page == ProfileConcept.service
          ? previous
          : page == ProfileConcept.tabs
          ? ProfileConcept.overview
          : ProfileConcept.tabs;
    });
  }

  Widget gap([double h = 16]) => SizedBox(height: h);
  Text label(String value, {TextStyle? style}) => Text(value, style: style);

  Widget surface(
    Widget child, {
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  Widget idLine(String title, String value) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(color: c.primary),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: t('আইডি কপি করুন', 'Copy ID'),
          onPressed: () => copy(value),
          icon: const Icon(Icons.copy_outlined, size: 20),
        ),
      ],
    );
  }

  Widget identity() {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: c.primaryContainer,
            child: CustomPaint(
              painter: _ContourPainter(
                c.onPrimaryContainer.withValues(alpha: 0.10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: c.surface,
                          child: Icon(
                            Icons.person_outline,
                            size: 36,
                            color: c.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: c.onPrimaryContainer,
                                ),
                              ),
                              Text(
                                t('DVM · পশুচিকিৎসক', 'DVM · Veterinarian'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: c.onPrimaryContainer,
                                ),
                              ),
                              Text(
                                t('পোষা প্রাণী ও গবাদিপশু', 'Pets & livestock'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: c.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    gap(12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 10,
                                color:
                                    dataState ==
                                        ProfilePreviewState.doctorOffline
                                    ? c.onSurfaceVariant
                                    : c.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                dataState == ProfilePreviewState.doctorOffline
                                    ? t('অফলাইন', 'Offline')
                                    : t('অনলাইন', 'Online'),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color:
                                      dataState ==
                                          ProfilePreviewState.doctorOffline
                                      ? c.onSurfaceVariant
                                      : c.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star_outline,
                              size: 20,
                              color: c.onPrimaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              t('৪.৮ (৪২)', '4.8 (42)'),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: c.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: idLine(
              t('মাস্টার ডাক্তার আইডি', 'Master doctor ID'),
              master,
            ),
          ),
        ],
      ),
    );
  }

  Widget heading(String value) =>
      Text(value, style: Theme.of(context).textTheme.titleLarge);

  Widget availability() {
    final c = Theme.of(context).colorScheme;
    return surface(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(t('প্রাপ্যতা', 'Availability')),
          gap(8),
          if (dataState != ProfilePreviewState.empty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.schedule_outlined, size: 20, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t(
                      'সময় নিয়ে অনলাইন পরামর্শ',
                      'Scheduled online consultations',
                    ),
                  ),
                ),
              ],
            ),
          if (dataState != ProfilePreviewState.empty) gap(4),
          if (dataState != ProfilePreviewState.empty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: c.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t(
                      'হোম ভিজিটে এলাকা যাচাই প্রয়োজন',
                      'Home visits require an area check',
                    ),
                  ),
                ),
              ],
            ),
          gap(4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.bolt_outlined, size: 20, color: c.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(
                    'জরুরি কল এখন পাওয়া যাচ্ছে না',
                    'Instant calls unavailable now',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget serviceTile(int index) {
    final s = _services[index];
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openService(index),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(s.icon, color: c.onPrimaryContainer, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(s.bn, s.en), style: theme.textTheme.titleMedium),
                    Text(
                      '${t('সেবা আইডি', 'Service ID')} · ${s.id}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                    gap(4),
                    Text(
                      '৳${widget.english ? (s.home ? '1,000' : '550') : s.fee}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget serviceList() => Column(
    key: servicesKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      heading(t('সেবাসমূহ', 'Services')),
      gap(8),
      if (dataState == ProfilePreviewState.empty)
        surface(
          Text(
            t(
              'এখনও কোনো সেবা প্রকাশিত হয়নি।',
              'No services have been published yet.',
            ),
          ),
        )
      else ...[
        serviceTile(0),
        gap(8),
        serviceTile(1),
      ],
    ],
  );

  Widget about() => surface(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(t('ডাক্তার সম্পর্কে', 'About the doctor')),
        gap(8),
        Text(
          t(
            'পোষা প্রাণী ও গবাদিপশুর স্বাস্থ্য পরামর্শ দেন।',
            'Consultations for pets and livestock.',
          ),
        ),
        gap(8),
        Text(t('অভিজ্ঞতা: ৬ বছর', 'Experience: 6 years')),
        Text(t('এলাকা: বাগেরহাট, গোপালগঞ্জ', 'Areas: Bagerhat, Gopalganj')),
      ],
    ),
  );

  Widget serviceDetail() {
    final s = _services[selected];
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        surface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(s.icon, color: c.primary, size: 32),
              gap(8),
              Text(t(s.bn, s.en), style: theme.textTheme.headlineSmall),
              gap(4),
              Text(name, style: theme.textTheme.bodyLarge),
              gap(12),
              Divider(height: 1, color: c.outlineVariant),
              gap(8),
              idLine(t('সেবা আইডি', 'Service ID'), s.id),
              gap(8),
              Text(
                t('সেবার ফি', 'Service fee'),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                '৳${widget.english ? (s.home ? '1,000' : '550') : s.fee}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: c.primary,
                ),
              ),
            ],
          ),
        ),
        gap(24),
        heading(t('সেবার বিবরণ', 'Service details')),
        gap(8),
        surface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.home
                    ? t('সেবার ধরন: হোম ভিজিট', 'Delivery: Home visit')
                    : t(
                        'সেবার ধরন: ভিডিও পরামর্শ',
                        'Delivery: Video consultation',
                      ),
              ),
              gap(8),
              Text(
                s.home
                    ? t(
                        'আপনার অবস্থান অনুযায়ী সেবার প্রাপ্যতা যাচাই করা হবে।',
                        'Availability depends on your location.',
                      )
                    : t(
                        'সময় বেছে নিয়ে পরামর্শের অনুরোধ করুন।',
                        'Choose a time to request a consultation.',
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void previewAction() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t('ডিজাইন প্রিভিউ', 'Design preview')),
      content: Text(
        t('এটি বুকিংয়ের নমুনা ধাপ।', 'This is a sample booking step.'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('বন্ধ করুন', 'Close')),
        ),
      ],
    ),
  );

  Widget stateView() {
    if (dataState == ProfilePreviewState.loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            gap(12),
            Text(t('প্রোফাইল লোড হচ্ছে', 'Loading profile')),
          ],
        ),
      );
    }
    final offline = dataState == ProfilePreviewState.disconnected;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_outlined : Icons.error_outline,
              size: 40,
            ),
            gap(12),
            Text(
              offline
                  ? t('ইন্টারনেট সংযোগ নেই', 'No internet connection')
                  : t('প্রোফাইল লোড করা যায়নি', 'Could not load profile'),
            ),
            gap(12),
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => dataState = ProfilePreviewState.available),
              icon: const Icon(Icons.refresh),
              label: Text(t('আবার চেষ্টা করুন', 'Retry')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final detail = page == ProfileConcept.service;
    final showState =
        dataState == ProfilePreviewState.loading ||
        dataState == ProfilePreviewState.error ||
        dataState == ProfilePreviewState.disconnected;
    return PopScope(
      canPop: !detail,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && detail) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: back),
          title: Text(
            detail
                ? t('সেবার বিস্তারিত', 'Service details')
                : t('ডাক্তারের প্রোফাইল', 'Doctor profile'),
          ),
        ),
        body: showState
            ? stateView()
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: detail
                          ? [serviceDetail()]
                          : [
                              identity(),
                              gap(16),
                              if (page == ProfileConcept.tabs) ...[
                                SegmentedButton<bool>(
                                  segments: [
                                    ButtonSegment(
                                      value: false,
                                      label: Text(t('পরিচিতি', 'Overview')),
                                    ),
                                    ButtonSegment(
                                      value: true,
                                      label: Text(t('সেবা', 'Services')),
                                    ),
                                  ],
                                  selected: {servicesTab},
                                  onSelectionChanged: (v) =>
                                      setState(() => servicesTab = v.first),
                                ),
                                gap(16),
                                if (servicesTab)
                                  serviceList()
                                else ...[
                                  availability(),
                                  gap(24),
                                  about(),
                                ],
                              ] else ...[
                                availability(),
                                gap(24),
                                serviceList(),
                                gap(24),
                                about(),
                              ],
                            ],
                    ),
                  ),
                ),
              ),
        bottomNavigationBar: detail && !showState
            ? SafeArea(
                top: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(top: BorderSide(color: c.outlineVariant)),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: previewAction,
                    icon: Icon(
                      _services[selected].home
                          ? Icons.location_on_outlined
                          : Icons.calendar_month_outlined,
                    ),
                    label: Text(
                      _services[selected].home
                          ? t('এলাকা যাচাই করুন', 'Check area')
                          : t('সময় বাছুন', 'Choose a time'),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
