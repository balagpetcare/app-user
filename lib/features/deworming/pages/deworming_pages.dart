import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/deworming_providers.dart';

String _date(String key) => key.length >= 10 ? key.substring(0, 10) : key;

class DewormHistoryPage extends ConsumerWidget {
  const DewormHistoryPage({required this.animalId, super.key});
  final String animalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _DewormListPage(
    title: 'কৃমিনাশকের ইতিহাস',
    future: ref.watch(dewormHistoryProvider(animalId)),
    empty: 'কোনো কৃমিনাশকের ইতিহাস নেই।',
    children: (history) => history.events
        .map(
          (event) => ListTile(
            title: Text(event.targetNameBn),
            subtitle: Text(
              '${_date(event.administeredOnKey)} · ${event.source}',
            ),
            trailing: event.doseText == null ? null : Text(event.doseText!),
          ),
        )
        .toList(),
  );
}

class DewormEventsPage extends ConsumerWidget {
  const DewormEventsPage({required this.animalId, super.key});
  final String animalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _DewormListPage(
    title: 'কৃমিনাশকের নথি',
    future: ref.watch(dewormEventsProvider(animalId)),
    empty: 'কোনো কৃমিনাশকের নথি নেই।',
    children: (events) => events.events
        .map(
          (event) => ListTile(
            title: Text(event.targetNameBn),
            subtitle: Text(
              '${_date(event.administeredOnKey)} · ${event.verification}',
            ),
            trailing: event.coveredCount == null
                ? null
                : Text('${event.coveredCount}'),
          ),
        )
        .toList(),
  );
}

class DewormSetupStubPage extends StatelessWidget {
  const DewormSetupStubPage({required this.animalId, super.key});
  final String animalId;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('কৃমিনাশক সেটআপ')),
    body: const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'কৃমিনাশকের ইতিহাসের তথ্য দিন। সেটআপ ফর্ম পরবর্তী ধাপে আসবে।',
      ),
    ),
  );
}

class _DewormListPage<T> extends StatelessWidget {
  const _DewormListPage({
    required this.title,
    required this.future,
    required this.empty,
    required this.children,
  });
  final String title;
  final AsyncValue<T> future;
  final String empty;
  final List<Widget> Function(T value) children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: future.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('তথ্য আনা যায়নি। আবার চেষ্টা করুন।')),
      data: (value) {
        final rows = children(value);
        if (rows.isEmpty) return Center(child: Text(empty));
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (_, index) => rows[index],
        );
      },
    ),
  );
}

class DewormPlanSummary extends ConsumerWidget {
  const DewormPlanSummary({required this.animalId, super.key});
  final String animalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(dewormPlanProvider(animalId));
    return plan.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('কৃমিনাশকের পরিকল্পনা আনা যায়নি।'),
      data: (value) {
        final overdue = value.items
            .where((item) => item.state == 'OVERDUE')
            .length;
        final next = value.items
            .where((item) => item.state != 'DONE')
            .firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (value.needsHistoryAnswer)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('কৃমিনাশকের ইতিহাসের তথ্য প্রয়োজন'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pushNamed(
                  context,
                  '/deworming/animals/$animalId/setup',
                ),
              ),
            if (!value.available && !value.needsHistoryAnswer)
              const Text('কোনো কৃমিনাশক পরিকল্পনা নেই।'),
            if (value.available && !value.vetApproved)
              const Text('সাধারণ নির্দেশিকা — ডাক্তার-অনুমোদিত নয়'),
            if (next != null)
              Text(
                'পরবর্তী: ${next.targetNameBn} · ${_date(next.plannedOnKey)}',
              ),
            if (overdue > 0) Text('বকেয়া: $overdue'),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/deworming/animals/$animalId/history',
                  ),
                  child: const Text('ইতিহাস'),
                ),
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/deworming/animals/$animalId/events',
                  ),
                  child: const Text('নথি'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
