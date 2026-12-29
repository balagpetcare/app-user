/// Numbers, money, dates and times as the shop prints them.
///
/// Bangladesh is a fixed +06:00 offset with no daylight saving, so every clock below is the
/// device clock moved to Dhaka once, here, instead of in each widget.
library;

const String _digits = '০১২৩৪৫৬৭৮৯';
const Duration _dhaka = Duration(hours: 6);

const List<String> _monthsBn = [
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

const List<String> _monthsEn = [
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

/// `1234` → `১,২৩৪`. English keeps the same grouping.
/// `1234` → `১,২৩৪`. English keeps the same grouping. A year, a clock or a date is passed with
/// `group: false`, because `২,০২৬` is not a year anyone writes.
String shopNumber(Object? value, {bool bengali = true, bool group = true}) {
  final text = switch (value) {
    null => '0',
    final num n => _trimZeros(n),
    _ => value.toString(),
  };
  var out = text;
  if (group && RegExp(r'^-?\d+(\.\d+)?$').hasMatch(text)) {
    final parts = text.split('.');
    final whole = parts.first;
    final negative = whole.startsWith('-');
    final digits = negative ? whole.substring(1) : whole;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i += 1) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    final grouped = '${negative ? '-' : ''}$buffer';
    out = parts.length > 1 ? '$grouped.${parts[1]}' : grouped;
  }
  return bengali
      ? out.replaceAllMapped(RegExp(r'[0-9]'), (m) => _digits[int.parse(m[0]!)])
      : out;
}

String _trimZeros(num value) {
  if (value is int) return '$value';
  final fixed = value.toStringAsFixed(value.abs() % 1 == 0 ? 0 : 2);
  return fixed;
}

/// `৳ ১,২৩৪` with a hard space, so a price never wraps between the sign and the number.
String shopTaka(num? value, {bool bengali = true}) =>
    '৳\u00A0${shopNumber(value ?? 0, bengali: bengali)}';

/// The clock in Dhaka, whatever the device is set to.
DateTime shopDhaka(DateTime when) => when.toUtc().add(_dhaka);

/// `২৩ ডিসেম্বর ২০২৬`
String shopDate(DateTime? when, {bool bengali = true, bool withTime = false}) {
  if (when == null) return '—';
  final d = shopDhaka(when);
  final month = bengali ? _monthsBn[d.month - 1] : _monthsEn[d.month - 1];
  final day = shopNumber(d.day, bengali: bengali, group: false);
  final year = shopNumber(d.year, bengali: bengali, group: false);
  final date = bengali ? '$day $month $year' : '$month $day, $year';
  return withTime ? '$date · ${shopTime(when, bengali: bengali)}' : date;
}

/// `২৩ ডিসেম্বর` — the day and the month, for a card that does not need the year.
String shopDayMonth(DateTime? when, {bool bengali = true}) {
  if (when == null) return '—';
  final d = shopDhaka(when);
  final month = bengali ? _monthsBn[d.month - 1] : _monthsEn[d.month - 1];
  final day = shopNumber(d.day, bengali: bengali, group: false);
  return bengali ? '$day $month' : '$month $day';
}

/// `২৩/১২/২৬`
String shopDateShort(DateTime? when, {bool bengali = true}) {
  if (when == null) return '—';
  final d = shopDhaka(when);
  final day = d.day.toString().padLeft(2, '0');
  final month = d.month.toString().padLeft(2, '0');
  final year = (d.year % 100).toString().padLeft(2, '0');
  return shopNumber('$day/$month/$year', bengali: bengali);
}

/// `বিকাল ৪:০৫` — a 12-hour clock with the part of the day in front, as it is spoken.
String shopTime(DateTime? when, {bool bengali = true}) {
  if (when == null) return '—';
  final d = shopDhaka(when);
  final hour24 = d.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final period = shopDayPart(hour24, bengali: bengali);
  final clock = shopNumber('$hour12:$minute', bengali: bengali);
  return bengali ? '$period $clock' : '$clock ${_periodEn(hour24)}';
}

/// সকাল before noon, then দুপুর, বিকাল, সন্ধ্যা and রাত, the way a shopkeeper says them.
String shopDayPart(int hour24, {bool bengali = true}) {
  if (bengali) {
    if (hour24 < 6) return 'রাত';
    if (hour24 < 12) return 'সকাল';
    if (hour24 < 15) return 'দুপুর';
    if (hour24 < 18) return 'বিকাল';
    if (hour24 < 20) return 'সন্ধ্যা';
    return 'রাত';
  }
  return _periodEn(hour24);
}

String _periodEn(int hour24) {
  if (hour24 < 12) return 'AM';
  return 'PM';
}

/// `আজ`, `গতকাল`, `৩ দিন আগে`, else the date. Used for a comparison row's last check.
String shopAgo(DateTime? when, {bool bengali = true, DateTime? now}) {
  if (when == null) return '—';
  final today = shopDhaka(now ?? DateTime.now());
  final then = shopDhaka(when);
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(then.year, then.month, then.day)).inDays;
  if (days <= 0) return bengali ? 'আজ' : 'today';
  if (days == 1) return bengali ? 'গতকাল' : 'yesterday';
  if (days < 30) {
    return bengali ? '${shopNumber(days)} দিন আগে' : '$days days ago';
  }
  return shopDate(when, bengali: bengali);
}

/// `৪.৫` with one decimal, for a star average.
String shopRating(double average, {bool bengali = true}) =>
    shopNumber(average.toStringAsFixed(1), bengali: bengali);

/// A percentage, already rounded. `12.5` → `১২.৫%`.
String shopPercent(double value, {bool bengali = true}) =>
    '${shopNumber(value.toStringAsFixed(value % 1 == 0 ? 0 : 1), bengali: bengali)}%';
