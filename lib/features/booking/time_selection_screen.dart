part of '../../main.dart';

/// Screen 4 — the scheduled path's time step. Returns the chosen slot as the
/// UTC ISO string `POST /appointments` expects, or null when backed out.
class BookingTimeScreen extends StatefulWidget {
  const BookingTimeScreen({
    required this.api,
    required this.language,
    required this.doctorId,
    required this.doctorName,
    required this.animalLabel,
    required this.serviceLabel,
    required this.fee,
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final String doctorId;
  final String? doctorName;

  /// `ভজন · গরু`, already assembled by the caller.
  final String animalLabel;
  final String serviceLabel;
  final String? fee;

  @override
  State<BookingTimeScreen> createState() => _BookingTimeScreenState();
}

class _BookingTimeScreenState extends State<BookingTimeScreen> {
  BookingSlotSet slots = BookingSlotSet.empty;
  List<_BookingDay> days = const [];
  _BookingDay? chosenDay;
  DateTime? chosen;
  bool loading = true;
  bool failed = false;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get english => widget.language == AppLanguage.english;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await BookingData(widget.api).loadSlots(widget.doctorId);
      if (!mounted) return;
      final grouped = _BookingDay.group(data);
      setState(() {
        slots = data;
        days = grouped;
        chosenDay = grouped.where((day) => day.free.isNotEmpty).firstOrNull;
        chosen = null;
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
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final day = chosenDay;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: BookingHeader(
        language: widget.language,
        title: t('সময় নির্বাচন', 'Choose a time'),
        subtitle: t('ধাপ ২ / ৩', 'Step 2 / 3'),
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Padding(
                padding: BookingMetrics.pagePadding,
                child: _DashboardError(
                  language: widget.language,
                  onRetry: load,
                ),
              ),
            )
          : _body(scheme, day),
      bottomNavigationBar: BookingFooter(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Summary(
              language: widget.language,
              slot: chosen,
              minutes: slots.slotMinutes,
            ),
            const SizedBox(height: TelemedTokens.spaceSM),
            BookingPrimaryAction(
              label: chosen == null
                  ? t('সময় বাছুন', 'Choose a time')
                  : t('পরবর্তী · পেমেন্ট', 'Next · Payment'),
              onPressed: chosen == null
                  ? null
                  : () => Navigator.of(context).pop(chosen!.toIso8601String()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(ColorScheme scheme, _BookingDay? day) {
    if (days.isEmpty) {
      return Center(
        child: Padding(
          padding: BookingMetrics.pagePadding,
          child: Text(
            t(
              'এই সপ্তাহে কোনো সময় নেই। অন্য ডাক্তার দেখুন বা পরে আবার চেষ্টা করুন।',
              'No times available this week. Try another doctor or come back later.',
            ),
            textAlign: TextAlign.center,
            style: BookingType.body(context)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return ListView(
      padding: BookingMetrics.pagePadding,
      children: [
        BookingDoctorCard(
          language: widget.language,
          doctorName: widget.doctorName,
          detail: '${widget.animalLabel} · ${widget.serviceLabel}',
          fee: widget.fee,
          compact: true,
        ),
        const SizedBox(height: TelemedTokens.spaceLG),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                t('তারিখ', 'Date'),
                style: BookingType.sectionTitle(context),
              ),
            ),
            Text(
              bookingMonthLabel(days.first.day, english),
              style: BookingType.meta(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: TelemedTokens.spaceSM),
        SizedBox(
          height: BookingMetrics.dateStripHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) =>
                const SizedBox(width: TelemedTokens.spaceSM),
            itemBuilder: (context, index) => _DateCard(
              day: days[index],
              language: widget.language,
              selected: identical(days[index], day),
              onTap: () => setState(() {
                chosenDay = days[index];
                chosen = null;
              }),
            ),
          ),
        ),
        const SizedBox(height: TelemedTokens.spaceLG),
        Text(
          t(
            'প্রতি স্লট ${bookingDuration(slots.slotMinutes, false)} · বাংলাদেশ সময়',
            'Each slot is ${bookingDuration(slots.slotMinutes, true)} · Bangladesh time',
          ),
          style: BookingType.meta(context)
              .copyWith(color: scheme.onSurfaceVariant),
        ),
        if (day != null) ...[
          for (final part in BookingDayPart.values) ...[
            const SizedBox(height: TelemedTokens.spaceLG),
            Text(
              bookingDayPartLabel(part, english),
              style: BookingType.option(context)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: TelemedTokens.spaceSM),
            _SlotGroup(
              free: day.free.where(
                (slot) => bookingDayPartOf(_dhakaHour(slot)) == part,
              ),
              taken: day.taken.where(
                (slot) => bookingDayPartOf(_dhakaHour(slot)) == part,
              ),
              language: widget.language,
              chosen: chosen,
              onTap: (slot) => setState(() => chosen = slot),
            ),
          ],
        ],
      ],
    );
  }
}

int _dhakaHour(DateTime utc) => (utc.hour + 6) % 24;

/// One Dhaka calendar day of slots, free and already taken.
class _BookingDay {
  _BookingDay(this.day);

  /// The Dhaka date, midnight local-to-Dhaka.
  final DateTime day;
  final List<DateTime> free = [];
  final List<DateTime> taken = [];

  static List<_BookingDay> group(BookingSlotSet slots) {
    final byDay = <String, _BookingDay>{};
    _BookingDay bucket(DateTime utc) {
      final dhaka = _toDhaka(utc);
      final key = '${dhaka.year}-${dhaka.month}-${dhaka.day}';
      return byDay.putIfAbsent(
        key,
        () => _BookingDay(DateTime(dhaka.year, dhaka.month, dhaka.day)),
      );
    }

    for (final slot in slots.free) {
      bucket(slot).free.add(slot);
    }
    for (final slot in slots.taken) {
      bucket(slot).taken.add(slot);
    }
    final rows = byDay.values.toList()..sort((a, b) => a.day.compareTo(b.day));
    return rows;
  }
}

class _DateCard extends StatelessWidget {
  const _DateCard({
    required this.day,
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final _BookingDay day;
  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final english = language == AppLanguage.english;
    final count = day.free.length;
    final muted = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        width: BookingMetrics.dateCardWidth,
        child: Material(
          color: selected ? scheme.primary : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: TelemedTokens.spaceSM,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    bookingShortWeekday(day.day, english),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookingType.tiny(context).copyWith(color: muted),
                  ),
                  Text(
                    _numLabel(day.day.day, english),
                    maxLines: 1,
                    style: BookingType.sectionTitle(context).copyWith(
                      fontSize: 20,
                      color: selected ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                  Text(
                    count == 0
                        ? _authCopy(language, 'নেই', 'none')
                        : _authCopy(
                            language,
                            '${_numLabel(count, false)}টি',
                            '$count',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookingType.tiny(context)
                        .copyWith(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The three-column slot grid of one day part.
class _SlotGroup extends StatelessWidget {
  const _SlotGroup({
    required this.free,
    required this.taken,
    required this.language,
    required this.chosen,
    required this.onTap,
  });

  final Iterable<DateTime> free;
  final Iterable<DateTime> taken;
  final AppLanguage language;
  final DateTime? chosen;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <(DateTime, bool)>[
      for (final slot in free) (slot, true),
      for (final slot in taken) (slot, false),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (rows.isEmpty) {
      return Text(
        _authCopy(language, 'এই ভাগে সময় নেই।', 'No times in this part.'),
        style: BookingType.meta(context)
            .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 3;
        const gap = TelemedTokens.spaceSM;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final row in rows)
              SizedBox(
                width: width,
                child: BookingSlotButton(
                  label: bookingClock(
                    _dhakaHour(row.$1),
                    _toDhaka(row.$1).minute,
                    language == AppLanguage.english,
                  ),
                  selected: row.$2 && chosen?.isAtSameMomentAs(row.$1) == true,
                  enabled: row.$2,
                  onTap: () => onTap(row.$1),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The chosen slot above the primary action.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.language,
    required this.slot,
    required this.minutes,
  });

  final AppLanguage language;
  final DateTime? slot;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = slot;
    if (chosen == null) {
      return Text(
        _authCopy(language, 'একটি সময় বেছে নিন।', 'Pick a time to continue.'),
        style: BookingType.meta(context)
            .copyWith(color: scheme.onSurfaceVariant),
      );
    }
    final dhaka = _toDhaka(chosen);
    return Row(
      children: [
        Icon(Icons.schedule, size: 20, color: scheme.primary),
        const SizedBox(width: TelemedTokens.spaceSM),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${bookingLongDate(dhaka, language == AppLanguage.english)}'
                      ' · ${bookingClock(dhaka.hour, dhaka.minute, language == AppLanguage.english)}',
                  style: BookingType.option(context)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      ' (${bookingDuration(minutes, language == AppLanguage.english)})',
                  style: BookingType.meta(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
