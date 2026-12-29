part of '../../main.dart';

/// Sizes the shared token set does not define. Colours, radii and spacing come
/// from [TelemedTokens]; only heights, thumbnail edges and sheet geometry live
/// here so the seven booking artboards can be matched without new colour tokens.
abstract final class BookingMetrics {
  static const double headerHeight = 64;
  static const double primaryActionHeight = 52;
  static const double fieldHeight = 48;
  static const double rowHeight = 44;
  static const double chipHeight = 36;
  static const double slotHeight = 44;
  static const double dateCardWidth = 60;

  /// The artboard's 84-point square assumes a one-line label; real Bengali
  /// labels ("অন্যান্য পোষা প্রাণী") wrap at four-up and clipped it by 18
  /// points, so the tile reserves its two label lines instead.
  static double speciesTileHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(2 * 14 * 1.5) +
      speciesCircle +
      TelemedTokens.spaceXS +
      TelemedTokens.spaceLG;
  static const double speciesCircle = 40;
  static const double pickerThumb = 64;
  static const double rowThumb = 48;
  static const double birdThumb = 44;
  static const double detailsPhoto = 72;
  static const double selectedThumb = 64;

  /// The animal picker uses a bottom sheet up to and including this many
  /// animals and the full screen above it.
  static const int sheetAnimalLimit = 8;

  /// 640 of 844 on the artboard.
  static const double sheetHeightFactor = 0.76;

  /// The artboard's date card is 76 tall, which is exactly three 1.5-height
  /// lines plus its padding at 1.0 scale and clips at 1.3. The strip is sized
  /// from the three lines the card actually draws instead.
  static double dateStripHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(66) + TelemedTokens.spaceSM * 2;

  static const EdgeInsets pagePadding = EdgeInsets.all(TelemedTokens.spaceLG);

  /// The artboard's 28-point bottom padding is the gesture area, so it is a
  /// SafeArea minimum rather than a plain inset.
  static const EdgeInsets footerPadding = EdgeInsets.fromLTRB(
    TelemedTokens.spaceLG,
    TelemedTokens.spaceMD,
    TelemedTokens.spaceLG,
    0,
  );
  static const double footerBottomInset = 28;
  static const EdgeInsets sheetPadding = EdgeInsets.fromLTRB(20, 12, 20, 0);
  static const EdgeInsets sheetFooterPadding = EdgeInsets.fromLTRB(
    20,
    TelemedTokens.spaceMD,
    20,
    0,
  );
}

/// Feature-local type ramp mapped onto the Material 3 theme. Bengali needs at
/// least 1.5 line height, so no style here goes below it.
abstract final class BookingType {
  static TextStyle headerTitle(BuildContext context) =>
      _bookingBase(context).titleMedium!
          .copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.5);

  static TextStyle headerSubtitle(BuildContext context) =>
      _bookingBase(context).bodySmall!.copyWith(fontSize: 12, height: 1.5);

  static TextStyle sectionTitle(BuildContext context) =>
      _bookingBase(context).titleMedium!
          .copyWith(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5);

  static TextStyle cardTitle(BuildContext context) =>
      _bookingBase(context).titleMedium!
          .copyWith(fontSize: 16, fontWeight: FontWeight.w700, height: 1.5);

  static TextStyle body(BuildContext context) =>
      _bookingBase(context).bodyMedium!.copyWith(height: 1.5);

  static TextStyle meta(BuildContext context) =>
      _bookingBase(context).bodySmall!.copyWith(fontSize: 13, height: 1.5);

  static TextStyle tiny(BuildContext context) =>
      _bookingBase(context).bodySmall!.copyWith(fontSize: 12, height: 1.5);

  static TextStyle option(BuildContext context) =>
      _bookingBase(context).bodyMedium!
          .copyWith(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5);

  static TextStyle slot(BuildContext context) =>
      _bookingBase(context).bodyMedium!
          .copyWith(fontSize: 15, fontWeight: FontWeight.w500, height: 1.5);

  static TextStyle money(BuildContext context) =>
      _bookingBase(context).titleMedium!.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: Theme.of(context).colorScheme.primary,
      );

  static TextStyle action(BuildContext context) =>
      _bookingBase(context).titleMedium!
          .copyWith(fontSize: 16, fontWeight: FontWeight.w700, height: 1.5);

  static TextTheme _bookingBase(BuildContext context) =>
      Theme.of(context).textTheme;
}

/// Bengali digits and thousands separators for every amount on these screens.
String bookingMoney(Object? value, bool english) {
  final raw = value is num ? value : num.tryParse('${value ?? ''}');
  if (raw == null || raw.isNaN) return '—';
  final fixed = raw == raw.roundToDouble()
      ? raw.toStringAsFixed(0)
      : raw.toStringAsFixed(2);
  return _numLabel(_bookingThousands(fixed), english);
}

String _bookingThousands(String digits) {
  // A negative amount keeps its sign in front of the grouped digits; without
  // this the sign is treated as a digit and the comma lands before it
  // ("-,800" instead of "-800").
  final negative = digits.startsWith('-');
  final unsigned = negative ? digits.substring(1) : digits;
  final dot = unsigned.indexOf('.');
  final whole = dot < 0 ? unsigned : unsigned.substring(0, dot);
  final tail = dot < 0 ? '' : unsigned.substring(dot);
  final buffer = StringBuffer(negative ? '-' : '');
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  return '$buffer$tail';
}

const _bookingBnMonths = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];
const _bookingEnMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _bookingBnWeekdays = [
  'রবিবার',
  'সোমবার',
  'মঙ্গলবার',
  'বুধবার',
  'বৃহস্পতিবার',
  'শুক্রবার',
  'শনিবার',
];
const _bookingBnWeekdaysShort = [
  'রবি',
  'সোম',
  'মঙ্গল',
  'বুধ',
  'বৃহ',
  'শুক্র',
  'শনি',
];
const _bookingEnWeekdays = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];
const _bookingEnWeekdaysShort = [
  'Sun',
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
];

/// Dhaka calendar month and year, for the date strip heading.
String bookingMonthLabel(DateTime dhaka, bool english) =>
    '${(english ? _bookingEnMonths : _bookingBnMonths)[dhaka.month - 1]} '
    '${_numLabel(dhaka.year, english)}';

String bookingShortWeekday(DateTime dhaka, bool english) => (english
    ? _bookingEnWeekdaysShort
    : _bookingBnWeekdaysShort)[dhaka.weekday % 7];

/// "বুধবার, ২৩ ডিসেম্বর" — the footer summary of the chosen slot.
String bookingLongDate(DateTime dhaka, bool english) {
  final month = (english
      ? _bookingEnMonths
      : _bookingBnMonths)[dhaka.month - 1];
  if (english) {
    return '${_bookingEnWeekdays[dhaka.weekday % 7]}, ${dhaka.day} $month';
  }
  return '${_bookingBnWeekdays[dhaka.weekday % 7]}, '
      '${_numLabel(dhaka.day, false)} $month';
}

/// Slot time in the app's two registers: 24-hour Bengali digits, 12-hour
/// English with a meridiem.
String bookingClock(int hour, int minute, bool english) {
  if (!english) {
    return _numLabel(
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
      false,
    );
  }
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';
}

String bookingDuration(int minutes, bool english) =>
    english ? '$minutes minutes' : '${_numLabel(minutes, false)} মিনিট';

const _bookingSexLabels = {
  'MALE': ('পুরুষ', 'Male'),
  'FEMALE': ('স্ত্রী', 'Female'),
  'UNKNOWN': ('জানি না', 'Unknown'),
};

String bookingSexLabel(String? sex, bool english) {
  final row = _bookingSexLabels[sex] ?? _bookingSexLabels['UNKNOWN']!;
  return english ? row.$2 : row.$1;
}

String bookingAgeLabel(int? months, bool english) {
  if (months == null) return bookingSexLabel('UNKNOWN', english);
  return english ? '$months months' : '${_numLabel(months, false)} মাস';
}

/// The three Sri Lankan-style day parts the artboard groups slots into.
enum BookingDayPart { morning, noon, evening }

BookingDayPart bookingDayPartOf(int hour) => hour < 12
    ? BookingDayPart.morning
    : hour < 16
    ? BookingDayPart.noon
    : BookingDayPart.evening;

String bookingDayPartLabel(BookingDayPart part, bool english) => switch (part) {
  BookingDayPart.morning => english ? 'Morning' : 'সকাল',
  BookingDayPart.noon => english ? 'Noon' : 'দুপুর',
  BookingDayPart.evening =>
    english ? 'Afternoon and evening' : 'বিকাল ও সন্ধ্যা',
};

/// Show/hide a value slot button beside the primary action.
class BookingPrimaryAction extends StatelessWidget {
  const BookingPrimaryAction({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: BookingMetrics.primaryActionHeight,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TelemedTokens.radiusCard),
        ),
        textStyle: BookingType.action(context),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18),
            const SizedBox(width: TelemedTokens.spaceSM),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The 64-point header every booking artboard uses: back or close affordance,
/// a title, an optional step line, and an optional trailing action.
class BookingHeader extends StatelessWidget implements PreferredSizeWidget {
  const BookingHeader({
    required this.language,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    super.key,
  });
  final AppLanguage language;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(BookingMetrics.headerHeight);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: BookingMetrics.headerHeight,
            child: Row(
              children: [
                if (onBack != null)
                  IconButton(
                    onPressed: onBack,
                    tooltip: _authCopy(language, 'ফিরে যান', 'Back'),
                    icon: Icon(
                      Icons.arrow_back,
                      size: 24,
                      color: scheme.onSurface,
                    ),
                  )
                else
                  const SizedBox(width: TelemedTokens.spaceLG),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookingType.headerTitle(context)
                            .copyWith(color: scheme.onSurface),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookingType.headerSubtitle(context)
                              .copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                ?trailing,
                const SizedBox(width: TelemedTokens.spaceSM),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Section heading shared by the booking surfaces.
class BookingSectionTitle extends StatelessWidget {
  const BookingSectionTitle(this.title, {this.trailing, super.key});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: TelemedTokens.spaceSM),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: Text(title, style: BookingType.sectionTitle(context))),
        ?trailing,
      ],
    ),
  );
}
