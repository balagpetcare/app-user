import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../widgets/community_widgets.dart';

/// Schedule post (design 13): quick chips (এখনই / আজ সন্ধ্যা ৬:০০ /
/// নিজে ঠিক করুন), a date strip, hour/minute/period columns, and a
/// confirmation "পোস্ট হবে: …" before returning the picked [DateTime].
class CommunitySchedulePostScreen extends StatefulWidget {
  const CommunitySchedulePostScreen({super.key, this.api, this.initial});
  final CommunityApi? api;
  final DateTime? initial;

  @override
  State<CommunitySchedulePostScreen> createState() =>
      _CommunitySchedulePostScreenState();
}

class _CommunitySchedulePostScreenState
    extends State<CommunitySchedulePostScreen> {
  CommunityApi? _api;
  DateTime _selected = DateTime.now().add(const Duration(days: 1));
  bool _custom = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api ??= widget.api ?? CommunityScope.of(context);
    if (widget.initial != null) {
      _selected = widget.initial!;
      _custom = true;
    }
  }

  void _pickQuick(DateTime value) {
    setState(() {
      _selected = value;
      _custom = false;
    });
  }

  void _pickCustom() {
    setState(() => _custom = true);
  }

  void _applyTime(int hour, int minute) {
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day, hour, minute);
    var next = base;
    if (!base.isAfter(now)) next = base.add(const Duration(days: 1));
    setState(() => _selected = next);
  }

  void _confirm() {
    if (_selected.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সময়টি অতীত। ভবিষ্যতের একটি সময় বেছে নিন।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).pop(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final now = DateTime.now();
    final todayEvening = DateTime(now.year, now.month, now.day, 18, 0);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'পোস্টের সময় ঠিক করুন',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'কখন পোস্টটি প্রকাশিত হবে?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CommunityChoiceChip(
                label: 'এখনই',
                selected: !_custom && _selected.difference(now).inMinutes < 2,
                onTap: () => _pickQuick(now.add(const Duration(minutes: 1))),
              ),
              CommunityChoiceChip(
                label: 'আজ সন্ধ্যা ৬:০০',
                selected:
                    !_custom &&
                    _selected.hour == 18 &&
                    _selected.minute == 0 &&
                    _selected.day == now.day,
                onTap: () => _pickQuick(
                  todayEvening.isAfter(now)
                      ? todayEvening
                      : todayEvening.add(const Duration(days: 1)),
                ),
              ),
              CommunityChoiceChip(
                label: 'নিজে ঠিক করুন',
                selected: _custom,
                onTap: _pickCustom,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _DateStrip(
            selected: _selected,
            onSelect: (date) => setState(() {
              _selected = DateTime(
                date.year,
                date.month,
                date.day,
                _selected.hour,
                _selected.minute,
              );
              _custom = true;
            }),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.line),
            ),
            child: _TimePicker(
              hour: _selected.hour,
              minute: _selected.minute,
              onChanged: _applyTime,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(CommunityIcons.clock, color: colors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'পোস্ট হবে: ${bnDate(_selected)} • ${bnTime(_selected)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('বাতিল'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _confirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('সময় নির্ধারণ করুন'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'সময় আসার আগে আপনি এটি বদলাতে বা বাতিল করতে পারবেন। ভিডিও প্রক্রিয়া শেষ না হলে পোস্ট দেরিতে যেতে পারে।',
            style: TextStyle(fontSize: 12.5, color: colors.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _DateStrip extends StatelessWidget {
  const _DateStrip({required this.selected, required this.onSelect});
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final today = DateTime.now();
    final days = List.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day + i),
    );
    const bnWeekdays = ['রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র', 'শনি'];
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final day = days[index];
          final isSelected =
              day.year == selected.year &&
              day.month == selected.month &&
              day.day == selected.day;
          final label = index == 0
              ? 'আজ'
              : index == 1
              ? 'আগামীকাল'
              : bnWeekdays[day.weekday % 7];
          return InkWell(
            onTap: () => onSelect(day),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 74,
              decoration: BoxDecoration(
                color: isSelected ? colors.primary : colors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? colors.primary : colors.line,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : colors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    bnDigits('${day.day}'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : colors.ink,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimePicker extends StatelessWidget {
  const _TimePicker({
    required this.hour,
    required this.minute,
    required this.onChanged,
  });
  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  Widget build(BuildContext context) {
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return Row(
      children: [
        Expanded(
          child: _Wheel(
            label: 'ঘণ্টা',
            values: [for (var h = 1; h <= 12; h++) bnDigits('$h')],
            index: displayHour - 1,
            onChanged: (index) {
              var h = index + 1;
              if (period == 'PM' && h != 12) h += 12;
              if (period == 'AM' && h == 12) h = 0;
              onChanged(h, minute);
            },
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _Wheel(
            label: 'মিনিট',
            values: [
              for (var m = 0; m < 60; m += 5)
                bnDigits(m.toString().padLeft(2, '0')),
            ],
            index: minute ~/ 5,
            onChanged: (index) => onChanged(hour, index * 5),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _Wheel(
            label: 'সময়',
            values: const ['AM', 'PM'],
            index: period == 'AM' ? 0 : 1,
            onChanged: (index) {
              final isPm = index == 1;
              var h = hour;
              if (isPm && h < 12) h += 12;
              if (!isPm && h >= 12) h -= 12;
              onChanged(h, minute);
            },
          ),
        ),
      ],
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.label,
    required this.values,
    required this.index,
    required this.onChanged,
  });
  final String label;
  final List<String> values;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: colors.muted)),
        const SizedBox(height: 2),
        DropdownButtonFormField<int>(
          initialValue: index,
          isExpanded: true,
          items: [
            for (var i = 0; i < values.length; i++)
              DropdownMenuItem<int>(value: i, child: Text(values[i])),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: InputDecoration(
            filled: true,
            fillColor: colors.bg,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.line),
            ),
          ),
        ),
      ],
    );
  }
}
