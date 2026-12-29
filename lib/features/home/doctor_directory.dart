part of '../../main.dart';

List<Map<String, dynamic>> _doctorMaps(dynamic raw) => raw is List
    ? raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : <Map<String, dynamic>>[];

String _providerKindLabel(String kind, bool english) => switch (kind) {
  'AI_TECHNICIAN' => english ? 'Breeding worker' : 'কৃত্রিম প্রজনন কর্মী',
  'HEALTH_WORKER' => english ? 'Health worker' : 'স্বাস্থ্যকর্মী',
  _ => english ? 'Doctor' : 'ডাক্তার',
};

IconData _providerKindIcon(String kind) => switch (kind) {
  'AI_TECHNICIAN' => Icons.science_outlined,
  'HEALTH_WORKER' => Icons.vaccines_outlined,
  _ => Icons.medical_services_outlined,
};

String _providerModeLabel(String mode, bool english) => switch (mode) {
  'HOME_VISIT' => english ? 'Home visit' : 'হোম ভিজিট',
  'ONLINE' || 'ONLINE_CONSULTATION' => english ? 'Online' : 'অনলাইন',
  'EMERGENCY' ||
  'EMERGENCY_CALL' ||
  'EMERGENCY_HOME' => english ? 'Emergency' : 'জরুরি সেবা',
  _ => english ? 'At clinic' : 'ক্লিনিকে',
};

String _providerAreaLabel(Object? match, bool english) => switch (match) {
  'EXACT' => english ? 'Your area' : 'আপনার এলাকা',
  'NEAR' => english ? 'Nearby area' : 'কাছের এলাকা',
  'DISTRICT' => english ? 'Same district' : 'একই জেলা',
  'REGION' => english ? 'Same region' : 'একই অঞ্চল',
  _ => '',
};

/// Removes internal demo markers such as "(ডেমো)" before a label is shown to users.
final _demoMarker = RegExp(
  r'\s*[\(（]\s*(?:ডেমো|demo)[^\)）]*[\)）]',
  caseSensitive: false,
);
String _publicLabel(String value) => value.replaceAll(_demoMarker, '').trim();

/// Small outlined pill used for service mode, duration and species.
class _ProviderMeta extends StatelessWidget {
  const _ProviderMeta({required this.label, this.icon});
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class NearbyProviderDetailsScreen extends StatefulWidget {
  const NearbyProviderDetailsScreen({
    required this.api,
    required this.language,
    required this.kind,
    required this.providerId,
    this.animalId,
    super.key,
  });
  final AuthApi api;
  final AppLanguage language;
  final String kind;
  final String providerId;
  final String? animalId;

  @override
  State<NearbyProviderDetailsScreen> createState() =>
      _NearbyProviderDetailsScreenState();
}

class _NearbyProviderDetailsScreenState
    extends State<NearbyProviderDetailsScreen> {
  Map<String, dynamic>? provider;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await widget.api.discoveryProvider(
        kind: widget.kind,
        id: widget.providerId,
      );
      ProviderTraffic.of(widget.api).opened(widget.kind, widget.providerId);
      if (mounted) setState(() => provider = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'সেবাদাতার তথ্য পাওয়া যায়নি।',
            'Provider details unavailable.',
          ),
        );
      }
    }
  }

  void book(Map<String, dynamic> service) {
    ProviderTraffic.of(widget.api).contacted(widget.kind, widget.providerId);
    final mode = service['mode']?.toString() ?? 'HOME_VISIT';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DiscoveryBookingScreen(
          api: widget.api,
          language: widget.language,
          item: {
            'offeringId': service['id'],
            'title': _publicLabel(service['title']?.toString() ?? ''),
            'name': _publicLabel(provider?['name']?.toString() ?? ''),
          },
          species:
              (service['species'] as List?)?.whereType<String>().firstOrNull ??
              'cattle_goat',
          mode: mode,
          animalId: widget.animalId,
        ),
      ),
    );
  }

  bool get english => widget.language == AppLanguage.english;

  Widget _panel({
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _DashboardPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh),
              label: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }

  Widget _header(Map<String, dynamic> data) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final kind = data['kind']?.toString() ?? widget.kind;
    final rating = data['rating'] is Map
        ? Map<String, dynamic>.from(data['rating'] as Map)
        : const <String, dynamic>{};
    final average = (rating['avg'] as num?)?.toDouble() ?? 0;
    final count = (rating['count'] as num?)?.toInt() ?? 0;
    final fees = data['fees'] is Map
        ? Map<String, dynamic>.from(data['fees'] as Map)
        : const <String, dynamic>{};
    final experience = (data['experienceYears'] as num?)?.toInt() ?? 0;
    final tags = (data['tags'] as List? ?? const [])
        .whereType<String>()
        .take(6)
        .toList();
    final modes = <String>[
      if (data['acceptsHomeVisit'] == true)
        _providerModeLabel('HOME_VISIT', english),
      if (data['acceptsEmergency'] == true)
        _providerModeLabel('EMERGENCY', english),
      if (data['acceptsOnline'] == true) _providerModeLabel('ONLINE', english),
    ];
    final fee = (fees['visit'] ?? fees['service'] ?? fees['emergency']) is num
        ? (fees['visit'] ?? fees['service'] ?? fees['emergency']) as num
        : null;
    return _DashboardPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _providerKindIcon(kind),
                  color: scheme.onPrimaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _publicLabel(data['name']?.toString() ?? '')
                                    .isNotEmpty
                                ? _publicLabel(data['name'].toString())
                                : t('সেবাদাতা', 'Service provider'),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        if (data['verified'] == true)
                          Tooltip(
                            message: t('যাচাই করা', 'Verified'),
                            child: Icon(
                              Icons.verified,
                              size: 18,
                              color: scheme.primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        _providerKindLabel(kind, english),
                        if (experience > 0)
                          english
                              ? '$experience yrs experience'
                              : '${_numLabel(experience, false)} বছরের অভিজ্ঞতা',
                        _providerAreaLabel(data['areaMatch'], english),
                      ].where((v) => v.isNotEmpty).join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (average > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, size: 16, color: _gold),
                          const SizedBox(width: 3),
                          Text(
                            count > 0
                                ? '${shopRating(average, bengali: !english)} · ${_numLabel(count, english)}'
                                : shopRating(average, bengali: !english),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if ((data['subtitle']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _publicLabel(data['subtitle'].toString()),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if ((data['bio']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _publicLabel(data['bio'].toString()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _statTile(
                  icon: Icons.workspace_premium_outlined,
                  value: experience > 0
                      ? (english
                            ? '$experience yrs'
                            : '${_numLabel(experience, false)} বছর')
                      : '—',
                  label: t('অভিজ্ঞতা', 'Experience'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTile(
                  icon: Icons.star_rounded,
                  value: average > 0
                      ? shopRating(average, bengali: !english)
                      : '—',
                  label: count > 0
                      ? _numLabel(count, english)
                      : t('রেটিং', 'Rating'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTile(
                  icon: Icons.payments_outlined,
                  value: fee != null ? '৳${bookingMoney(fee, english)}' : '—',
                  label: t('সেবার ফি', 'Fee'),
                ),
              ),
            ],
          ),
          if (modes.isNotEmpty || data['isOnline'] == true) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (data['isOnline'] == true)
                  _ProviderMeta(
                    label: t('এখন আছেন', 'Available now'),
                    icon: Icons.bolt,
                  ),
                for (final mode in modes) _ProviderMeta(label: mode),
              ],
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final tag in tags) _ProviderMeta(label: tag)],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statTile({
    required IconData icon,
    required String value,
    required String label,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _serviceCard(Map<String, dynamic> service) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final price = service['priceBdt'] as num?;
    final duration = (service['durationMinutes'] as num?)?.toInt() ?? 0;
    final description = service['description']?.toString() ?? '';
    final species = (service['species'] as List? ?? const [])
        .whereType<String>()
        .take(4)
        .toList();
    final unavailable = service['isActive'] == false;
    return _DashboardPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.medical_services_outlined,
                  size: 20,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _publicLabel(service['title']?.toString() ?? '').isEmpty
                      ? t('সেবা', 'Service')
                      : _publicLabel(service['title'].toString()),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  price == null ? '—' : '৳${bookingMoney(price, english)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _publicLabel(description),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _ProviderMeta(
                label: _providerModeLabel(
                  service['mode']?.toString() ?? '',
                  english,
                ),
                icon: Icons.home_work_outlined,
              ),
              if (duration > 0)
                _ProviderMeta(
                  label: english
                      ? '$duration min'
                      : '${_numLabel(duration, false)} মিনিট',
                  icon: Icons.schedule,
                ),
              for (final animal in species)
                _ProviderMeta(
                  label: _providerSpeciesLabel(animal, english),
                  icon: Icons.pets_outlined,
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: unavailable ? null : () => book(service),
              icon: const Icon(Icons.event_available_outlined),
              label: Text(
                unavailable
                    ? t('এখন পাওয়া যাচ্ছে না', 'Unavailable now')
                    : t('বুক করুন', 'Book now'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title =
        provider?['name']?.toString() ?? t('সেবাদাতা', 'Service provider');
    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _panel(
                icon: Icons.cloud_off_outlined,
                title: t('তথ্য আনা যায়নি', 'Could not load details'),
                body: error!,
                actionLabel: t('আবার চেষ্টা করুন', 'Try again'),
                onAction: () {
                  setState(() => error = null);
                  load();
                },
              ),
            ],
          ),
        ),
      );
    }
    final data = provider;
    if (data == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final services = (data['services'] as List? ?? [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            _header(data),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    t('সেবা', 'Services'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  _numLabel(services.length, english),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (services.isEmpty)
              _panel(
                icon: Icons.inventory_2_outlined,
                title: t('কোনো সেবা নেই', 'No services listed'),
                body: t(
                  'এই সেবাদাতা এখন কোনো সেবা প্রকাশ করেননি।',
                  'This provider has no published service right now.',
                ),
              )
            else
              for (final service in services) ...[
                _serviceCard(service),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

String _areaName(Map<String, dynamic> area, bool english) {
  final name = english
      ? '${area['name'] ?? ''}'
      : '${area['nameBn'] ?? area['name'] ?? ''}';
  return name;
}
