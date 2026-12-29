part of '../../main.dart';

// ---------------------------------------------------------------------- sheds

class FarmShedsPage extends StatelessWidget {
  const FarmShedsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('শেড ও বরাদ্দ', 'Sheds & allocation'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'sheds'),
          isEmpty: (d) => FarmJson.rows(d, 'sheds').isEmpty,
          empty: FarmEmpty(
            title: copy('কোনো শেড নেই', 'No sheds yet'),
            body: copy(
              'শেড যোগ করলে প্রাণী ভাগ করে রাখা যাবে।',
              'Add a shed to split animals into groups.',
            ),
            icon: Icons.home_work_outlined,
            action: copy('শেড যোগ', 'Add a shed'),
            onAction: () => _farmAddShed(context, scope),
          ),
          builder: (data, reload) {
            final rows = FarmJson.rows(data, 'sheds');
            String subtitleOf(Map<String, dynamic> raw) {
              final animals = FarmJson.integer(raw['animalCount']) ?? 0;
              final capacity = FarmJson.integer(raw['capacityHead']);
              return [
                copy('${copy.digits('$animals')}টি প্রাণী', '$animals animals'),
                if (capacity != null)
                  copy(
                    'ধারণক্ষমতা ${copy.digits('$capacity')}',
                    'Capacity $capacity',
                  ),
              ].join(' · ');
            }

            bool fullOf(Map<String, dynamic> raw) {
              final capacity = FarmJson.integer(raw['capacityHead']);
              if (capacity == null || capacity <= 0) return false;
              return (FarmJson.integer(raw['animalCount']) ?? 0) >= capacity;
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmCard(
                      onTap: () => _farmAssignShed(context, scope, raw, reload),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  FarmJson.text(raw['name']),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: FarmPalette.ink,
                                  ),
                                ),
                              ),
                              if (fullOf(raw))
                                FarmChip(
                                  icon: Icons.block,
                                  label: copy('পূর্ণ', 'Full'),
                                  tone: FarmTone.error,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleOf(raw),
                            style: const TextStyle(
                              fontSize: 14,
                              color: FarmPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                FarmNotice(
                  copy(
                    'প্রাণী এক শেড থেকে অন্য শেডে সরালে ইতিহাসে থাকে।',
                    'Moving an animal between sheds is kept in its history.',
                  ),
                  icon: Icons.info_outline,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('শেড যোগ', 'Add a shed'),
                  icon: Icons.add,
                  kind: FarmButtonKind.outline,
                  onPressed: () => _farmAddShed(context, scope),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

Future<void> _farmAddShed(BuildContext context, FarmScope scope) async {
  final copy = scope.copy;
  final name = TextEditingController();
  final capacity = TextEditingController();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('শেড যোগ', 'Add a shed'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              const SizedBox(height: 12),
              FarmField(label: copy('নাম', 'Name'), controller: name),
              FarmField(
                label: copy('ধারণক্ষমতা', 'Capacity'),
                controller: capacity,
                keyboard: TextInputType.number,
              ),
              FarmButton(
                label: copy('সংরক্ষণ', 'Save'),
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  final head = int.tryParse(capacity.text.trim());
                  try {
                    await scope.api.post(scope.farmId, 'sheds', {
                      'name': name.text.trim(),
                      'capacityHead': ?head,
                    });
                    if (sheetContext.mounted)
                      Navigator.of(sheetContext).pop(true);
                  } catch (_) {
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            copy('সংরক্ষণ ব্যর্থ', 'Could not save'),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
  name.dispose();
  capacity.dispose();
  if (saved == true && context.mounted) {
    Navigator.of(context).maybePop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FarmPageHost(scope: scope, page: FarmPage.sheds),
      ),
    );
  }
}

Future<void> _farmAssignShed(
  BuildContext context,
  FarmScope scope,
  Map<String, dynamic> shed,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final animals = TextEditingController();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                FarmJson.text(shed['name'], copy('শেড', 'Shed')),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              const SizedBox(height: 12),
              FarmField(
                label: copy(
                  'প্রাণীর ট্যাগ (কমা দিয়ে আলাদা করুন)',
                  'Animal tags (comma separated)',
                ),
                controller: animals,
                maxLines: 2,
              ),
              FarmButton(
                label: copy('বরাদ্দ করুন', 'Assign'),
                onPressed: () async {
                  final tags = animals.text
                      .split(',')
                      .map((v) => v.trim().toLowerCase())
                      .where((v) => v.isNotEmpty)
                      .toSet();
                  if (tags.isEmpty) return;
                  try {
                    final herd = await scope.api.farm(scope.farmId, 'animals');
                    final ids = FarmJson.rows(herd, 'animals')
                        .where(
                          (a) => tags.contains(
                            FarmJson.text(a['tagNumber'] ?? a['name'])
                                .toLowerCase(),
                          ),
                        )
                        .map((a) => FarmJson.text(a['id']))
                        .where((v) => v.isNotEmpty)
                        .toList();
                    if (ids.isEmpty) {
                      if (sheetContext.mounted) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              copy(
                                'এই ট্যাগে কোনো প্রাণী পাওয়া যায়নি।',
                                'No animal carries that tag.',
                              ),
                            ),
                          ),
                        );
                      }
                      return;
                    }
                    await scope.api.post(scope.farmId, 'sheds/assign', {
                      'shedId': FarmJson.text(shed['id']),
                      'animalIds': ids,
                    });
                    if (sheetContext.mounted)
                      Navigator.of(sheetContext).pop(true);
                  } catch (_) {
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            copy('বরাদ্দ ব্যর্থ', 'Could not assign'),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
  animals.dispose();
  if (saved == true) onSaved();
}

// ---------------------------------------------------------------------- tasks

class FarmTasksPage extends StatefulWidget {
  const FarmTasksPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmTasksPage> createState() => _FarmTasksPageState();
}

class _FarmTasksPageState extends State<FarmTasksPage> {
  int filter = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('কাজের তালিকা', 'Task list'),
      subtitle: scope.section == null
          ? copy('সব বিভাগ', 'All sections')
          : scope.section!.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      actions: [
        IconButton(
          onPressed: () => _farmAddTask(context, scope),
          tooltip: copy('কাজ দিন', 'Assign a task'),
          icon: const Icon(Icons.add, color: FarmPalette.primary),
        ),
      ],
      children: [
        FarmFilters(
          values: [
            copy('আজ', 'Today'),
            copy('সবার', 'Everyone'),
            copy('শেষ', 'Done'),
            copy('দেরি', 'Late'),
          ],
          index: filter,
          icons: const [
            Icons.today_outlined,
            Icons.groups_outlined,
            Icons.check_circle_outline,
            Icons.error_outline,
          ],
          onChanged: (v) => setState(() => filter = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'tasks'),
          isEmpty: (d) => FarmJson.rows(d, 'tasks').isEmpty,
          empty: FarmEmpty(
            title: copy('কোনো কাজ নেই', 'No tasks'),
            body: copy(
              'কাজ দিলে কর্মীর তালিকায় দেখা যাবে।',
              'Assigned tasks appear on the worker’s list.',
            ),
            icon: Icons.task_alt,
            action: copy('কাজ দিন', 'Assign a task'),
            onAction: () => _farmAddTask(context, scope),
          ),
          builder: (data, reload) {
            final all = FarmJson.rows(data, 'tasks');
            final today = FarmJson.text(data['todayKey']);
            final rows = all.where((t) {
              final status = FarmJson.text(t['status'], 'OPEN');
              switch (filter) {
                case 0:
                  return status == 'OPEN' &&
                      FarmJson.text(t['dueOn']).compareTo(today) <= 0;
                case 2:
                  return status == 'DONE';
                case 3:
                  return status == 'OPEN' &&
                      FarmJson.text(t['dueOn']).compareTo(today) < 0;
                default:
                  return true;
              }
            }).toList();
            return Column(
              children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _FarmTaskRow(
                      scope: scope,
                      raw: raw,
                      today: today,
                      onChanged: reload,
                    ),
                  ),
                if (rows.isEmpty)
                  FarmEmpty(
                    title: copy('এই তালিকায় কিছু নেই', 'Nothing in this list'),
                    icon: Icons.filter_alt_off_outlined,
                  ),
                FarmNotice(
                  copy(
                    'কাজ যিনি করেন তিনি “করেছি” চাপেন। মালিক ও ম্যানেজার কাজ দিতে পারেন।',
                    'The person doing the task marks it done; owners and managers assign them.',
                  ),
                  icon: Icons.info_outline,
                  tone: FarmTone.neutral,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmTaskRow extends StatelessWidget {
  const _FarmTaskRow({
    required this.scope,
    required this.raw,
    required this.today,
    required this.onChanged,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final String today;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final status = FarmJson.text(raw['status'], 'OPEN');
    final due = FarmJson.text(raw['dueOn']);
    final late = status == 'OPEN' && due.compareTo(today) < 0;
    final done = status == 'DONE';
    return FarmRow(
      leading: FarmIconTile(
        icon: done
            ? Icons.check_circle_outline
            : late
            ? Icons.error_outline
            : Icons.schedule,
        tone: done
            ? FarmTone.primary
            : late
            ? FarmTone.error
            : FarmTone.warn,
      ),
      title: FarmJson.text(raw['title']),
      subtitle: [
        FarmJson.text(raw['assignedToName']),
        FarmJson.text(raw['detail']),
        FarmJson.text(raw['dueOn']),
      ].where((v) => v.isNotEmpty).join(' · '),
      trailing: done
          ? FarmChip(
              icon: Icons.check,
              label: copy('হয়েছে', 'Done'),
              tone: FarmTone.primary,
            )
          : TextButton(
              onPressed: () async {
                try {
                  await scope.api.post(
                    scope.farmId,
                    'tasks/${FarmJson.text(raw['id'])}/done',
                    {},
                  );
                  onChanged();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(copy('সংরক্ষণ ব্যর্থ', 'Could not save')),
                      ),
                    );
                  }
                }
              },
              child: Text(copy('করেছি', 'Done')),
            ),
    );
  }
}

Future<void> _farmAddTask(BuildContext context, FarmScope scope) async {
  final copy = scope.copy;
  final title = TextEditingController();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('কাজ দিন', 'Assign a task'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: FarmPalette.ink,
                ),
              ),
              const SizedBox(height: 12),
              FarmField(label: copy('কাজ', 'Task'), controller: title),
              FarmButton(
                label: copy('দিন', 'Assign'),
                onPressed: () async {
                  if (title.text.trim().isEmpty) return;
                  try {
                    await scope.api.post(scope.farmId, 'tasks', {
                      'title': title.text.trim(),
                      'dueOn': _planToday(),
                    });
                    if (sheetContext.mounted)
                      Navigator.of(sheetContext).pop(true);
                  } catch (_) {
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            copy('সংরক্ষণ ব্যর্থ', 'Could not save'),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
  title.dispose();
  if (saved == true && context.mounted) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => FarmPageHost(scope: scope, page: FarmPage.tasks),
      ),
    );
  }
}

// ------------------------------------------------------------------- day close

class FarmDayClosePage extends StatelessWidget {
  const FarmDayClosePage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('দিন সমাপ্তি', 'Close the day'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final results = await Future.wait([
              scope.api.farm(scope.farmId, 'day-close'),
              scope.api.farm(scope.farmId, 'dashboard'),
            ]);
            return {'closes': results[0]['closes'], 'today': results[1]};
          },
          builder: (data, reload) {
            final closes = FarmJson.rows(data, 'closes');
            final today = _planToday();
            final closed = closes.any((c) => FarmJson.text(c['day']) == today);
            final dashboard = FarmJson.map(data['today']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              copy.digits(today),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: FarmPalette.ink,
                              ),
                            ),
                          ),
                          FarmChip(
                            icon: closed
                                ? Icons.lock_outline
                                : Icons.lock_open_outlined,
                            label: closed
                                ? copy('সমাপ্ত', 'Closed')
                                : copy('খোলা', 'Open'),
                            tone: closed ? FarmTone.neutral : FarmTone.warn,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        closed
                            ? copy(
                                'আজকের সংখ্যা স্থির হয়ে গেছে।',
                                'Today’s numbers are frozen.',
                              )
                            : copy(
                                'দিন সমাপ্ত করলে আজকের সংখ্যা স্থির হয়ে যায়।',
                                'Closing the day freezes today’s numbers.',
                              ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FarmSectionHead(title: copy('আজকের সারাংশ', 'Today’s summary')),
                FarmCard(
                  child: Column(
                    children: [
                      FarmKeyValue(
                        label: copy('আজকের দুধ (লিটার)', 'Milk today (L)'),
                        value: _farmValue(copy, dashboard['milkTodayL']),
                      ),
                      FarmKeyValue(
                        label: copy('খোলা কাজ', 'Open tasks'),
                        value: _farmValue(copy, dashboard['openTasks']),
                      ),
                      FarmKeyValue(
                        label: copy('দেরি হওয়া কাজ', 'Overdue tasks'),
                        value: _farmValue(copy, dashboard['overdueTasks']),
                      ),
                      FarmKeyValue(
                        label: copy('অপেক্ষমাণ আবেদন', 'Pending requests'),
                        value: _farmValue(copy, dashboard['pendingRequests']),
                      ),
                    ],
                  ),
                ),
                if (!closed) ...[
                  const SizedBox(height: 12),
                  FarmNotice(
                    copy(
                      'এখনো সমাপ্ত হয়নি — সার্ভার আজকের দিন খোলা রাখছে।',
                      'Not closed yet — the server still has today open.',
                    ),
                    icon: Icons.lock_open_outlined,
                    tone: FarmTone.warn,
                  ),
                ],
                const SizedBox(height: 12),
                FarmSectionHead(
                  title: copy('সমাপ্ত দিনের তালিকা', 'Closed days'),
                ),
                if (closes.isEmpty)
                  FarmEmpty(
                    title: copy(
                      'কোনো দিন এখনো সমাপ্ত হয়নি',
                      'No day closed yet',
                    ),
                    body: copy(
                      'দিন সমাপ্ত করলে সার্ভারের হিসাব এখানে জমা থাকবে।',
                      'A closed day keeps the server’s own figures here.',
                    ),
                    icon: Icons.event_available_outlined,
                  )
                else
                  for (final raw in closes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _farmDayCloseRow(copy, raw),
                    ),
                const SizedBox(height: 8),
                FarmNotice(
                  copy(
                    'দিন সমাপ্ত করলে আজকের তথ্য আর বদলানো যায় না। ভুল হলে “সংশোধন” আবেদন করতে হবে।',
                    'Closing the day locks today’s figures; corrections need a request.',
                  ),
                  icon: Icons.lock_outline,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: closed
                      ? copy('দিন সমাপ্ত হয়েছে', 'Day closed')
                      : copy('দিন সমাপ্ত করুন', 'Close the day'),
                  icon: Icons.event_available_outlined,
                  onPressed: closed
                      ? null
                      : () async {
                          try {
                            await scope.api.post(scope.farmId, 'day-close', {
                              'day': _planToday(),
                            });
                            reload();
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    copy(
                                      'সমাপ্ত করা যায়নি',
                                      'Could not close',
                                    ),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

Widget _farmDayCloseRow(FarmCopy copy, Map<String, dynamic> raw) {
  final summary = FarmJson.map(raw['summary']);
  final milk = FarmJson.number(summary['milkTotalL']);
  final income = FarmJson.number(summary['incomeTk']);
  final expense = FarmJson.number(summary['expenseTk']);
  final note = FarmJson.optional(raw['note']);
  final parts = [
    if (milk != null)
      copy(
        'দুধ ${copy.digits(_farmNum(milk))} লিটার',
        'Milk ${_farmNum(milk)} L',
      ),
    if (income != null)
      copy(
        'আয় ৳${copy.digits(_farmNum(income))}',
        'Income ৳${_farmNum(income)}',
      ),
    if (expense != null)
      copy(
        'খরচ ৳${copy.digits(_farmNum(expense))}',
        'Cost ৳${_farmNum(expense)}',
      ),
    ?note,
  ];
  return FarmRow(
    leading: const FarmIconTile(
      icon: Icons.lock_outline,
      tone: FarmTone.neutral,
    ),
    title: copy.digits(FarmJson.text(raw['day'], '—')),
    subtitle: parts.isEmpty ? null : parts.join(' · '),
  );
}

/// Server numbers arrive as bare doubles; the app only swaps the digit glyphs
/// and never adds a unit the server did not send.
String _farmNum(double value) =>
    value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(2);

/// A number the server may omit, or a dash that says it did not.
String _farmValue(FarmCopy copy, Object? raw) {
  final number = FarmJson.number(raw);
  return number == null ? '—' : copy.digits(_farmNum(number));
}

/// `IncomeSource` / `ExpenseCategory` codes from the finance contract.
String _farmIncomeLabel(String code, FarmCopy copy) => switch (code) {
  'MILK_SALES' => copy('দুধ বিক্রি', 'Milk sales'),
  'ANIMAL_SALES' => copy('প্রাণী বিক্রি', 'Animal sales'),
  'SUBSIDY' => copy('ভর্তুকি', 'Subsidy'),
  'SERVICE' => copy('সেবা', 'Service'),
  'OTHER' => copy('অন্যান্য', 'Other'),
  _ => code,
};

String _farmExpenseLabel(String code, FarmCopy copy) => switch (code) {
  'FEED' => copy('খাদ্য', 'Feed'),
  'MEDICINE' => copy('ওষুধ', 'Medicine'),
  'LABOR' => copy('শ্রমিক', 'Labor'),
  'EQUIPMENT' => copy('সরঞ্জাম', 'Equipment'),
  'TRANSPORT' => copy('পরিবহন', 'Transport'),
  'OTHER' => copy('অন্যান্য', 'Other'),
  _ => code,
};

// ---------------------------------------------------------------- section milk

class FarmSectionMilkPage extends StatefulWidget {
  const FarmSectionMilkPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmSectionMilkPage> createState() => _FarmSectionMilkPageState();
}

/// Milk of the day, one animal at a time. Morning and evening are separate
/// sessions; each animal has its own save button, and a saved row is locked so
/// a second tap cannot write the same milk twice.
class _FarmSectionMilkPageState extends State<FarmSectionMilkPage> {
  int slot = 0;
  String query = '';
  int shown = 40;
  final entries = <String, TextEditingController>{};
  final saved = <String, String>{};
  final busy = <String>{};
  final failed = <String>{};

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;
  String get session => slot == 0 ? 'MORNING' : 'EVENING';
  String _key(String id) => '$id|$session';

  @override
  void dispose() {
    for (final c in entries.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _field(String id) =>
      entries.putIfAbsent(_key(id), TextEditingController.new);

  Future<bool> _save(String id) async {
    final litres = _feedNumber(_field(id).text) ?? 0;
    if (litres <= 0 || saved.containsKey(_key(id))) return false;
    final key = _key(id);
    setState(() {
      busy.add(key);
      failed.remove(key);
    });
    try {
      await scope.api.route('POST', '/milk', {
        'animalId': id,
        'quantityLiters': litres,
        'session': session,
        'recordedDate': _planToday(),
      });
      if (mounted) setState(() => saved[key] = _field(id).text.trim());
      return true;
    } catch (_) {
      if (mounted) setState(() => failed.add(key));
      return false;
    } finally {
      if (mounted) setState(() => busy.remove(key));
    }
  }

  Future<void> _saveAll(List<String> ids) async {
    var done = 0;
    for (final id in ids) {
      if (await _save(id)) done++;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          done == 0
              ? copy('কিছু সংরক্ষণ হয়নি', 'Nothing was saved')
              : copy(
                  '${copy.digits('$done')}টি প্রাণীর দুধ সংরক্ষণ হয়েছে',
                  'Saved milk of $done animals',
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FarmScaffold(
    copy: copy,
    title: copy('দুধ লিখুন', 'Record milk'),
    subtitle: scope.section?.name(scope.controller.language),
    onBack: () => Navigator.of(context).pop(),
    children: [
      FarmFilters(
        values: [copy('সকাল', 'Morning'), copy('বিকাল', 'Evening')],
        index: slot,
        icons: const [Icons.wb_twilight, Icons.nights_stay_outlined],
        onChanged: (v) => setState(() => slot = v),
      ),
      const SizedBox(height: 10),
      TextField(
        onChanged: (v) => setState(() {
          query = v;
          shown = 40;
        }),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: copy('নাম বা কানের ট্যাগ নম্বর', 'Name or ear tag'),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: FarmPalette.border),
          ),
        ),
      ),
      const SizedBox(height: 10),
      FarmAsync<Map<String, dynamic>>(
        copy: copy,
        load: () => scope.api.farm(scope.farmId, 'animals'),
        isEmpty: (d) => FarmJson.rows(d, 'animals').isEmpty,
        empty: FarmEmpty(
          title: copy('দুধ দেওয়া প্রাণী নেই', 'No milking animals'),
          body: copy(
            'দুগ্ধবতী প্রাণী যোগ করলে এখানে তালিকা আসবে।',
            'Add a milking animal to see the list here.',
          ),
          icon: Icons.water_drop_outlined,
        ),
        builder: (data, reload) {
          final all = FarmJson.rows(
            data,
            'animals',
          ).where((a) => FarmJson.text(a['stage']) == 'DAIRY_MILKING').toList();
          if (all.isEmpty) {
            return FarmEmpty(
              title: copy('দুগ্ধবতী প্রাণী নেই', 'No milking animals'),
              icon: Icons.water_drop_outlined,
            );
          }
          final needle = query.trim().toLowerCase();
          final rows = needle.isEmpty
              ? all
              : all.where((a) {
                  final animal = FarmAnimalRow(a);
                  return animal.name.toLowerCase().contains(needle) ||
                      (animal.tag ?? '').toLowerCase().contains(needle);
                }).toList();
          final pending = [
            for (final a in all)
              if (!saved.containsKey(_key(FarmAnimalRow(a).id)) &&
                  (_feedNumber(_field(FarmAnimalRow(a).id).text) ?? 0) > 0)
                FarmAnimalRow(a).id,
          ];
          final done = all
              .where((a) => saved.containsKey(_key(FarmAnimalRow(a).id)))
              .length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  copy(
                    '${slot == 0 ? 'সকালের' : 'বিকালের'} দুধ · ${copy.digits('$done')}/${copy.digits('${all.length}')}টি সংরক্ষিত',
                    '${slot == 0 ? 'Morning' : 'Evening'} milk · $done/${all.length} saved',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.muted,
                  ),
                ),
              ),
              if (rows.isEmpty)
                FarmEmpty(
                  title: copy('মিলছে না', 'Nothing matches'),
                  icon: Icons.search_off,
                ),
              for (final raw in rows.take(shown))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _row(raw),
                ),
              if (rows.length > shown)
                FarmButton(
                  label: copy(
                    'আরও দেখান (${copy.digits('${rows.length - shown}')}টি বাকি)',
                    'Show more (${rows.length - shown} left)',
                  ),
                  kind: FarmButtonKind.outline,
                  onPressed: () => setState(() => shown += 40),
                ),
              const SizedBox(height: 8),
              FarmButton(
                label: pending.isEmpty
                    ? copy(
                        'লিখে প্রতিটির পাশে সংরক্ষণ চাপুন',
                        'Enter litres, then save each row',
                      )
                    : copy(
                        'লেখা ${copy.digits('${pending.length}')}টি একসাথে সংরক্ষণ করুন',
                        'Save the ${pending.length} filled rows',
                      ),
                icon: Icons.save_outlined,
                onPressed: pending.isEmpty ? null : () => _saveAll(pending),
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _row(Map<String, dynamic> raw) {
    final animal = FarmAnimalRow(raw);
    final key = _key(animal.id);
    final isSaved = saved.containsKey(key);
    final isBusy = busy.contains(key);
    return FarmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: isSaved ? FarmPalette.primary : FarmPalette.border,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  animal.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
                Text(
                  isSaved
                      ? copy(
                          'সংরক্ষিত · ${copy.digits(saved[key] ?? '')} লিটার',
                          'Saved · ${saved[key]} L',
                        )
                      : failed.contains(key)
                      ? copy(
                          'সংরক্ষণ হয়নি, আবার চেষ্টা করুন',
                          'Not saved, try again',
                        )
                      : (animal.tag ?? ''),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isSaved
                        ? FarmPalette.primary
                        : failed.contains(key)
                        ? FarmPalette.errorInk
                        : FarmPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          if (isSaved)
            const Icon(Icons.check_circle, color: FarmPalette.primary)
          else ...[
            SizedBox(
              width: 84,
              child: TextField(
                controller: _field(animal.id),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.right,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: copy('লিটার', 'litres'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: FilledButton(
                onPressed:
                    isBusy || (_feedNumber(_field(animal.id).text) ?? 0) <= 0
                    ? null
                    : () => _save(animal.id),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: isBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(copy('সংরক্ষণ', 'Save')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- payroll

class FarmPayrollPage extends StatelessWidget {
  const FarmPayrollPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('বেতন ও হাজিরা', 'Salary & attendance'),
      subtitle: copy('মালিক ও ব্যবস্থাপক', 'Owner & manager'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.farm(scope.farmId, 'payroll'),
          isEmpty: (d) => FarmJson.rows(d, 'lines').isEmpty,
          empty: FarmEmpty(
            title: copy('বেতনের কোনো সদস্য নেই', 'Nobody on payroll'),
            body: copy(
              'ম্যানেজার ও কর্মী যোগ করলে বেতন এখানে দেখা যাবে।',
              'Add managers and workers to track salary here.',
            ),
            icon: Icons.groups_outlined,
            action: copy('সদস্য যোগ', 'Add a member'),
            onAction: () => FarmNav.open(context, scope, FarmPage.members),
          ),
          builder: (data, reload) {
            final rows = FarmJson.rows(data, 'lines');
            final month = FarmJson.text(data['month']);
            String lineOf(Map<String, dynamic> raw) {
              final present = FarmJson.integer(raw['present']) ?? 0;
              final absent = FarmJson.integer(raw['absent']) ?? 0;
              final payable = FarmJson.number(raw['payableTk']);
              return [
                _farmRoleLabel(FarmJson.text(raw['role'], 'WORKER'), copy),
                copy(
                  'উপস্থিত ${copy.digits('$present')} · অনুপস্থিত ${copy.digits('$absent')}',
                  'Present $present · absent $absent',
                ),
                if (payable != null)
                  copy(
                    'প্রাপ্য ৳${copy.digits(_farmNum(payable))}',
                    'Payable ৳${_farmNum(payable)}',
                  ),
              ].join(' · ');
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy(
                          'এ মাসের বাকি বেতন',
                          'Salary still due this month',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      Text(
                        _farmTk(copy, data['totalDueTk']),
                        style: const TextStyle(
                          fontSize: 26,
                          height: 34 / 26,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      if (month.isNotEmpty)
                        Text(
                          copy.digits(month),
                          style: const TextStyle(
                            fontSize: 12,
                            color: FarmPalette.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FarmRow(
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: FarmPalette.light,
                        child: Text(
                          _farmInitial(FarmJson.text(raw['name'])),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: FarmPalette.primary,
                          ),
                        ),
                      ),
                      title: FarmJson.text(raw['name']),
                      subtitle: lineOf(raw),
                      trailing: FarmChip(
                        icon: FarmJson.number(raw['paidTk']) != null
                            ? Icons.check_circle_outline
                            : Icons.schedule,
                        label: FarmJson.number(raw['paidTk']) != null
                            ? copy('দেওয়া হয়েছে', 'Paid')
                            : copy('বাকি', 'Pending'),
                        tone: FarmJson.number(raw['paidTk']) != null
                            ? FarmTone.primary
                            : FarmTone.warn,
                      ),
                    ),
                  ),
                FarmNotice(
                  copy(
                    'বেতন দেওয়া হলে আয়-ব্যয় খাতায় নিজে যাবে। অ্যাপ টাকা পাঠায় না, শুধু হিসাব রাখে।',
                    'A paid salary posts to the ledger automatically. The app never moves money.',
                  ),
                  icon: Icons.info_outline,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('হাজিরা নিন', 'Take attendance'),
                  icon: Icons.fact_check_outlined,
                  kind: FarmButtonKind.outline,
                  onPressed: () => _farmAttendance(context, scope, reload),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

Future<void> _farmAttendance(
  BuildContext context,
  FarmScope scope,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: FarmAsync<Map<String, dynamic>>(
            copy: copy,
            load: () => scope.api.farm(scope.farmId, 'payroll'),
            builder: (data, reload) {
              final rows = FarmJson.rows(data, 'lines');
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy('আজকের হাজিরা', 'Today’s attendance'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: FarmPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    Text(
                      copy(
                        'সার্ভার কোনো বেতনভুক্ত সদস্য পাঠায়নি।',
                        'The server sent no salaried member.',
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        color: FarmPalette.muted,
                      ),
                    ),
                  for (final raw in rows)
                    FarmRow(
                      leading: const FarmIconTile(
                        icon: Icons.person_outline,
                        tone: FarmTone.neutral,
                      ),
                      title: FarmJson.text(raw['name']),
                      subtitle: switch (FarmJson.text(raw['todayMark'])) {
                        'PRESENT' => copy('আজ হাজির', 'Present today'),
                        'ABSENT' => copy('আজ অনুপস্থিত', 'Absent today'),
                        'LEAVE' => copy('আজ ছুটিতে', 'On leave today'),
                        'HALF' => copy('আজ আধা দিন', 'Half day today'),
                        _ => copy(
                          'আজো হাজিরা নেওয়া হয়নি',
                          'No mark yet today',
                        ),
                      },
                      trailing: TextButton(
                        onPressed: () async {
                          try {
                            await scope.api.post(
                              scope.farmId,
                              'payroll/${FarmJson.text(raw['memberId'])}/attendance',
                              {'day': _planToday(), 'status': 'PRESENT'},
                            );
                            reload();
                          } catch (_) {
                            if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    copy('সংরক্ষণ ব্যর্থ', 'Could not save'),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: Text(copy('হাজির', 'Present')),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FarmButton(
                    label: copy('সম্পন্ন', 'Done'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop(true);
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  if (saved == true) onSaved();
}

// -------------------------------------------------------------------- reports

class FarmReportsPage extends StatelessWidget {
  const FarmReportsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('রিপোর্ট', 'Reports'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () => scope.api.route('GET', '/finance/reports'),
          builder: (data, reload) {
            final report = FarmJson.map(data['reports']);
            if (report.isEmpty) {
              return FarmEmpty(
                title: copy('রিপোর্ট আসেনি', 'No report arrived'),
                body: copy(
                  'সার্ভার এই অনুরোধে কোনো রিপোর্ট পাঠায়নি।',
                  'The server sent no report for this request.',
                ),
                icon: Icons.description_outlined,
              );
            }
            final income = FarmJson.rows(report, 'incomeBySource');
            final expense = FarmJson.rows(report, 'expenseByCategory');
            final from = FarmJson.text(report['from']);
            final to = FarmJson.text(report['to']);
            Widget entry(
              Map<String, dynamic> raw,
              String code,
              IconData icon,
              FarmTone tone,
              String Function(String, FarmCopy) label,
            ) {
              final count = FarmJson.integer(raw['count']) ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FarmRow(
                  leading: FarmIconTile(icon: icon, tone: tone),
                  title: label(code, copy),
                  subtitle: copy(
                    '${copy.digits('$count')}টি এন্ট্রি',
                    '$count entries',
                  ),
                  trailing: Text(
                    _farmTk(copy, raw['totalBdt']),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: FarmPalette.ink,
                    ),
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Column(
                    children: [
                      FarmKeyValue(
                        label: copy('মোট আয়', 'Total income'),
                        value: _farmTk(copy, report['totalIncomeBdt']),
                      ),
                      FarmKeyValue(
                        label: copy('মোট খরচ', 'Total expense'),
                        value: _farmTk(copy, report['totalExpenseBdt']),
                      ),
                      FarmKeyValue(
                        label: copy('লাভ', 'Profit'),
                        value: _farmTk(copy, report['profitBdt']),
                        tone: (FarmJson.number(report['profitBdt']) ?? 0) < 0
                            ? FarmPalette.errorInk
                            : null,
                      ),
                      if (from.isNotEmpty && to.isNotEmpty)
                        FarmKeyValue(
                          label: copy('সময়কাল', 'Period'),
                          value: '${copy.digits(from)} — ${copy.digits(to)}',
                        ),
                    ],
                  ),
                ),
                if (income.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FarmSectionHead(title: copy('আয়ের খাত', 'Income by source')),
                  for (final raw in income)
                    entry(
                      raw,
                      FarmJson.text(raw['source']),
                      Icons.south_west,
                      FarmTone.primary,
                      _farmIncomeLabel,
                    ),
                ],
                if (expense.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FarmSectionHead(
                    title: copy('খরচের খাত', 'Expense by category'),
                  ),
                  for (final raw in expense)
                    entry(
                      raw,
                      FarmJson.text(raw['category']),
                      Icons.north_east,
                      FarmTone.warn,
                      _farmExpenseLabel,
                    ),
                ],
                if (income.isEmpty && expense.isEmpty)
                  FarmNotice(
                    copy(
                      'এই সময়ে কোনো আয় বা খরচ নেই।',
                      'No income or expense in this period.',
                    ),
                    icon: Icons.receipt_long_outlined,
                    tone: FarmTone.neutral,
                  ),
                const SizedBox(height: 12),
                FarmNotice(
                  copy(
                    'রিপোর্টের ফাইল নামানো এখনো চালু হয়নি; উপরের অঙ্কগুলোই এখন পাওয়া যায়।',
                    'File export is not live yet; the figures above are what the server has now.',
                  ),
                  icon: Icons.picture_as_pdf_outlined,
                  tone: FarmTone.neutral,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- farm settings

class FarmSettingsPage extends StatefulWidget {
  const FarmSettingsPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmSettingsPage> createState() => _FarmSettingsPageState();
}

class _FarmSettingsPageState extends State<FarmSettingsPage> {
  final name = TextEditingController();
  final address = TextEditingController();
  bool initialised = false;
  bool saving = false;

  /// Set only when the user picks a new union; the server stores ids, not text.
  ({String id, String label})? pickedUnion;

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    if (!initialised) {
      name.text = scope.site.name;
      address.text = scope.site.address ?? '';
      initialised = true;
    }
    return FarmScaffold(
      copy: copy,
      title: copy('সেটিংস', 'Settings'),
      onBack: () => Navigator.of(context).pop(),
      footer: FarmButton(
        label: saving
            ? copy('সংরক্ষণ হচ্ছে…', 'Saving…')
            : copy('সংরক্ষণ', 'Save'),
        icon: Icons.save_outlined,
        onPressed: saving || !scope.site.isOwner ? null : _save,
      ),
      children: [
        FarmSectionHead(title: copy('খামারের তথ্য', 'Farm details')),
        FarmField(label: copy('খামারের নাম', 'Farm name'), controller: name),
        FarmReadField(
          label: copy('ইউনিয়ন', 'Union'),
          value:
              pickedUnion?.label ??
              scope.site.address ??
              copy('তথ্য নেই', 'No data'),
          onTap: () async {
            final picked = await farmPickUnion(context, scope);
            if (picked == null || !mounted) return;
            setState(() => pickedUnion = picked);
          },
        ),
        FarmField(
          label: copy('ঠিকানা (ঐচ্ছিক)', 'Address (optional)'),
          controller: address,
        ),
        FarmReadField(
          label: copy('বিভাগ', 'Sections'),
          value: scope.site.activeSections.isEmpty
              ? copy('কোনো বিভাগ নেই', 'No sections')
              : scope.site.activeSections
                    .map((s) => s.name(scope.controller.language))
                    .join(', '),
        ),
        const SizedBox(height: 12),
        FarmSectionHead(
          title: copy('বিভাগ যোগ', 'Add a section'),
          action: copy('যোগ', 'Add'),
          onAction: () => _farmAddSection(context, scope),
        ),
        FarmNotice(
          copy(
            'ছাগল, মুরগি ও হাঁসের আলাদা বিভাগ খোলা যায়।',
            'Goats, poultry and ducks get their own section.',
          ),
          icon: Icons.add_circle_outline,
          tone: FarmTone.neutral,
        ),
        if (scope.site.sections.isNotEmpty) ...[
          const SizedBox(height: 16),
          FarmSectionHead(title: copy('বিভাগের তালিকা', 'All sections')),
          for (final section in scope.site.sections)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FarmRow(
                leading: FarmIconTile(
                  icon: section.archived
                      ? Icons.archive_outlined
                      : Icons.grid_view_outlined,
                  tone: section.archived ? FarmTone.neutral : FarmTone.primary,
                ),
                title: section.name(scope.controller.language),
                trailing: section.archived
                    ? FarmChip(
                        icon: Icons.archive_outlined,
                        label: copy('আর্কাইভ', 'Archived'),
                        tone: FarmTone.neutral,
                      )
                    : null,
              ),
            ),
        ],
        const SizedBox(height: 16),
        FarmSectionHead(title: copy('নোটিফিকেশন', 'Notifications')),
        FarmNotice(
          copy(
            'টিকা, খাবার ও দুধের রিমাইন্ডার সার্ভার থেকে আসে।',
            'Vaccine, feed and milk reminders come from the server.',
          ),
          icon: Icons.notifications_none,
          tone: FarmTone.neutral,
        ),
        const SizedBox(height: 12),
        FarmSectionHead(title: copy('সতর্কতা অঞ্চল', 'Danger area')),
        FarmNotice(
          copy(
            'বিভাগ মোছা যায় না, শুধু আর্কাইভ করা যায়। সব রেকর্ড থেকে যায়।',
            'Sections are archived, never deleted. Every record stays.',
          ),
          icon: Icons.shield_outlined,
          tone: FarmTone.warn,
        ),
        const SizedBox(height: 12),
        FarmButton(
          label: copy('বিভাগ আর্কাইভ করুন', 'Archive a section'),
          icon: Icons.archive_outlined,
          kind: FarmButtonKind.outline,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  FarmPageHost(scope: scope, page: FarmPage.archive),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final scope = widget.scope;
    final copy = scope.copy;
    if (name.text.trim().isEmpty) return;
    setState(() => saving = true);
    try {
      // `updateSiteBodySchema` is strict: only these keys, address as ids.
      await scope.api.route('PUT', '/site', {
        'name': name.text.trim(),
        if (pickedUnion != null) ...{
          'unionId': pickedUnion!.id,
          'locationLabel': pickedUnion!.label,
        },
        'line1': address.text.trim().isEmpty ? null : address.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy('সংরক্ষণ হয়েছে', 'Saved'))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy('সংরক্ষণ ব্যর্থ', 'Could not save'))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

Future<void> _farmAddSection(BuildContext context, FarmScope scope) async {
  final copy = scope.copy;
  List<FarmSectionOption> choices;
  try {
    choices = await farmSectionChoices(scope.api);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copy('বিভাগের তালিকা আনা যায়নি।', 'Could not load section types.'),
        ),
      ),
    );
    return;
  }
  if (!context.mounted) return;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _FarmAddSectionSheet(scope: scope, choices: choices),
  );
  if (saved != true) return;
  try {
    // The pages share this scope, so the new section shows up everywhere.
    scope.site = (await FarmTab.resolve(scope.api)).site;
  } catch (_) {
    // The section is saved; the farm home reads it again on its next load.
  }
  if (!context.mounted) return;
  _farmToast(context, copy('বিভাগ যোগ হয়েছে', 'Section added'));
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => FarmPageHost(scope: scope, page: FarmPage.farmSettings),
    ),
  );
}

class _FarmAddSectionSheet extends StatefulWidget {
  const _FarmAddSectionSheet({required this.scope, required this.choices});
  final FarmScope scope;
  final List<FarmSectionOption> choices;

  @override
  State<_FarmAddSectionSheet> createState() => _FarmAddSectionSheetState();
}

class _FarmAddSectionSheetState extends State<_FarmAddSectionSheet> {
  bool busy = false;
  String? error;

  FarmCopy get copy => widget.scope.copy;

  bool _exists(FarmSectionOption option) => widget.scope.site.activeSections
      .any((s) => s.type == option.type && s.subtype == (option.subType ?? ''));

  IconData _icon(FarmSectionOption option) {
    final code = '${option.type} ${option.subType ?? ''}';
    if (code.contains('DAIRY')) return Icons.water_drop_outlined;
    if (code.contains('FATTENING')) return Icons.fitness_center_outlined;
    if (code.contains('LAYER')) return Icons.egg_outlined;
    return Icons.pets_outlined;
  }

  Future<void> _add(FarmSectionOption option) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.scope.api.route('POST', '/site/sections', {
        'type': option.type,
        if (option.subType != null) 'subType': option.subType,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = e is ApiException && e.code == 'SITE_ADDRESS_REQUIRED'
            ? copy(
                'আগে সেটিংসে খামারের ইউনিয়ন বেছে সংরক্ষণ করুন, তারপর বিভাগ যোগ করুন।',
                'Save the farm union in settings first, then add a section.',
              )
            : _farmFail(e, copy);
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy('বিভাগ যোগ করুন', 'Add a section'),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: FarmPalette.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (error != null) ...[
            FarmNotice(error!, icon: Icons.error_outline, tone: FarmTone.error),
            const SizedBox(height: 12),
          ],
          if (busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
          ],
          if (widget.choices.isEmpty)
            Text(
              copy(
                'এখন কোনো বিভাগের ধরন দেওয়া নেই।',
                'The server returned no section types.',
              ),
              style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
            ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final option in widget.choices)
                    FarmChoiceTile(
                      title: copy(option.labelBn, option.labelEn),
                      subtitle: _exists(option)
                          ? copy('আগেই যোগ করা আছে', 'Already added')
                          : option.hintBn == null && option.hintEn == null
                          ? ''
                          : copy(
                              option.hintBn ?? option.hintEn!,
                              option.hintEn ?? option.hintBn!,
                            ),
                      icon: _icon(option),
                      trailing: _exists(option)
                          ? const Icon(
                              Icons.check_circle,
                              color: FarmPalette.primary,
                            )
                          : null,
                      onTap: busy || _exists(option)
                          ? null
                          : () => _add(option),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One row of `GET /farm-types`, flattened to the section a user can add.
/// The codes come from the server so `POST /site/sections` always accepts them.
class FarmSectionOption {
  const FarmSectionOption({
    required this.type,
    required this.subType,
    required this.labelBn,
    required this.labelEn,
    this.hintBn,
    this.hintEn,
  });

  final String type;
  final String? subType;
  final String labelBn;
  final String labelEn;
  final String? hintBn;
  final String? hintEn;

  String get key => '$type:${subType ?? ''}';
}

/// Picks a union with the location search the old farm form already used.
/// `PUT /site` only accepts address *ids*, so a free-text address can never save.
Future<({String id, String label})?> farmPickUnion(
  BuildContext context,
  FarmScope scope,
) async {
  final copy = scope.copy;
  final language = scope.controller.language;
  final query = await showDialog<String>(
    context: context,
    builder: (_) => _LocationSearchDialog(language: language),
  );
  if (query == null || !context.mounted) return null;
  try {
    final result = await scope.controller.authApi.registryGet(
      '/locations/search?q=${Uri.encodeQueryComponent(query)}&level=UNION',
    );
    final rows = _planRows(result['items']);
    if (!context.mounted) return null;
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(copy('ইউনিয়ন নির্বাচন', 'Select union')),
        children: [
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                copy('কোনো ইউনিয়ন পাওয়া যায়নি।', 'No unions found.'),
              ),
            ),
          for (final row in rows)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, row),
              child: Text(_registryLabel(row, language)),
            ),
        ],
      ),
    );
    if (selected == null) return null;
    final id = FarmJson.text(selected['id']);
    if (id.isEmpty) return null;
    return (id: id, label: _registryLabel(selected, language));
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy('ইউনিয়ন খোঁজা যায়নি।', 'Could not search unions.'),
          ),
        ),
      );
    }
    return null;
  }
}

/// Section types offered by registration and settings. Kept in one place so the
/// wizard and the settings sheet cannot drift apart — and read from the catalog
/// because the server only accepts codes it knows.
Future<List<FarmSectionOption>> farmSectionChoices(FarmDataSource api) async {
  final data = await api.route('GET', '/farm-types');
  final out = <FarmSectionOption>[];
  for (final type in FarmJson.rows(data, 'types')) {
    final code = FarmJson.text(type['code']);
    if (code.isEmpty) continue;
    final labelBn = FarmJson.text(type['labelBn'], code);
    final labelEn = FarmJson.text(type['labelEn'], code);
    final subs = FarmJson.rows(type, 'subTypes');
    if (subs.isEmpty) {
      out.add(
        FarmSectionOption(
          type: code,
          subType: null,
          labelBn: labelBn,
          labelEn: labelEn,
        ),
      );
      continue;
    }
    for (final sub in subs) {
      final subCode = FarmJson.optional(sub['code']);
      if (subCode == null) continue;
      out.add(
        FarmSectionOption(
          type: code,
          subType: subCode,
          labelBn: '$labelBn — ${FarmJson.text(sub['labelBn'], subCode)}',
          labelEn: '$labelEn — ${FarmJson.text(sub['labelEn'], subCode)}',
          hintBn: FarmJson.optional(sub['hintBn']),
          hintEn: FarmJson.optional(sub['hintEn']),
        ),
      );
    }
  }
  return out;
}

// --------------------------------------------------------------------- archive

class FarmArchivePage extends StatelessWidget {
  const FarmArchivePage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final archived = scope.site.sections.where((s) => s.archived).toList();
    return FarmScaffold(
      copy: copy,
      title: copy('আর্কাইভ', 'Archive'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        if (archived.isEmpty)
          FarmEmpty(
            title: copy('আর্কাইভ খালি', 'The archive is empty'),
            body: copy(
              'বিভাগ আর্কাইভ করলে এখানে থাকবে, রেকর্ডসহ।',
              'Archived sections appear here with their records.',
            ),
            icon: Icons.archive_outlined,
          )
        else
          for (final section in archived)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FarmRow(
                leading: const FarmIconTile(
                  icon: Icons.archive_outlined,
                  tone: FarmTone.neutral,
                ),
                title: section.name(scope.controller.language),
                subtitle: copy(
                  'রেকর্ড ও ইতিহাস সংরক্ষিত',
                  'Records and history kept',
                ),
              ),
            ),
        const SizedBox(height: 12),
        FarmNotice(
          copy(
            'মোছা যায় না। আর্কাইভ করা বিভাগের রেকর্ড ও ইতিহাস থেকে যায়।',
            'Nothing is deleted. An archived section keeps its records and history.',
          ),
          icon: Icons.lock_outline,
          tone: FarmTone.neutral,
        ),
      ],
    );
  }
}
