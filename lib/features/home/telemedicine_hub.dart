part of '../../main.dart';

class TelemedicineHub extends StatelessWidget {
  const TelemedicineHub({
    super.key,
    required this.language,
    required this.onDoctors,
    required this.onAppointments,
    required this.onMessages,
    required this.onScan,
  });

  final AppLanguage language;
  final VoidCallback onDoctors, onAppointments, onMessages, onScan;

  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries = [
      (
        Icons.medical_services_outlined,
        t('ডাক্তার খুঁজুন', 'Find a doctor'),
        t(
          'প্রাণীর জন্য অনলাইন বা জরুরি পরামর্শ নিন।',
          'Find online or emergency care for your animal.',
        ),
        onDoctors,
      ),
      (
        Icons.calendar_month_outlined,
        t('আমার অ্যাপয়েন্টমেন্ট', 'My appointments'),
        t(
          'নির্ধারিত সময় ও চিকিৎসা সেশন দেখুন।',
          'View scheduled times and consultations.',
        ),
        onAppointments,
      ),
      (
        Icons.forum_outlined,
        t('বার্তা ও কল', 'Messages and calls'),
        t(
          'আগের ও চলমান কথোপকথন খুলুন।',
          'Open previous and active conversations.',
        ),
        onMessages,
      ),
      (
        Icons.qr_code_scanner,
        t('প্রেস্ক্রিপশন যাচাই', 'Verify prescription'),
        t(
          'কাগজের প্রেস্ক্রিপশনের কিউআর কোড স্ক্যান করুন বা নম্বর লিখুন।',
          'Scan a printed prescription or type its number.',
        ),
        onScan,
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('টেলিমেডিসিন', 'Telemedicine'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  t('অনলাইন চিকিৎসাসেবা', 'Online veterinary care'),
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'ডাক্তার খুঁজুন, সেশন ও বার্তা পরিচালনা করুন।',
                    'Find a doctor and manage sessions and messages.',
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                for (final entry in entries) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                        child: Icon(entry.$1),
                      ),
                      title: Text(entry.$2, style: theme.textTheme.titleMedium),
                      subtitle: Text(entry.$3),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: entry.$4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
