part of '../../main.dart';

String _planLogKind(AppController c, dynamic kind) => switch (kind) {
  'MILK' => _planCopy(c, 'দুধ', 'Milk'),
  'FEED' => _planCopy(c, 'খাবার', 'Feed'),
  'HEALTH' => _planCopy(c, 'স্বাস্থ্য', 'Health'),
  'MEDICINE' => _planCopy(c, 'ওষুধের নথি', 'Medicine record'),
  'NOTE' => _planCopy(c, 'নোট', 'Note'),
  _ => _planText(kind),
};

String _planStatus(AppController c, dynamic status) => switch (status) {
  'OPEN' => _planCopy(c, 'খোলা', 'Open'),
  'DONE' => _planCopy(c, 'সম্পন্ন', 'Done'),
  'PENDING' => _planCopy(c, 'অপেক্ষমাণ', 'Pending'),
  'APPROVED' => _planCopy(c, 'অনুমোদিত', 'Approved'),
  'REJECTED' => _planCopy(c, 'প্রত্যাখ্যাত', 'Rejected'),
  'CANCELLED' => _planCopy(c, 'বাতিল', 'Cancelled'),
  'INVITED' => _planCopy(c, 'আমন্ত্রিত', 'Invited'),
  'ACTIVE' => _planCopy(c, 'সক্রিয়', 'Active'),
  'REMOVED' => _planCopy(c, 'সরানো হয়েছে', 'Removed'),
  _ => _planText(status),
};

String _planUnit(AppController c, dynamic unit) => switch (unit) {
  'L' => _planCopy(c, 'লিটার', 'L'),
  'KG' => _planCopy(c, 'কেজি', 'kg'),
  'COUNT' => _planCopy(c, 'সংখ্যা', 'count'),
  _ => _planText(unit),
};

String _planCategory(AppController c, dynamic category, String fallback) =>
    switch (category) {
      'MILK_SALE' => _planCopy(c, 'দুধ বিক্রি', 'Milk sale'),
      'ANIMAL_SALE' => _planCopy(c, 'প্রাণী বিক্রি', 'Animal sale'),
      'OTHER_INCOME' => _planCopy(c, 'অন্য আয়', 'Other income'),
      'FEED' => _planCopy(c, 'খাদ্য', 'Feed'),
      'MEDICINE' => _planCopy(c, 'ওষুধ', 'Medicine'),
      'VET' => _planCopy(c, 'চিকিৎসক', 'Vet'),
      'WAGE' => _planCopy(c, 'বেতন', 'Wages'),
      'UTILITY' => _planCopy(c, 'বিল', 'Utilities'),
      'TRANSPORT' => _planCopy(c, 'পরিবহন', 'Transport'),
      'REPAIR' => _planCopy(c, 'মেরামত', 'Repair'),
      'OTHER_EXPENSE' => _planCopy(c, 'অন্য খরচ', 'Other expense'),
      _ => fallback,
    };

String _planRole(AppController c, dynamic role) => switch (role) {
  'OWNER' => _planCopy(c, 'মালিক', 'Owner'),
  'MANAGER' => _planCopy(c, 'ব্যবস্থাপক', 'Manager'),
  'WORKER' => _planCopy(c, 'কর্মী', 'Worker'),
  'VET' => _planCopy(c, 'চিকিৎসক', 'Vet'),
  _ => _planCopy(c, 'অজানা', 'Unknown'),
};

String _stageName(AppController c, dynamic stage) => switch (stage) {
  'DAIRY_MILKING' => _planCopy(c, 'দুগ্ধবতী', 'Milking'),
  'DRY' => _planCopy(c, 'দুধ বন্ধ', 'Dry'),
  'CLOSE_UP' => _planCopy(c, 'প্রসবের কাছাকাছি', 'Close-up'),
  'HEIFER' => _planCopy(c, 'বকনা', 'Heifer'),
  'CALF' => _planCopy(c, 'বাছুর', 'Calf'),
  'GROWING' => _planCopy(c, 'বাড়ন্ত পুরুষ', 'Growing male'),
  'FATTENING' => _planCopy(c, 'ফ্যাটেনিং', 'Fattening'),
  'BREEDING_BULL' => _planCopy(c, 'প্রজনন ষাঁড়', 'Breeding bull'),
  'SICK_ISOLATED' => _planCopy(c, 'অসুস্থ বা আলাদা', 'Sick or isolated'),
  _ => _planCopy(c, 'জানি না', 'Unknown'),
};

class FarmSectionScreen extends StatelessWidget {
  const FarmSectionScreen({
    required this.controller,
    required this.farmId,
    required this.name,
    super.key,
  });
  final AppController controller;
  final String farmId, name;
  String tr(String bn, String en) => _planCopy(controller, bn, en);
  @override
  Widget build(BuildContext context) => _PlanPage(
    controller: controller,
    title: name,
    identity: farmId,
    load: () async {
      if (controller.user == null) return {};
      final results = await Future.wait([
        for (final p in ['dashboard', 'alerts', 'tasks'])
          controller.authApi.planningRequest('GET', _planPath(farmId, p)),
      ]);
      return {
        'dashboard': results[0],
        'alerts': results[1]['alerts'],
        'tasks': results[2],
      };
    },
    builder: (data, reload) {
      final d = _planMap(data['dashboard']);
      final role = d['role'];
      final finance = role == 'OWNER' || role == 'MANAGER';
      final tasks = _planMap(data['tasks']);
      final today = tasks['todayKey'];
      final due = _planRows(tasks['tasks'])
          .where(
            (t) =>
                t['status'] == 'OPEN' &&
                _planText(t['dueOn']).compareTo(_planText(today)) <= 0,
          )
          .toList();
      void open(String page) async {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => FarmOperationScreen(
              controller: controller,
              farmId: farmId,
              page: page,
            ),
          ),
        );
        reload();
      }

      void feed(String page) async {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => FeedWorkspace(
              controller: controller,
              page: page,
              farmId: farmId,
            ),
          ),
        );
        reload();
      }

      Widget action(
        IconData icon,
        String title,
        String subtitle,
        VoidCallback tap,
      ) => _DashboardAction(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: tap,
      );
      return [
        Text(
          _planText(d['farmName'], name),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(_planRole(controller, role)),
        const SizedBox(height: 16),
        _DashboardPanel(
          child: Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              for (final m in [
                (Icons.pets_outlined, 'animals', tr('প্রাণী', 'Animals')),
                (Icons.task_alt, 'openTasks', tr('খোলা কাজ', 'Open tasks')),
                (
                  Icons.warning_amber_outlined,
                  'overdueTasks',
                  tr('দেরি হয়েছে', 'Overdue'),
                ),
              ])
                _DashboardMetric(
                  icon: m.$1,
                  value: (d[m.$2] as num?)?.toInt() ?? 0,
                  label: m.$3,
                ),
            ],
          ),
        ),
        _planHeading(context, tr('আজকের অগ্রাধিকার', 'Today’s priorities')),
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final a in _planRows(data['alerts']))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.warning_amber_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(_planText(a['textBn'])),
                ),
              for (final t in due.take(5))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.task_alt),
                  title: Text(_planText(t['title'])),
                  subtitle: Text(_planText(t['dueOn'])),
                ),
              if (due.isEmpty && _planRows(data['alerts']).isEmpty)
                Text(
                  tr(
                    'আজকের কোনো খোলা কাজ বা সতর্কতা নেই।',
                    'No open tasks or alerts for today.',
                  ),
                ),
              TextButton(
                onPressed: () => open('tasks'),
                child: Text(tr('সব কাজ দেখুন', 'View tasks')),
              ),
            ],
          ),
        ),
        _planHeading(context, tr('পরিচালনা', 'Management')),
        _DashboardPanel(
          child: Column(
            children: [
              action(
                Icons.pets_outlined,
                tr('প্রাণী ও দল', 'Animals and groups'),
                tr('প্রোফাইল ও শ্রেণি দেখুন', 'View profiles and stages'),
                () => open('animals'),
              ),
              const Divider(),
              action(
                Icons.medical_services_outlined,
                tr('টিকা ও কৃমিনাশক সূচি', 'Care schedules'),
                tr('অনুমোদিত সময়সূচি দেখুন', 'View published schedules'),
                () => open('care-schedule'),
              ),
              const Divider(),
              action(
                Icons.home_work_outlined,
                tr('শেড ও দল', 'Sheds and groups'),
                tr('শেড তৈরি ও প্রাণী বরাদ্দ', 'Manage sheds and assignments'),
                () => open('sheds'),
              ),
              const Divider(),
              action(
                Icons.restaurant_outlined,
                tr('রেশন কভারেজ', 'Ration coverage'),
                tr('দলের রেশন ও ঘাটতি', 'Review group coverage'),
                () => open('rations'),
              ),
              if (role == 'OWNER') ...[
                const Divider(),
                action(
                  Icons.grass_outlined,
                  tr('খাদ্য ও রেশন', 'Feed and rations'),
                  tr('দলের রেশন তৈরি করুন', 'Review and save section rations'),
                  () => feed('formula'),
                ),
                const Divider(),
                action(
                  Icons.today_outlined,
                  tr('আজকের ফিডিং', 'Today’s feeding'),
                  tr('খাবার নিশ্চিত করুন', 'Confirm feeding'),
                  () => feed('today'),
                ),
                const Divider(),
                action(
                  Icons.inventory_2_outlined,
                  tr('খাদ্যের মজুত', 'Feed stock'),
                  tr('মজুত ও ব্যবহার দেখুন', 'Review stock and usage'),
                  () => feed('stock'),
                ),
              ],
              const Divider(),
              action(
                Icons.fact_check_outlined,
                tr('দৈনিক নথি', 'Daily records'),
                tr('দুধ, খাবার ও স্বাস্থ্য নথি', 'Milk, feed and health logs'),
                () => open('daily'),
              ),
              if (role != 'VET') ...[
                const Divider(),
                action(
                  Icons.inbox_outlined,
                  tr('অনুরোধ', 'Requests'),
                  tr('অনুরোধ ও অনুমোদন', 'Review requests and decisions'),
                  () => open('requests'),
                ),
              ],
              if (finance) ...[
                const Divider(),
                action(
                  Icons.account_balance_wallet_outlined,
                  tr('আয় ও ব্যয়', 'Ledger'),
                  tr('খরচ ও আয়ের হিসাব', 'Review income and expenses'),
                  () => open('ledger'),
                ),
                const Divider(),
                action(
                  Icons.payments_outlined,
                  tr('বেতন ও হাজিরা', 'Payroll'),
                  tr('মাসের হিসাব', 'Monthly payroll'),
                  () => open('payroll'),
                ),
                const Divider(),
                action(
                  Icons.lock_clock_outlined,
                  tr('দিন সমাপ্তি', 'Day close'),
                  tr('দিনের হিসাব বন্ধ করুন', 'Close the daily summary'),
                  () => open('day-close'),
                ),
                const Divider(),
                action(
                  Icons.people_outline,
                  tr('সদস্য', 'Members'),
                  tr('খামারের সদস্য পরিচালনা', 'Manage section members'),
                  () => open('members'),
                ),
                const Divider(),
                action(
                  Icons.edit_note_outlined,
                  tr('বিভাগের তথ্য', 'Section profile'),
                  tr('বিভাগের বিবরণ', 'Section details'),
                  () => open('profile'),
                ),
              ],
            ],
          ),
        ),
      ];
    },
  );
}

String _operationTitle(AppController c, String page) => switch (page) {
  'animals' => _planCopy(c, 'প্রাণী ও দল', 'Animals and groups'),
  'tasks' => _planCopy(c, 'কাজের তালিকা', 'Tasks'),
  'daily' => _planCopy(c, 'দৈনিক নথি', 'Daily records'),
  'requests' => _planCopy(c, 'অনুরোধ', 'Requests'),
  'ledger' => _planCopy(c, 'আয় ও ব্যয়', 'Ledger'),
  'day-close' => _planCopy(c, 'দিন সমাপ্তি', 'Day close'),
  'sheds' => _planCopy(c, 'শেড ও দল', 'Sheds and groups'),
  'rations' => _planCopy(c, 'রেশন কভারেজ', 'Ration coverage'),
  'payroll' => _planCopy(c, 'বেতন ও হাজিরা', 'Payroll'),
  'members' => _planCopy(c, 'সদস্য', 'Members'),
  'profile' => _planCopy(c, 'বিভাগের তথ্য', 'Section profile'),
  _ => _planCopy(c, 'পরিকল্পনা', 'Planning'),
};

class FarmOperationScreen extends StatelessWidget {
  const FarmOperationScreen({
    required this.controller,
    required this.farmId,
    required this.page,
    super.key,
  });
  final AppController controller;
  final String farmId, page;
  String tr(String bn, String en) => _planCopy(controller, bn, en);
  Future<_PlanData> _request(String method, String path, [_PlanData? body]) =>
      controller.authApi.planningRequest(
        method,
        _planPath(farmId, path),
        body: body,
      );

  Future<void> _addAnimal(
    BuildContext context,
    String role,
    VoidCallback reload,
  ) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => RegistryForm(
          controller: controller,
          farms: false,
          farmId: farmId,
          asRequest: role != 'OWNER',
        ),
      ),
    );
    if (saved == true) reload();
  }

  Future<void> _add(
    BuildContext context,
    String role,
    VoidCallback reload,
  ) async {
    List<_PlanField> fields;
    Map<String, String> animals = {};
    Map<String, String> members = {};
    if (page == 'tasks' || page == 'daily' || page == 'ledger') {
      try {
        final rows = _planRows((await _request('GET', 'animals'))['animals']);
        animals = {
          for (final a in rows)
            a['id'].toString(): _planText(
              a['name'],
              _planText(a['tagNumber'], a['id'].toString()),
            ),
        };
        if (page == 'tasks') {
          final rows = _planRows((await _request('GET', 'members'))['members']);
          members = {
            for (final m in rows)
              if (m['status'] == 'ACTIVE' && m['role'] != 'VET')
                m['id'].toString(): _planText(
                  m['displayName'],
                  _planText(m['phone']),
                ),
          };
        }
      } catch (error) {
        await controller.expireSessionFor(controller.user?.id, error);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr('তালিকা আনা যায়নি।', 'Could not load the selection lists.'),
              ),
            ),
          );
        }
        return;
      }
      if (!context.mounted) return;
    }
    _PlanField animalField() => _PlanField(
      'animal',
      tr('প্রাণী (ঐচ্ছিক)', 'Animal (optional)'),
      options: animals,
    );
    Map<String, dynamic> animalLink(Map<String, String> v) => {
      if (v['animal']?.isNotEmpty == true) 'animalId': v['animal'],
    };
    String endpoint = page;
    _PlanData Function(Map<String, String>) payload;
    switch (page) {
      case 'tasks':
        fields = [
          _PlanField('title', tr('কাজের নাম', 'Task title'), required: true),
          _PlanField(
            'dueOn',
            tr('তারিখ (YYYY-MM-DD)', 'Date (YYYY-MM-DD)'),
            initial: _planToday(),
            required: true,
          ),
          _PlanField('detail', tr('বিবরণ (ঐচ্ছিক)', 'Details (optional)')),
          animalField(),
          _PlanField(
            'member',
            tr('দায়িত্বপ্রাপ্ত (ঐচ্ছিক)', 'Assignee (optional)'),
            options: members,
          ),
        ];
        payload = (v) => {
          'title': v['title'],
          'dueOn': v['dueOn'],
          ...animalLink(v),
          if (v['detail']!.isNotEmpty) 'detail': v['detail'],
          if (v['member']!.isNotEmpty) 'assignedToMemberId': v['member'],
        };
      case 'daily':
        fields = [
          _PlanField(
            'kind',
            tr('নথির ধরন', 'Record type'),
            required: true,
            options: {
              'MILK': tr('দুধ', 'Milk'),
              'FEED': tr('খাবার', 'Feed'),
              'HEALTH': tr('স্বাস্থ্য', 'Health'),
              'MEDICINE': tr('ওষুধের নথি', 'Medicine record'),
              'NOTE': tr('নোট', 'Note'),
            },
          ),
          _PlanField(
            'quantity',
            tr('পরিমাণ (প্রযোজ্য হলে)', 'Quantity (if applicable)'),
            number: true,
          ),
          _PlanField(
            'session',
            tr('দুধের বেলা', 'Milk session'),
            options: {
              'MORNING': tr('সকাল', 'Morning'),
              'EVENING': tr('বিকাল', 'Evening'),
            },
          ),
          _PlanField(
            'ration',
            tr(
              'রেশন অনুযায়ী দেওয়া নিশ্চিত',
              'Confirmed against saved ration',
            ),
            options: {'yes': tr('হ্যাঁ', 'Yes'), 'no': tr('না', 'No')},
          ),
          animalField(),
          _PlanField('title', tr('শিরোনাম (ঐচ্ছিক)', 'Title (optional)')),
          _PlanField('note', tr('নোট (প্রযোজ্য হলে)', 'Note (if applicable)')),
          _PlanField(
            'date',
            tr('তারিখ (YYYY-MM-DD)', 'Date (YYYY-MM-DD)'),
            initial: _planToday(),
            required: true,
          ),
        ];
        payload = (v) => {
          'kind': v['kind'],
          'date': v['date'],
          ...animalLink(v),
          if (v['kind'] == 'FEED' && v['ration']!.isNotEmpty)
            'asPerRation': v['ration'] == 'yes',
          if (v['quantity']!.isNotEmpty)
            'quantity': _feedNumber(v['quantity']!),
          if (v['session']!.isNotEmpty) 'session': v['session'],
          if (v['title']!.isNotEmpty) 'title': v['title'],
          if (v['note']!.isNotEmpty) 'note': v['note'],
        };
      case 'ledger':
        fields = [
          _PlanField(
            'category',
            tr('খাত', 'Category'),
            required: true,
            options: {
              'MILK_SALE': tr('দুধ বিক্রি', 'Milk sale'),
              'ANIMAL_SALE': tr('পশু বিক্রি', 'Animal sale'),
              'OTHER_INCOME': tr('অন্য আয়', 'Other income'),
              'FEED': tr('খাদ্য', 'Feed'),
              'MEDICINE': tr('ওষুধ', 'Medicine'),
              'VET': tr('চিকিৎসক', 'Vet'),
              'WAGE': tr('মজুরি', 'Wages'),
              'UTILITY': tr('বিল', 'Utilities'),
              'TRANSPORT': tr('পরিবহন', 'Transport'),
              'REPAIR': tr('মেরামত', 'Repair'),
              'OTHER_EXPENSE': tr('অন্য খরচ', 'Other expense'),
            },
          ),
          _PlanField(
            'amount',
            tr('টাকা', 'Amount in BDT'),
            required: true,
            number: true,
          ),
          _PlanField(
            'date',
            tr('তারিখ (YYYY-MM-DD)', 'Date (YYYY-MM-DD)'),
            initial: _planToday(),
            required: true,
          ),
          _PlanField('note', tr('নোট (ঐচ্ছিক)', 'Note (optional)')),
          animalField(),
        ];
        payload = (v) => {
          'category': v['category'],
          'amountTk': _feedNumber(v['amount']!),
          ...animalLink(v),
          'date': v['date'],
          if (v['note']!.isNotEmpty) 'note': v['note'],
        };
      case 'sheds':
        fields = [
          _PlanField('name', tr('শেডের নাম', 'Shed name'), required: true),
          _PlanField(
            'capacity',
            tr('ধারণক্ষমতা (ঐচ্ছিক)', 'Capacity (optional)'),
            number: true,
          ),
        ];
        payload = (v) => {
          'name': v['name'],
          if (v['capacity']!.isNotEmpty)
            'capacityHead': _feedNumber(v['capacity']!)!.toInt(),
        };
      case 'members':
        fields = [
          _PlanField(
            'phone',
            tr('মোবাইল নম্বর', 'Phone number'),
            required: true,
          ),
          _PlanField('name', tr('নাম (ঐচ্ছিক)', 'Name (optional)')),
          _PlanField(
            'role',
            tr('ভূমিকা', 'Role'),
            required: true,
            options: {
              if (role == 'OWNER') 'MANAGER': _planRole(controller, 'MANAGER'),
              'WORKER': _planRole(controller, 'WORKER'),
              'VET': _planRole(controller, 'VET'),
            },
          ),
        ];
        payload = (v) => {
          'phone': v['phone'],
          'role': v['role'],
          if (v['name']!.isNotEmpty) 'displayName': v['name'],
        };
      case 'day-close':
        fields = [
          _PlanField(
            'day',
            tr('তারিখ (YYYY-MM-DD)', 'Date (YYYY-MM-DD)'),
            initial: _planToday(),
            required: true,
          ),
          _PlanField('note', tr('নোট (ঐচ্ছিক)', 'Note (optional)')),
        ];
        payload = (v) => {
          'day': v['day'],
          if (v['note']!.isNotEmpty) 'note': v['note'],
        };
      default:
        return;
    }
    final form = await _planForm(
      context,
      controller,
      _operationTitle(controller, page),
      fields,
    );
    if (form == null || !context.mounted) return;
    if (page == 'day-close' &&
        !await _planConfirm(
          context,
          controller,
          tr('দিন বন্ধ করুন', 'Close day'),
        )) {
      return;
    }
    if (!context.mounted) return;
    await _planAction(context, controller, reload, () async {
      await _request('POST', endpoint, payload(form));
    });
  }

  Future<void> _change(
    BuildContext context,
    String method,
    String path,
    _PlanData? body,
    VoidCallback reload, {
    bool confirm = true,
  }) async {
    if (confirm &&
        !await _planConfirm(
          context,
          controller,
          tr('পরিবর্তন নিশ্চিত করুন', 'Confirm change'),
        )) {
      return;
    }
    if (!context.mounted) return;
    await _planAction(context, controller, reload, () async {
      await _request(method, path, body);
    });
  }

  Future<void> _assign(
    BuildContext context,
    _PlanData data,
    VoidCallback reload,
  ) async {
    try {
      final animals = _planRows((await _request('GET', 'animals'))['animals']);
      final sheds = _planRows(data['sheds']);
      if (!context.mounted) return;
      final form = await _planForm(
        context,
        controller,
        tr('শেডে বরাদ্দ', 'Assign to shed'),
        [
          _PlanField(
            'animal',
            tr('প্রাণী', 'Animal'),
            required: true,
            options: {
              for (final a in animals)
                a['id'].toString(): _planText(
                  a['name'],
                  _planText(a['tagNumber'], a['id'].toString()),
                ),
            },
          ),
          _PlanField(
            'shed',
            tr('শেড', 'Shed'),
            options: {
              for (final s in sheds) s['id'].toString(): _planText(s['name']),
            },
          ),
        ],
      );
      if (form == null || !context.mounted) return;
      await _change(
        context,
        'POST',
        'sheds/assign',
        {
          'animalIds': [form['animal']],
          'shedId': form['shed']!.isEmpty ? null : form['shed'],
        },
        reload,
        confirm: false,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('প্রাণীর তালিকা আনা যায়নি।', 'Could not load animals.'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (page == 'care-schedule') {
      return FarmCareScheduleScreen(controller: controller, farmId: farmId);
    }
    return _PlanPage(
      controller: controller,
      title: _operationTitle(controller, page),
      identity: '$farmId:$page',
      load: () async {
        if (controller.user == null) return {};
        final values = await Future.wait([
          _request('GET', page),
          _request('GET', 'dashboard'),
        ]);
        return {...values[0], 'role': values[1]['role']};
      },
      builder: (data, reload) {
        final role = _planText(data['role']);
        final manager = role == 'OWNER' || role == 'MANAGER';
        final canAdd = switch (page) {
          'animals' => role == 'OWNER' || role == 'MANAGER' || role == 'WORKER',
          'tasks' || 'sheds' || 'ledger' || 'day-close' || 'members' => manager,
          'daily' => manager || role == 'WORKER',
          _ => false,
        };
        final rows = _planRows(
          data[{
            'animals': 'animals',
            'tasks': 'tasks',
            'daily': 'items',
            'requests': 'requests',
            'ledger': 'entries',
            'day-close': 'closes',
            'sheds': 'sheds',
            'rations': 'groups',
            'payroll': 'lines',
            'members': 'members',
            'profile': 'profile',
          }[page]],
        );
        return [
          if (role.isNotEmpty)
            Text(
              _planRole(controller, role),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          if (page == 'ledger')
            _summary(context, _planMap(data['summary']), {
              'incomeTk': tr('আয়', 'Income'),
              'expenseTk': tr('ব্যয়', 'Expense'),
              'netTk': tr('অবশিষ্ট', 'Net'),
            }),
          if (page == 'daily')
            _summary(context, _planMap(data['summary']), {
              'milkTotalL': tr('দুধ (লিটার)', 'Milk (L)'),
              'feedEntries': tr('খাবারের নথি', 'Feed records'),
            }),
          if (page == 'rations')
            Text(
              tr(
                'সংরক্ষিত ব্যক্তিগত রেশন অনুযায়ী কভারেজ।',
                'Coverage of saved individual rations.',
              ),
            ),
          if (page == 'payroll')
            Text(tr('মাস: ', 'Month: ') + _planText(data['month'])),
          if (page == 'profile')
            _profileCard(context, _planMap(data['profile']), role, reload),
          if (canAdd) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => page == 'animals'
                  ? _addAnimal(context, role, reload)
                  : _add(context, role, reload),
              icon: const Icon(Icons.add),
              label: Text(
                page == 'animals' && role != 'OWNER'
                    ? tr('প্রাণী যোগের অনুরোধ', 'Request animal registration')
                    : page == 'day-close'
                    ? tr('দিন বন্ধ করুন', 'Close day')
                    : tr('যোগ করুন', 'Add record'),
              ),
            ),
          ],
          if (page == 'sheds' && manager)
            OutlinedButton(
              onPressed: () => _assign(context, data, reload),
              child: Text(tr('প্রাণী বরাদ্দ', 'Assign animal')),
            ),
          if (rows.isEmpty && page != 'profile')
            _DashboardPanel(
              child: Text(tr('এখনো কোনো তথ্য নেই।', 'No records yet.')),
            ),
          for (final row in rows) ...[
            const SizedBox(height: 12),
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _rowTitle(row),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (_rowDetail(row).isNotEmpty) Text(_rowDetail(row)),
                  ..._rowActions(context, row, role, reload),
                ],
              ),
            ),
          ],
        ];
      },
    );
  }

  Widget _summary(
    BuildContext context,
    _PlanData data,
    Map<String, String> labels,
  ) => _DashboardPanel(
    child: Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final e in labels.entries)
          if (data[e.key] != null)
            Text('${e.value} · ${_planDigits(controller, data[e.key])}'),
      ],
    ),
  );

  Widget _profileCard(
    BuildContext context,
    _PlanData p,
    String role,
    VoidCallback reload,
  ) => _DashboardPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_planText(p['note'], tr('বিভাগের তথ্য', 'Section details'))),
        if (role == 'OWNER' || role == 'MANAGER')
          TextButton(
            onPressed: () async {
              final form = await _planForm(
                context,
                controller,
                tr('বিভাগ সম্পাদনা', 'Edit section'),
                [
                  _PlanField(
                    'capacity',
                    tr('ধারণক্ষমতা (ঐচ্ছিক)', 'Capacity (optional)'),
                    initial: _planText(p['capacityHead']),
                    number: true,
                  ),
                  _PlanField(
                    'license',
                    tr('লাইসেন্স (ঐচ্ছিক)', 'License (optional)'),
                    initial: _planText(p['licenseNo']),
                  ),
                  _PlanField(
                    'note',
                    tr('নোট (ঐচ্ছিক)', 'Note (optional)'),
                    initial: _planText(p['note']),
                  ),
                  _PlanField(
                    'ownership',
                    tr('মালিকানা', 'Ownership'),
                    initial: _planText(p['ownership']),
                    options: {
                      'OWN': tr('নিজস্ব', 'Owned'),
                      'LEASE': tr('ইজারা', 'Leased'),
                      'PARTNER': tr('অংশীদারি', 'Partnership'),
                    },
                  ),
                  _PlanField(
                    'water',
                    tr('পানির উৎস', 'Water source'),
                    initial: _planText(p['waterSource']),
                    options: {
                      'TUBEWELL': tr('নলকূপ', 'Tubewell'),
                      'DEEP_TUBEWELL': tr('গভীর নলকূপ', 'Deep tubewell'),
                      'POND': tr('পুকুর', 'Pond'),
                      'RIVER': tr('নদী', 'River'),
                      'SUPPLY': tr('সরবরাহ', 'Supply'),
                      'OTHER': tr('অন্যান্য', 'Other'),
                    },
                  ),
                  _PlanField(
                    'feed',
                    tr('খাদ্যের উৎস', 'Feed source'),
                    initial: _planText(p['feedSource']),
                    options: {
                      'OWN_GROWN': tr('নিজস্ব উৎপাদন', 'Own grown'),
                      'MARKET': tr('বাজার', 'Market'),
                      'MILL': tr('মিল', 'Mill'),
                      'MIXED': tr('মিশ্র', 'Mixed'),
                    },
                  ),
                ],
              );
              if (form == null || !context.mounted) return;
              await _change(
                context,
                'PUT',
                'profile',
                {
                  'capacityHead': form['capacity']!.isEmpty
                      ? null
                      : _feedNumber(form['capacity']!)!.toInt(),
                  'licenseNo': form['license'],
                  'note': form['note'],
                  'ownership': form['ownership']!.isEmpty
                      ? null
                      : form['ownership'],
                  'waterSource': form['water']!.isEmpty ? null : form['water'],
                  'feedSource': form['feed']!.isEmpty ? null : form['feed'],
                },
                reload,
                confirm: false,
              );
            },
            child: Text(tr('সম্পাদনা', 'Edit')),
          ),
      ],
    ),
  );

  String _rowTitle(_PlanData r) => switch (page) {
    'animals' => _planText(
      r['name'],
      _planText(r['tagNumber'], tr('নামহীন প্রাণী', 'Unnamed animal')),
    ),
    'tasks' => _planText(r['title']),
    'daily' => _planText(r['title'], _planLogKind(controller, r['kind'])),
    'requests' => _planText(r['summary']),
    'ledger' => _planCategory(
      controller,
      r['category'],
      _planText(r['labelBn']),
    ),
    'day-close' => _planText(r['day']),
    'sheds' => _planText(r['name']),
    'rations' => _planText(r['labelBn'], _stageName(controller, r['stage'])),
    'payroll' || 'members' => _planText(
      r['name'],
      _planText(r['displayName'], _planRole(controller, r['role'])),
    ),
    _ => '',
  };
  String _rowDetail(_PlanData r) {
    final parts = switch (page) {
      'animals' => [
        _stageName(controller, r['stage']),
        _planText(r['tagNumber']),
      ],
      'tasks' => [
        _planText(r['dueOn']),
        _planStatus(controller, r['status']),
        _planText(r['assignedToName']),
      ],
      'daily' => [
        _planText(r['animalName']),
        r['quantity'] == null ? '' : _planDigits(controller, r['quantity']),
        _planUnit(controller, r['unit']),
        _planText(r['note']),
      ],
      'requests' => [
        _planStatus(controller, r['status']),
        _planText(r['decisionNote']),
      ],
      'ledger' => [
        _planText(r['date']),
        _planDigits(controller, r['amountTk'] ?? '—'),
      ],
      'sheds' => [_planDigits(controller, r['animalCount'] ?? 0)],
      'rations' => [
        '${tr('রেশন আছে', 'With ration')} ${_planDigits(controller, r['withRation'] ?? 0)}',
        '${tr('ঘাটতি', 'Missing')} ${_planDigits(controller, r['withoutRation'] ?? 0)}',
      ],
      'payroll' => [
        '${tr('বেতন', 'Salary')} ${_planDigits(controller, r['salaryTk'] ?? '—')}',
        '${tr('পরিশোধ', 'Paid')} ${_planDigits(controller, r['paidTk'] ?? '—')}',
      ],
      'members' => [
        _planRole(controller, r['role']),
        _planStatus(controller, r['status']),
      ],
      _ => <String>[],
    };
    return parts.where((s) => s.isNotEmpty).join(' · ');
  }

  List<Widget> _rowActions(
    BuildContext context,
    _PlanData r,
    String role,
    VoidCallback reload,
  ) {
    final id = _planId(r['id'] ?? r['memberId']);
    final manager = role == 'OWNER' || role == 'MANAGER';
    Widget button(String label, VoidCallback onPressed) =>
        TextButton(onPressed: onPressed, child: Text(label));
    if (page == 'animals') {
      return [
        button(tr('প্রোফাইল দেখুন', 'Open profile'), () async {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => AnimalProfileScreen(
                controller: controller,
                animalId: r['id'].toString(),
                farmId: farmId,
              ),
            ),
          );
          reload();
        }),
      ];
    }
    if (page == 'tasks' && r['status'] == 'OPEN') {
      return [
        if (role != 'VET')
          button(
            tr('সম্পন্ন', 'Mark done'),
            () => _change(
              context,
              'POST',
              'tasks/$id/done',
              {},
              reload,
              confirm: false,
            ),
          ),
        if (manager)
          button(
            tr('বাতিল', 'Cancel task'),
            () => _change(context, 'DELETE', 'tasks/$id', null, reload),
          ),
      ];
    }
    if (page == 'requests' && role == 'OWNER' && r['status'] == 'PENDING') {
      return [
        button(
          tr('অনুমোদন', 'Approve'),
          () => _change(context, 'POST', 'requests/$id/decide', {
            'approve': true,
          }, reload),
        ),
        button(
          tr('প্রত্যাখ্যান', 'Reject'),
          () => _change(context, 'POST', 'requests/$id/decide', {
            'approve': false,
          }, reload),
        ),
      ];
    }
    if (page == 'daily' &&
            (manager || (role == 'WORKER' && r['mine'] == true)) ||
        page == 'ledger' && manager) {
      return [
        button(
          tr('ভুল ছিল, লুকান', 'Hide mistake'),
          () => _change(context, 'DELETE', '$page/$id', null, reload),
        ),
      ];
    }
    if (page == 'sheds' && manager) {
      return [
        button(tr('সম্পাদনা', 'Edit shed'), () async {
          final form = await _planForm(
            context,
            controller,
            tr('শেড সম্পাদনা', 'Edit shed'),
            [
              _PlanField(
                'name',
                tr('নাম', 'Name'),
                initial: _planText(r['name']),
                required: true,
              ),
              _PlanField(
                'capacity',
                tr('ধারণক্ষমতা (ঐচ্ছিক)', 'Capacity (optional)'),
                initial: _planText(r['capacityHead']),
                number: true,
              ),
            ],
          );
          if (form == null || !context.mounted) return;
          await _change(
            context,
            'PUT',
            'sheds/$id',
            {
              'name': form['name'],
              'capacityHead': form['capacity']!.isEmpty
                  ? null
                  : _feedNumber(form['capacity']!)!.toInt(),
            },
            reload,
            confirm: false,
          );
        }),
      ];
    }
    if (page == 'members' && manager) {
      return [
        button(
          tr('সদস্য সরান', 'Remove member'),
          () => _change(context, 'DELETE', 'members/$id', null, reload),
        ),
      ];
    }
    if (page == 'payroll' && manager) {
      return [
        button(tr('বেতন নির্ধারণ', 'Set salary'), () async {
          final form = await _planForm(
            context,
            controller,
            tr('মাসিক বেতন', 'Monthly salary'),
            [
              _PlanField(
                'salary',
                tr('টাকা (খালি রাখলে অনির্ধারিত)', 'BDT (blank for unknown)'),
                number: true,
              ),
            ],
          );
          if (form == null || !context.mounted) return;
          await _change(
            context,
            'PUT',
            'payroll/$id/salary',
            {
              'salaryTk': form['salary']!.isEmpty
                  ? null
                  : _feedNumber(form['salary']!),
            },
            reload,
            confirm: false,
          );
        }),
        button(tr('হাজিরা', 'Attendance'), () async {
          final form = await _planForm(
            context,
            controller,
            tr('হাজিরা', 'Attendance'),
            [
              _PlanField(
                'status',
                tr('অবস্থা', 'Status'),
                required: true,
                options: {
                  'PRESENT': tr('উপস্থিত', 'Present'),
                  'ABSENT': tr('অনুপস্থিত', 'Absent'),
                  'LEAVE': tr('ছুটি', 'Leave'),
                  'HALF': tr('অর্ধদিবস', 'Half day'),
                },
              ),
            ],
          );
          if (form == null || !context.mounted) return;
          await _change(
            context,
            'POST',
            'payroll/$id/attendance',
            {'status': form['status']},
            reload,
            confirm: false,
          );
        }),
        if (r['paidTk'] == null && r['payableTk'] != null)
          button(
            tr('বেতন পরিশোধ', 'Record payment'),
            () => _change(context, 'POST', 'payroll/$id/pay', {
              'month': _planToday().substring(0, 7),
            }, reload),
          ),
      ];
    }
    return [];
  }
}

class FarmCareScheduleScreen extends StatefulWidget {
  const FarmCareScheduleScreen({
    required this.controller,
    required this.farmId,
    super.key,
  });
  final AppController controller;
  final String farmId;
  @override
  State<FarmCareScheduleScreen> createState() => _FarmCareScheduleScreenState();
}

class _FarmCareScheduleScreenState extends State<FarmCareScheduleScreen> {
  final cursors = <String?>[null];
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return _PlanPage(
      controller: c,
      title: _planCopy(c, 'টিকা ও কৃমিনাশক সূচি', 'Care schedules'),
      identity: cursors.last ?? 'first',
      load: () async => c.authApi.planningRequest(
        'GET',
        _planPath(widget.farmId, 'care-schedule') +
            (cursors.last == null ? '' : '?cursor=${_planId(cursors.last)}'),
      ),
      builder: (data, reload) => [
        Text(
          _planCopy(
            c,
            'অনুমোদিত সূচির সারসংক্ষেপ',
            'Published schedule summary',
          ),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if ((data['unavailable'] as num? ?? 0) > 0)
          _DashboardPanel(
            child: Text(
              _planCopy(
                c,
                'কিছু প্রাণীর পরিকল্পনা অসম্পূর্ণ বা অপেক্ষমাণ।',
                'Some animals have incomplete or pending plans.',
              ),
            ),
          ),
        for (final t in _planRows(data['tasks'])) ...[
          const SizedBox(height: 8),
          _DashboardPanel(
            child: _DashboardAction(
              icon: Icons.event_note_outlined,
              title: _planText(t['titleBn']),
              subtitle:
                  '${_planText(t['name'], _planText(t['tagNumber']))} · ${_planText(t['dueKey'])}',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AnimalProfileScreen(
                    controller: c,
                    animalId: t['animalId'].toString(),
                    farmId: widget.farmId,
                  ),
                ),
              ),
            ),
          ),
        ],
        if (_planRows(data['tasks']).isEmpty)
          Text(
            _planCopy(
              c,
              'এই পাতায় প্রকাশিত কাজ নেই।',
              'No published tasks on this page.',
            ),
          ),
        Wrap(
          children: [
            if (cursors.length > 1)
              TextButton(
                onPressed: () => setState(() => cursors.removeLast()),
                child: Text(_planCopy(c, 'আগের পাতা', 'Previous')),
              ),
            if (data['nextCursor'] is String)
              TextButton(
                onPressed: () =>
                    setState(() => cursors.add(data['nextCursor'] as String)),
                child: Text(_planCopy(c, 'পরের পাতা', 'Next')),
              ),
          ],
        ),
      ],
    );
  }
}
