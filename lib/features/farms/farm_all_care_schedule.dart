part of '../../main.dart';

class FarmAllCareScheduleScreen extends StatefulWidget {
  const FarmAllCareScheduleScreen({
    required this.controller,
    required this.sections,
    super.key,
  });
  final AppController controller;
  final List<Map<String, dynamic>> sections;
  @override
  State<FarmAllCareScheduleScreen> createState() =>
      _FarmAllCareScheduleScreenState();
}

class _FarmAllCareScheduleScreenState extends State<FarmAllCareScheduleScreen> {
  late final pages = <Map<String, String?>>[
    {for (final s in widget.sections) s['id'].toString(): null},
  ];

  Future<_PlanData> load() async {
    final tasks = <_PlanData>[];
    final next = <String, String?>{};
    var unavailable = 0;
    final ids = pages.last.keys.toList();
    final names = {
      for (final s in widget.sections) s['id'].toString(): _planText(s['name']),
    };
    for (var i = 0; i < ids.length; i += 4) {
      await Future.wait(
        ids.skip(i).take(4).map((id) async {
          final cursor = pages.last[id];
          final data = await widget.controller.authApi.planningRequest(
            'GET',
            _planPath(id, 'care-schedule') +
                (cursor == null ? '' : '?cursor=$cursor'),
          );
          unavailable += (data['unavailable'] as num? ?? 0).toInt();
          for (final task in _planRows(data['tasks'])) {
            tasks.add({...task, 'sectionId': id, 'sectionName': names[id]});
          }
          if (data['nextCursor'] is String) {
            next[id] = data['nextCursor'] as String;
          }
        }),
      );
    }
    tasks.sort(
      (a, b) => _planText(a['dueKey']).compareTo(_planText(b['dueKey'])),
    );
    return {'tasks': tasks, 'next': next, 'unavailable': unavailable};
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    String tr(String bn, String en) => _planCopy(c, bn, en);
    return _PlanPage(
      controller: c,
      title: tr('সব বিভাগের পরিচর্যা সূচি', 'All section care schedules'),
      identity: pages.length.toString(),
      load: load,
      builder: (data, reload) => [
        Text(
          tr(
            'অনুমোদিত টিকা ও কৃমিনাশক সূচি',
            'Published vaccine and deworm schedules',
          ),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if ((data['unavailable'] as num? ?? 0) > 0)
          _DashboardPanel(
            child: Text(
              tr(
                'কিছু প্রাণীর পরিকল্পনা অসম্পূর্ণ বা অপেক্ষমাণ।',
                'Some animals have incomplete or pending plans.',
              ),
            ),
          ),
        for (final task in _planRows(data['tasks'])) ...[
          const SizedBox(height: 8),
          _DashboardPanel(
            child: _DashboardAction(
              icon: Icons.event_note_outlined,
              title: _planText(task['titleBn']),
              subtitle:
                  '${_planText(task['sectionName'])} · ${_planText(task['name'], _planText(task['tagNumber']))} · ${_planText(task['dueKey'])}',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AnimalProfileScreen(
                    controller: c,
                    animalId: task['animalId'].toString(),
                    farmId: task['sectionId'].toString(),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (_planRows(data['tasks']).isEmpty)
          Text(
            tr(
              'এই পাতায় প্রকাশিত কাজ নেই।',
              'No published tasks on this page.',
            ),
          ),
        Wrap(
          children: [
            if (pages.length > 1)
              TextButton(
                onPressed: () => setState(() => pages.removeLast()),
                child: Text(tr('আগের পাতা', 'Previous')),
              ),
            if (_planMap(data['next']).isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  pages.add(Map<String, String?>.from(_planMap(data['next'])));
                }),
                child: Text(tr('পরের পাতা', 'Next')),
              ),
          ],
        ),
      ],
    );
  }
}
