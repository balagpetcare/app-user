part of '../../main.dart';

class _DashboardSummary {
  const _DashboardSummary(this.total, this.active);
  final int total;
  final int active;

  factory _DashboardSummary.fromContext(Map<String, dynamic> context) {
    final farm = context['farmSummary'];
    if (farm is! Map ||
        farm['animalCount'] is! int ||
        farm['activeAnimalCount'] is! int) {
      throw const FormatException('Farm summary unavailable.');
    }
    return _DashboardSummary(
      farm['animalCount'] as int,
      farm['activeAnimalCount'] as int,
    );
  }
}

class EnterpriseHome extends StatefulWidget {
  const EnterpriseHome({
    required this.controller,
    required this.onNavigate,
    required this.onFarms,
    required this.onAnimals,
    super.key,
  });
  final AppController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback onFarms;
  final VoidCallback onAnimals;
  @override
  State<EnterpriseHome> createState() => _EnterpriseHomeState();
}

class _EnterpriseHomeState extends State<EnterpriseHome> {
  _DashboardSummary? summary;
  bool loading = false;
  bool failed = false;
  int generation = 0;
  String? userId;
  AppLanguage get language => widget.controller.language;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    userId = widget.controller.user?.id;
    if (widget.controller.user != null) load();
  }

  @override
  void didUpdateWidget(covariant EnterpriseHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (userId != widget.controller.user?.id) {
      userId = widget.controller.user?.id;
      generation++;
      summary = null;
      failed = false;
      loading = false;
      if (widget.controller.user != null) load();
    }
  }

  Future<void> load() async {
    if (widget.controller.user == null) return;
    final request = ++generation;
    final requestUserId = userId;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final value = _DashboardSummary.fromContext(
        await widget.controller.authApi.dashboardContext(),
      );
      if (!mounted || request != generation) return;
      setState(() {
        summary = value;
        loading = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (!mounted || request != generation) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final user = widget.controller.user;
    return RefreshIndicator(
      onRefresh: load,
      child: _DashboardScroll(
        children: [
          _DashboardIntro(
            title: user?.name.isNotEmpty == true
                ? copy('স্বাগতম, ${user!.name}', 'Welcome, ${user.name}')
                : T.of(language, 'welcome'),
            subtitle: copy(
              'খামার ও প্রাণীর যত্নের তথ্য এক জায়গায় দেখুন।',
              'Your farm and animal care, in one place.',
            ),
          ),
          const SizedBox(height: 24),
          Text(
            copy('খামারের সারাংশ', 'Farm overview'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _DashboardPanel(
            child: user == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy(
                          'খামারের তথ্য দেখতে লগইন করুন।',
                          'Sign in to view your farm information.',
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () =>
                            widget.onNavigate(_AppDestination.profile),
                        icon: const Icon(Icons.login),
                        label: Text(T.of(language, 'login')),
                      ),
                    ],
                  )
                : loading && summary == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : failed
                ? _DashboardError(language: language, onRetry: load)
                : summary == null
                ? const SizedBox.shrink()
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _DashboardMetric(
                              icon: Icons.pets_outlined,
                              value: summary!.total,
                              label: copy('মোট প্রাণী', 'Total animals'),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 56,
                            color: scheme.outlineVariant,
                          ),
                          Expanded(
                            child: _DashboardMetric(
                              icon: Icons.check_circle_outline,
                              value: summary!.active,
                              label: copy('সক্রিয় প্রাণী', 'Active animals'),
                            ),
                          ),
                        ],
                      ),
                      if (summary!.total == 0) ...[
                        const SizedBox(height: 12),
                        Text(
                          copy(
                            'এখনো কোনো প্রাণীর তথ্য নেই।',
                            'No animals recorded yet.',
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 24),
          Text(
            copy('খামার ও প্রাণী', 'Farms and animals'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _DashboardPanel(
            child: Column(
              children: [
                _DashboardAction(
                  icon: Icons.agriculture_outlined,
                  title: T.of(language, 'farm'),
                  subtitle: copy(
                    'খামার যোগ ও পরিচালনা করুন',
                    'Add and manage farms',
                  ),
                  onTap: widget.onFarms,
                ),
                Divider(height: 24, color: scheme.outlineVariant),
                _DashboardAction(
                  icon: Icons.pets_outlined,
                  title: T.of(language, 'animals'),
                  subtitle: copy(
                    'প্রাণী নিবন্ধন ও দেখুন',
                    'Register and view animals',
                  ),
                  onTap: widget.onAnimals,
                ),
                Divider(height: 24, color: scheme.outlineVariant),
                _DashboardAction(
                  icon: Icons.grass_outlined,
                  title: copy('খাদ্য ও রেশন', 'Feed and rations'),
                  subtitle: copy(
                    'খাদ্য তালিকা ও দৈনিক ফিডিং পরিচালনা করুন',
                    'Manage feed, rations and daily feeding',
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          FeedManagementScreen(controller: widget.controller),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            T.of(language, 'chooseService'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _DashboardPanel(
            child: Column(
              children: [
                _DashboardAction(
                  icon: Icons.medical_services_outlined,
                  title: T.of(language, 'services'),
                  subtitle: copy(
                    'সেবার বিভাগ দেখুন',
                    'Browse service categories',
                  ),
                  onTap: () => widget.onNavigate(_AppDestination.services),
                ),
                Divider(height: 24, color: scheme.outlineVariant),
                _DashboardAction(
                  icon: Icons.notifications_none,
                  title: T.of(language, 'inbox'),
                  subtitle: copy(
                    'আপনার বিজ্ঞপ্তি দেখুন',
                    'View your notifications',
                  ),
                  onTap: () => widget.onNavigate(_AppDestination.inbox),
                ),
              ],
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 24),
            Text(
              copy('সাম্প্রতিক কার্যক্রম', 'Recent activity'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _RecentActivity(
              key: ValueKey((user.id, generation)),
              controller: widget.controller,
              language: language,
              onInbox: () => widget.onNavigate(_AppDestination.inbox),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            copy('দ্রুত প্রবেশ', 'Quick access'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _DashboardPanel(
            child: Column(
              children: [
                _DashboardAction(
                  icon: Icons.agriculture_outlined,
                  title: copy('খামার ব্যবস্থাপনা', 'Farm management'),
                  subtitle: copy(
                    'খামার ও প্রাণীর তথ্য দেখুন',
                    'View farms and animals',
                  ),
                  onTap: () => widget.onNavigate(_AppDestination.farm),
                ),
                Divider(height: 24, color: scheme.outlineVariant),
                _DashboardAction(
                  icon: Icons.storefront_outlined,
                  title: T.of(language, 'shopTab'),
                  subtitle: copy('দোকানের পাতায় যান', 'Open the shop page'),
                  onTap: () => widget.onNavigate(_AppDestination.shop),
                ),
                Divider(height: 24, color: scheme.outlineVariant),
                _DashboardAction(
                  icon: Icons.person_outline,
                  title: T.of(language, 'profile'),
                  subtitle: copy(
                    'অ্যাকাউন্ট ও সেটিংস দেখুন',
                    'View your account and settings',
                  ),
                  onTap: () => widget.onNavigate(_AppDestination.profile),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardScroll extends StatelessWidget {
  const _DashboardScroll({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsets.all(constraints.maxWidth >= 600 ? 24 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _DashboardIntro extends StatelessWidget {
  const _DashboardIntro({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showImage =
            constraints.maxWidth >= 400 &&
            MediaQuery.textScalerOf(context).scale(16) <= 18;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.headlineSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showImage) ...[
                  const SizedBox(width: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/home/hero_farm_vet.png',
                      width: 120,
                      height: 100,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    required this.icon,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          value.toString(),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.language, required this.onRetry});
  final AppLanguage language;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _authCopy(
          language,
          'তথ্য আনা যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
          'Could not load information. Check your connection and try again.',
        ),
      ),
      TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: Text(T.of(language, 'retry')),
      ),
    ],
  );
}

class _NotificationPreferences extends StatefulWidget {
  const _NotificationPreferences({required this.controller, super.key});
  final AppController controller;
  @override
  State<_NotificationPreferences> createState() =>
      _NotificationPreferencesState();
}

class _NotificationPreferencesState extends State<_NotificationPreferences> {
  Map<String, dynamic>? settings;
  bool busy = false;
  bool failed = false;
  static const fields = [
    ('pushEnabled', 'পুশ বিজ্ঞপ্তি', 'Push notifications'),
    ('treatmentReminderEnabled', 'চিকিৎসার রিমাইন্ডার', 'Treatment reminders'),
    ('vaccineReminderEnabled', 'টিকার রিমাইন্ডার', 'Vaccination reminders'),
    ('orderServiceEnabled', 'সেবা ও অর্ডারের খবর', 'Service and order updates'),
    ('marketingEnabled', 'প্রচারমূলক বিজ্ঞপ্তি', 'Promotional notifications'),
  ];
  String copy(String bn, String en) =>
      _authCopy(widget.controller.language, bn, en);
  @override
  void initState() {
    super.initState();
    if (widget.controller.user != null) load();
  }

  Future<void> load() async {
    final requestUserId = widget.controller.user?.id;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.controller.authApi.notificationSettings();
      if (!mounted) return;
      final values = result['settings'];
      if (values is! Map) throw const FormatException('Invalid settings.');
      setState(() {
        settings = Map<String, dynamic>.from(values);
        busy = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  Future<void> update(String key, bool value) async {
    final requestUserId = widget.controller.user?.id;
    setState(() => busy = true);
    try {
      final result = await widget.controller.authApi.updateNotificationSetting(
        key,
        value,
      );
      final values = result['settings'];
      if (values is! Map) throw const FormatException('Invalid settings.');
      if (mounted) setState(() => settings = Map<String, dynamic>.from(values));
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy(
                'পরিবর্তন সংরক্ষণ করা যায়নি।',
                'Could not save the change.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller.user == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          copy(
            'পছন্দ পরিবর্তন করতে লগইন করুন।',
            'Sign in to change preferences.',
          ),
        ),
      );
    }
    if (busy && settings == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (failed) {
      return _DashboardError(
        language: widget.controller.language,
        onRetry: load,
      );
    }
    return Column(
      children: [
        for (final field in fields)
          if (settings?[field.$1] is bool)
            SwitchListTile(
              value: settings![field.$1] as bool,
              onChanged: busy ? null : (value) => update(field.$1, value),
              title: Text(copy(field.$2, field.$3)),
            ),
      ],
    );
  }
}

class EnterpriseServices extends StatelessWidget {
  const EnterpriseServices({
    required this.language,
    required this.onDoctors,
    required this.api,
    super.key,
  });
  final AppLanguage language;
  final VoidCallback onDoctors;
  final AuthApi api;
  @override
  Widget build(BuildContext context) => _DashboardScroll(
    children: [
      Text(
        T.of(language, 'services'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 8),
      Text(
        _authCopy(
          language,
          'প্রয়োজন অনুযায়ী সেবার বিভাগ দেখুন।',
          'Explore service categories for your animals.',
        ),
      ),
      const SizedBox(height: 24),
      _DashboardPanel(
        child: _DashboardAction(
          icon: Icons.bolt_outlined,
          title: _authCopy(
            language,
            'জরুরি অনলাইন পরামর্শ',
            'Emergency online consultation',
          ),
          subtitle: _authCopy(
            language,
            'প্রাণীর ধরন বেছে প্রস্তুত ডাক্তার খুঁজুন',
            'Choose an animal and find available doctors',
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  EmergencyDoctorSearch(api: api, language: language),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      _DashboardPanel(
        child: Column(
          children: [
            _DashboardAction(
              icon: Icons.agriculture_outlined,
              title: _authCopy(language, 'খামারের প্রাণী', 'Farm animals'),
              subtitle: _authCopy(
                language,
                'অনলাইন পরামর্শ ও খামার ভিজিট',
                'Online advice and farm visits',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DoctorDiscoveryScreen(
                    language: language,
                    api: api,
                    pets: false,
                  ),
                ),
              ),
            ),
            Divider(
              height: 24,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            _DashboardAction(
              icon: Icons.pets_outlined,
              title: _authCopy(language, 'পোষা প্রাণী', 'Pets'),
              subtitle: _authCopy(
                language,
                'প্রাণী অনুযায়ী সেবা খুঁজুন',
                'Find care by species',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DoctorDiscoveryScreen(
                    language: language,
                    api: api,
                    pets: true,
                  ),
                ),
              ),
            ),
            Divider(
              height: 24,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            _DashboardAction(
              icon: Icons.medical_information_outlined,
              title: T.of(language, 'vet'),
              subtitle: _authCopy(
                language,
                'ডাক্তারদের তালিকা দেখুন',
                'Browse the doctor directory',
              ),
              onTap: onDoctors,
            ),
            Divider(
              height: 24,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            _DashboardAction(
              icon: Icons.vaccines_outlined,
              title: T.of(language, 'vaccination'),
              subtitle: _authCopy(
                language,
                'বিস্তারিত এখনো উপলব্ধ নয়',
                'Details are not yet available',
              ),
              onTap: null,
            ),
          ],
        ),
      ),
    ],
  );
}

class _InboxItem {
  const _InboxItem(this.title, this.body, this.read, {this.notification});
  final String title;
  final String body;
  final bool read;
  final PraniNotification? notification;
  factory _InboxItem.fromJson(dynamic value) {
    if (value is! Map ||
        value['title'] is! String ||
        value['body'] is! String) {
      throw const FormatException('Invalid notification.');
    }
    return _InboxItem(
      value['title'] as String,
      value['body'] as String,
      value['readAt'] != null,
      notification: PraniNotification.fromJson(value),
    );
  }
}

class _RecentActivity extends StatefulWidget {
  const _RecentActivity({
    required this.controller,
    required this.language,
    required this.onInbox,
    super.key,
  });
  final AppController controller;
  final AppLanguage language;
  final VoidCallback onInbox;
  @override
  State<_RecentActivity> createState() => _RecentActivityState();
}

class _RecentActivityState extends State<_RecentActivity> {
  late Future<List<_InboxItem>> future = fetch();
  Future<List<_InboxItem>> fetch() async {
    final userId = widget.controller.user?.id;
    final Map<String, dynamic> data;
    try {
      data = await widget.controller.authApi.notifications(limit: 3);
    } catch (error) {
      await widget.controller.expireSessionFor(userId, error);
      rethrow;
    }
    final items = data['items'];
    if (items is! List) throw const FormatException('Invalid activity.');
    return items.map(_InboxItem.fromJson).toList();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_InboxItem>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const _DashboardPanel(
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return _DashboardPanel(
          child: _DashboardError(
            language: widget.language,
            onRetry: () => setState(() => future = fetch()),
          ),
        );
      }
      final items = snapshot.data ?? [];
      return _DashboardPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.isEmpty)
              Text(
                _authCopy(
                  widget.language,
                  'এখনো কোনো কার্যক্রম নেই।',
                  'No recent activity yet.',
                ),
              )
            else
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    item.read
                        ? Icons.notifications_none
                        : Icons.mark_email_unread_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(item.title),
                ),
            TextButton(
              onPressed: widget.onInbox,
              child: Text(
                _authCopy(widget.language, 'ইনবক্স দেখুন', 'View inbox'),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class DoctorDirectory extends StatefulWidget {
  const DoctorDirectory({required this.language, required this.api, super.key});
  final AppLanguage language;
  final AuthApi api;
  @override
  State<DoctorDirectory> createState() => _DoctorDirectoryState();
}

class _DoctorDirectoryState extends State<DoctorDirectory> {
  List<Map<String, dynamic>> doctors = [];
  bool loading = false;
  bool failed = false;
  bool more = false;
  String copy(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool next = false}) async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.api.doctorDirectory(
        offset: next ? doctors.length : 0,
      );
      final list = data['doctors'];
      final pagination = data['pagination'];
      if (list is! List ||
          pagination is! Map ||
          pagination['hasMore'] is! bool) {
        throw const FormatException('Invalid directory.');
      }
      final parsed = list
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        doctors = next ? [...doctors, ...parsed] : parsed;
        more = pagination['hasMore'] as bool;
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(T.of(widget.language, 'vet'))),
    body: RefreshIndicator(
      onRefresh: () => load(),
      child: _DashboardScroll(
        children: [
          Text(
            copy('ডাক্তারদের তালিকা', 'Doctor directory'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          if (loading && doctors.isEmpty)
            const Center(child: CircularProgressIndicator()),
          if (failed)
            _DashboardError(
              language: widget.language,
              onRetry: () => load(next: doctors.isNotEmpty),
            ),
          if (!loading && !failed && doctors.isEmpty)
            _DashboardPanel(
              child: Text(
                copy('এখন কোনো ডাক্তার পাওয়া যায়নি।', 'No doctors found.'),
              ),
            ),
          for (final doctor in doctors) ...[
            _DashboardPanel(
              onTap: doctor['id'] is String
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DoctorProfileScreen(
                          api: widget.api,
                          language: widget.language,
                          doctorId: doctor['id'] as String,
                        ),
                      ),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          doctor['name'] is String
                              ? doctor['name'] as String
                              : T.of(widget.language, 'doctor'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  if (doctor['degreeOrQualification'] is String) ...[
                    const SizedBox(height: 4),
                    Text(doctor['degreeOrQualification'] as String),
                  ],
                  if (doctor['areaText'] is String &&
                      (doctor['areaText'] as String).isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 20),
                        const SizedBox(width: 4),
                        Expanded(child: Text(doctor['areaText'] as String)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (more)
            OutlinedButton(
              onPressed: loading ? null : () => load(next: true),
              child: Text(copy('আরও দেখুন', 'Load more')),
            ),
          if (loading && doctors.isNotEmpty)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    ),
  );
}

class EnterpriseInbox extends StatefulWidget {
  const EnterpriseInbox({
    required this.controller,
    required this.onProfile,
    required this.active,
    this.onMessages,
    super.key,
  });
  final AppController controller;
  final VoidCallback onProfile;
  final bool active;
  final VoidCallback? onMessages;
  @override
  State<EnterpriseInbox> createState() => _EnterpriseInboxState();
}

class _EnterpriseInboxState extends State<EnterpriseInbox> {
  List<_InboxItem> items = [];
  int total = 0;
  int generation = 0;
  bool loaded = false;
  bool loading = false;
  bool failed = false;
  bool marking = false;
  String? userId;
  AppLanguage get language => widget.controller.language;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    userId = widget.controller.user?.id;
    if (widget.active && userId != null) load();
  }

  @override
  void didUpdateWidget(covariant EnterpriseInbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (userId != widget.controller.user?.id) {
      userId = widget.controller.user?.id;
      generation++;
      items = [];
      total = 0;
      loaded = loading = failed = marking = false;
    }
    if (widget.active &&
        widget.controller.user != null &&
        !loaded &&
        !loading &&
        !failed) {
      load();
    }
  }

  Future<void> load({bool more = false}) async {
    if (widget.controller.user == null) return;
    final request = ++generation;
    final requestUserId = userId;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.controller.authApi.notifications(
        offset: more ? items.length : 0,
      );
      final raw = data['items'];
      final count = data['total'];
      if (raw is! List || count is! int) {
        throw const FormatException('Invalid inbox.');
      }
      final parsed = raw.map(_InboxItem.fromJson).toList();
      if (!mounted || request != generation) return;
      setState(() {
        items = more ? [...items, ...parsed] : parsed;
        total = count;
        loaded = true;
        loading = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (!mounted || request != generation) return;
      setState(() {
        failed = true;
        loading = false;
      });
    }
  }

  Future<void> markAll() async {
    if (marking) return;
    final request = ++generation;
    setState(() {
      marking = true;
      failed = false;
    });
    try {
      await widget.controller.authApi.markNotificationsRead();
      if (!mounted || request != generation) return;
      setState(() => marking = false);
      await load();
    } catch (_) {
      if (!mounted || request != generation) return;
      setState(() {
        marking = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: load,
      child: _DashboardScroll(
        children: [
          Text(T.of(language, 'inbox'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            copy(
              'আপনার সেবাসংক্রান্ত বিজ্ঞপ্তি এখানে পাবেন।',
              'Your service notifications appear here.',
            ),
          ),
          const SizedBox(height: 24),
          if (widget.controller.user != null && widget.onMessages != null) ...[
            _DashboardPanel(
              child: _DashboardAction(
                icon: Icons.forum_outlined,
                title: T.of(language, 'messages'),
                subtitle: copy(
                  'কথোপকথন ও কল দেখুন',
                  'View conversations and calls',
                ),
                onTap: widget.onMessages,
              ),
            ),
            const SizedBox(height: 20),
          ],
          if (widget.controller.user == null)
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy(
                      'বিজ্ঞপ্তি দেখতে লগইন করুন।',
                      'Sign in to view notifications.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: widget.onProfile,
                    icon: const Icon(Icons.login),
                    label: Text(T.of(language, 'login')),
                  ),
                ],
              ),
            )
          else if (loading && !loaded)
            const Center(child: CircularProgressIndicator())
          else ...[
            if (failed) _DashboardError(language: language, onRetry: load),
            if (loaded && items.isEmpty && !failed)
              _DashboardPanel(
                child: Text(
                  copy('এখনো কোনো বিজ্ঞপ্তি নেই।', 'No notifications yet.'),
                ),
              ),
            if (items.any((item) => !item.read))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: marking || loading ? null : markAll,
                  child: Text(
                    copy('সব পড়া হয়েছে চিহ্নিত করুন', 'Mark all as read'),
                  ),
                ),
              ),
            for (final item in items) ...[
              PraniNotificationTile(
                item: item.notification!,
                english: language == AppLanguage.english,
                onOpen: () async {
                  final n = item.notification!;
                  await Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => PraniNotificationDetail(item: n, english: language == AppLanguage.english),
                  ));
                  if (!mounted || n.read || n.id.isEmpty) return;
                  try {
                    await widget.controller.authApi.markNotificationRead(n.id);
                    if (mounted) await load();
                  } catch (_) {
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(copy('পড়া হিসেবে চিহ্নিত করা যায়নি।', 'Could not mark as read.'))));
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            if (items.length < total)
              OutlinedButton(
                onPressed: loading || marking ? null : () => load(more: true),
                child: Text(copy('আরও দেখুন', 'Load more')),
              ),
          ],
        ],
      ),
    );
  }
}
