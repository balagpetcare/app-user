part of '../../main.dart';

typedef _PlanData = Map<String, dynamic>;

List<_PlanData> _planRows(dynamic value) => _feedRows(value);
_PlanData _planMap(dynamic value) => _feedMap(value);
String _planText(dynamic value, [String fallback = '']) =>
    value == null || value.toString().trim().isEmpty
    ? fallback
    : value.toString();
String _planCopy(AppController c, String bn, String en) =>
    _authCopy(c.language, bn, en);
String _planDigits(AppController c, dynamic value) {
  final text = value.toString();
  if (c.language == AppLanguage.english) return text;
  const digits = '০১২৩৪৫৬৭৮৯';
  return text.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => digits[int.parse(m[0]!)],
  );
}

String _planToday() => DateTime.now()
    .toUtc()
    .add(const Duration(hours: 6))
    .toIso8601String()
    .substring(0, 10);
String _planId(dynamic value) => Uri.encodeComponent(value.toString());
String _planPath(String farmId, String path) =>
    '/farm-ops/farms/${_planId(farmId)}/$path';

typedef _PlanBuilder = List<Widget> Function(
  _PlanData data,
  VoidCallback reload,
);

class _PlanPage extends StatefulWidget {
  const _PlanPage({
    required this.controller,
    required this.title,
    required this.load,
    required this.builder,
    this.identity = '',
  });
  final AppController controller;
  final String title;
  final Future<_PlanData> Function() load;
  final _PlanBuilder builder;
  final String identity;
  @override
  State<_PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<_PlanPage> {
  late Future<_PlanData> future;
  String? owner;
  int revision = 0;
  Future<_PlanData> load() async {
    final currentOwner = widget.controller.user?.id;
    if (currentOwner == null) return {};
    try {
      return await widget.load();
    } catch (error) {
      await widget.controller.expireSessionFor(currentOwner, error);
      rethrow;
    }
  }

  @override
  void initState() {
    super.initState();
    owner = widget.controller.user?.id;
    future = load();
    widget.controller.addListener(authChanged);
  }

  void authChanged() {
    final next = widget.controller.user?.id;
    if (next == owner || !mounted) return;
    owner = next;
    reload();
  }

  void reload() {
    if (!mounted) return;
    setState(() {
      revision++;
      future = load();
    });
  }

  @override
  void didUpdateWidget(covariant _PlanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity) {
      revision++;
      future = load();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(authChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: widget.controller.user == null
        ? _DashboardScroll(
            children: [
              Text(
                _planCopy(
                  widget.controller,
                  'তথ্য দেখতে লগইন করুন।',
                  'Sign in to view your records.',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<AuthUser>(
                      builder: (_) => AuthScreen(controller: widget.controller),
                    ),
                  );
                  reload();
                },
                child: Text(_planCopy(widget.controller, 'লগইন', 'Sign in')),
              ),
            ],
          )
        : FutureBuilder<_PlanData>(
            key: ValueKey('$owner:$revision'),
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return _DashboardScroll(
                  children: [
                    _DashboardError(
                      language: widget.controller.language,
                      onRetry: reload,
                    ),
                  ],
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  reload();
                  try {
                    await future;
                  } catch (_) {}
                },
                child: _DashboardScroll(
                  children: widget.builder(snapshot.data!, reload),
                ),
              );
            },
          ),
  );
}

Future<void> _planAction(
  BuildContext context,
  AppController c,
  VoidCallback reload,
  Future<void> Function() action,
) async {
  final owner = c.user?.id;
  try {
    await action();
    if (!context.mounted || c.user?.id != owner) return;
    reload();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_planCopy(c, 'সংরক্ষিত হয়েছে।', 'Saved successfully.')),
      ),
    );
  } catch (e) {
    await c.expireSessionFor(owner, e);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _planCopy(
            c,
            'কাজটি করা যায়নি। তথ্য ও সংযোগ যাচাই করুন।',
            'Could not complete the action. Check the details and connection.',
          ),
        ),
      ),
    );
  }
}

Future<bool> _planConfirm(
  BuildContext context,
  AppController c,
  String title,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(_planCopy(c, 'আপনি কি নিশ্চিত?', 'Are you sure?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_planCopy(c, 'বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_planCopy(c, 'নিশ্চিত করুন', 'Confirm')),
          ),
        ],
      ),
    ) ??
    false;

class _PlanField {
  const _PlanField(
    this.key,
    this.label, {
    this.initial = '',
    this.required = false,
    this.number = false,
    this.options,
  });
  final String key, label, initial;
  final bool required, number;
  final Map<String, String>? options;
}

Future<Map<String, String>?> _planForm(
  BuildContext context,
  AppController c,
  String title,
  List<_PlanField> fields,
) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _PlanFormDialog(controller: c, title: title, fields: fields),
);

class _PlanFormDialog extends StatefulWidget {
  const _PlanFormDialog({
    required this.controller,
    required this.title,
    required this.fields,
  });
  final AppController controller;
  final String title;
  final List<_PlanField> fields;
  @override
  State<_PlanFormDialog> createState() => _PlanFormDialogState();
}

class _PlanFormDialogState extends State<_PlanFormDialog> {
  final form = GlobalKey<FormState>();
  late final Map<String, String> values = {
    for (final f in widget.fields) f.key: f.initial,
  };
  @override
  Widget build(BuildContext context) {
    String tr(String bn, String en) => _planCopy(widget.controller, bn, en);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in widget.fields) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      f.label,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (f.options != null)
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: f.options!.containsKey(f.initial)
                          ? f.initial
                          : null,
                      decoration: const InputDecoration(),
                      hint: Text(tr('বাছুন', 'Select')),
                      items: [
                        if (!f.required)
                          DropdownMenuItem(
                            value: '',
                            child: Text(tr('জানি না', 'Unknown')),
                          ),
                        for (final e in f.options!.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => values[f.key] = v ?? '',
                      validator: (v) => f.required && (v == null || v.isEmpty)
                          ? tr('একটি বেছে নিন', 'Select a value')
                          : null,
                    )
                  else
                    TextFormField(
                      initialValue: f.initial,
                      keyboardType: f.number
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : TextInputType.text,
                      decoration: InputDecoration(
                        hintText: f.key == 'date' ? 'YYYY-MM-DD' : null,
                      ),
                      onChanged: (v) => values[f.key] = v,
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (f.required && s.isEmpty) {
                          return tr('তথ্য দিন', 'Enter a value');
                        }
                        if (f.number &&
                            s.isNotEmpty &&
                            (_feedNumber(s) == null || _feedNumber(s)! <= 0)) {
                          return tr(
                            'সঠিক সংখ্যা দিন',
                            'Enter a positive number',
                          );
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('বাতিল', 'Cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(
                context,
                values.map((k, v) => MapEntry(k, v.trim())),
              );
            }
          },
          child: Text(tr('সংরক্ষণ', 'Save')),
        ),
      ],
    );
  }
}

Widget _planHeading(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.only(top: 12, bottom: 8),
  child: Text(title, style: Theme.of(context).textTheme.titleLarge),
);

class FarmPlanningHome extends StatelessWidget {
  const FarmPlanningHome({required this.controller, super.key});
  final AppController controller;
  String tr(String bn, String en) => _planCopy(controller, bn, en);
  @override
  Widget build(BuildContext context) => _PlanPage(
    controller: controller,
    title: tr('খামার পরিকল্পনা', 'Farm planning'),
    load: () async {
      if (controller.user == null) return {};
      final results = await Future.wait([
        controller.authApi.planningRequest('GET', '/site'),
        controller.authApi.planningRequest('GET', '/farm-ops/my-farms'),
      ]);
      final sections = <String, _PlanData>{};
      for (final s in _planRows(results[0]['sections'])) {
        sections[s['id'].toString()] = {...s, 'role': 'OWNER'};
      }
      for (final s in _planRows(results[1]['farms'])) {
        sections.putIfAbsent(
          s['farmId'].toString(),
          () => {'id': s['farmId'], 'name': s['farmName'], 'role': s['role']},
        );
      }
      final previews = <String, _PlanData>{};
      final ids = sections.keys.toList();
      for (var i = 0; i < ids.length; i += 4) {
        await Future.wait(
          ids.skip(i).take(4).map((id) async {
            try {
              final p = await Future.wait([
                for (final part in ['dashboard', 'alerts', 'tasks'])
                  controller.authApi.planningRequest(
                    'GET',
                    _planPath(id, part),
                  ),
              ]);
              previews[id] = {
                'dashboard': p[0],
                'alerts': p[1]['alerts'],
                'tasks': p[2],
              };
            } catch (_) {
              previews[id] = {'unavailable': true};
            }
          }),
        );
      }
      return {
        'site': results[0]['site'],
        'sections': sections.values.toList(),
        'previews': previews,
      };
    },
    builder: (data, reload) {
      final site = _planMap(data['site']);
      final sections = _planRows(data['sections']);
      final previews = _planMap(data['previews']);
      final todayTasks = <_PlanData>[];
      final alerts = <_PlanData>[];
      for (final s in sections) {
        final p = _planMap(previews[s['id']]);
        final t = _planMap(p['tasks']);
        for (final row in _planRows(t['tasks'])) {
          if (row['status'] == 'OPEN' &&
              _planText(row['dueOn']).compareTo(_planText(t['todayKey'])) <=
                  0) {
            todayTasks.add({...row, 'section': s['name']});
          }
        }
        for (final a in _planRows(p['alerts'])) {
          alerts.add({...a, 'section': s['name']});
        }
      }
      return [
        Text(
          _planText(site['name'], tr('আমার খামার', 'My farm')),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          _planText(
            site['locationLabel'],
            tr(
              'খামারের বিভাগ ও আজকের কাজ দেখুন।',
              'View sections and today’s work.',
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (site.isEmpty)
          FilledButton.icon(
            onPressed: () => _editSite(context, controller, site, reload),
            icon: const Icon(Icons.add),
            label: Text(tr('খামার তৈরি করুন', 'Create farm')),
          ),
        if (site.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _addSection(context, controller, reload),
                icon: const Icon(Icons.add),
                label: Text(tr('বিভাগ যোগ', 'Add section')),
              ),
              OutlinedButton(
                onPressed: () => _editSite(context, controller, site, reload),
                child: Text(tr('খামার সম্পাদনা', 'Edit farm')),
              ),
            ],
          ),
        ],
        if (sections.isNotEmpty) ...[
          _planHeading(
            context,
            tr('আজকের কাজ ও সতর্কতা', 'Today’s work and alerts'),
          ),
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final a in alerts.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text(_planText(a['textBn'])),
                    subtitle: Text(_planText(a['section'])),
                  ),
                for (final t in todayTasks.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.task_alt),
                    title: Text(_planText(t['title'])),
                    subtitle: Text(_planText(t['section'])),
                  ),
                if (todayTasks.isEmpty &&
                    alerts.isEmpty &&
                    !previews.values.any(
                      (p) => _planMap(p)['unavailable'] == true,
                    ))
                  Text(
                    tr(
                      'আজকের কোনো খোলা কাজ বা সতর্কতা নেই।',
                      'No open tasks or alerts for today.',
                    ),
                  ),
                if (previews.values.any(
                  (p) => _planMap(p)['unavailable'] == true,
                ))
                  Text(
                    tr(
                      'কিছু বিভাগের তথ্য আনা যায়নি। আবার চেষ্টা করুন।',
                      'Some sections are unavailable. Please retry.',
                    ),
                  ),
              ],
            ),
          ),
        ],
        _planHeading(context, tr('খামারের বিভাগ', 'Farm sections')),
        if (sections.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => FarmAllCareScheduleScreen(
                  controller: controller,
                  sections: sections,
                ),
              ),
            ),
            icon: const Icon(Icons.event_note_outlined),
            label: Text(
              tr('সব বিভাগের পরিচর্যা সূচি', 'All section care schedules'),
            ),
          ),
        if (sections.isEmpty)
          _DashboardPanel(
            child: Text(tr('প্রথম বিভাগ যোগ করুন।', 'Add the first section.')),
          ),
        for (final section in sections) ...[
          _DashboardPanel(
            child: _DashboardAction(
              icon: Icons.agriculture_outlined,
              title: _planText(section['name'], tr('বিভাগ', 'Section')),
              subtitle: _planRole(controller, section['role']),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => FarmSectionScreen(
                      controller: controller,
                      farmId: section['id'].toString(),
                      name: _planText(section['name']),
                    ),
                  ),
                );
                reload();
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    RegistryScreen(controller: controller, farms: false),
              ),
            );
            reload();
          },
          icon: const Icon(Icons.pets_outlined),
          label: Text(tr('সব প্রাণী', 'All animals')),
        ),
      ];
    },
  );
}

Future<void> _editSite(
  BuildContext context,
  AppController c,
  _PlanData site,
  VoidCallback reload,
) async {
  String tr(String bn, String en) => _planCopy(c, bn, en);
  final address = _planMap(site['address']);
  final form = await _planForm(context, c, tr('খামারের তথ্য', 'Farm details'), [
    _PlanField(
      'name',
      tr('খামারের নাম', 'Farm name'),
      initial: _planText(site['name']),
      required: true,
    ),
    if (address['unionId'] != null)
      _PlanField(
        'unionChange',
        tr('অবস্থান', 'Location'),
        initial: 'keep',
        required: true,
        options: {
          'keep': tr('বর্তমান ইউনিয়ন রাখুন', 'Keep current union'),
          'change': tr('ইউনিয়ন বদলান', 'Change union'),
        },
      ),
    _PlanField(
      'village',
      tr('গ্রাম (ঐচ্ছিক)', 'Village (optional)'),
      initial: _planText(address['villageName']),
    ),
    _PlanField(
      'line',
      tr('ঠিকানা (ঐচ্ছিক)', 'Address (optional)'),
      initial: _planText(address['line1']),
    ),
  ]);
  if (form == null || !context.mounted) return;
  String? unionId = address['unionId'] as String?;
  String? unionLabel = site['locationLabel'] as String?;
  final changeUnion = unionId == null || form['unionChange'] == 'change';
  if (changeUnion) {
    final query = await showDialog<String>(
      context: context,
      builder: (_) => _LocationSearchDialog(language: c.language),
    );
    if (query == null || !context.mounted) return;
    try {
      final result = await c.authApi.registryGet(
        '/locations/search?q=${Uri.encodeQueryComponent(query)}&level=UNION',
      );
      final rows = _planRows(result['items']);
      if (!context.mounted) return;
      final selected = await showDialog<_PlanData>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(tr('ইউনিয়ন নির্বাচন', 'Select union')),
          children: [
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  tr('কোনো ইউনিয়ন পাওয়া যায়নি।', 'No unions found.'),
                ),
              ),
            for (final row in rows)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, row),
                child: Text(_registryLabel(row, c.language)),
              ),
          ],
        ),
      );
      if (selected == null || !context.mounted) return;
      unionId = selected['id'] as String?;
      unionLabel = _registryLabel(selected, c.language);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('ইউনিয়ন খোঁজা যায়নি।', 'Could not search unions.'),
            ),
          ),
        );
      }
      return;
    }
  }
  if (unionId == null || !context.mounted) return;
  await _planAction(context, c, reload, () async {
    await c.authApi.planningRequest(
      'PUT',
      '/site',
      body: {
        'name': form['name'],
        'unionId': unionId,
        'locationLabel': unionLabel,
        if (changeUnion) ...{
          'divisionId': null,
          'districtId': null,
          'upazilaId': null,
          'villageId': null,
        },
        'villageName': form['village']!.isEmpty ? null : form['village'],
        'line1': form['line']!.isEmpty ? null : form['line'],
      },
    );
  });
}

Future<void> _addSection(
  BuildContext context,
  AppController c,
  VoidCallback reload,
) async {
  String tr(String bn, String en) => _planCopy(c, bn, en);
  try {
    final catalog = _planRows(
      (await c.authApi.registryGet('/farm-types'))['types'],
    );
    if (!context.mounted) return;
    final type = await _planForm(context, c, tr('বিভাগ যোগ', 'Add section'), [
      _PlanField(
        'type',
        tr('বিভাগের ধরন', 'Section type'),
        required: true,
        options: {
          for (final t in catalog)
            t['code'].toString(): _registryLabel(t, c.language),
        },
      ),
    ]);
    if (type == null || !context.mounted) return;
    final selected = catalog.firstWhere((t) => t['code'] == type['type']);
    final subs = _planRows(selected['subTypes']);
    String? sub;
    if (subs.isNotEmpty) {
      final form = await _planForm(
        context,
        c,
        tr('উপবিভাগ নির্বাচন', 'Select subtype'),
        [
          _PlanField(
            'sub',
            tr('উপবিভাগ', 'Subtype'),
            required: true,
            options: {
              for (final s in subs)
                s['code'].toString(): _registryLabel(s, c.language),
            },
          ),
        ],
      );
      if (form == null || !context.mounted) return;
      sub = form['sub'];
    }
    await _planAction(context, c, reload, () async {
      await c.authApi.planningRequest(
        'POST',
        '/site/sections',
        body: {'type': type['type'], 'subType': ?sub},
      );
    });
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('বিভাগের তালিকা আনা যায়নি।', 'Could not load section types.'),
          ),
        ),
      );
    }
  }
}
