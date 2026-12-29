import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Shared design system for the ration & farm v2 screens. Imported by both
/// `main.dart` (farm) and the standalone `ration` library.
class PdColors {
  const PdColors._();
  static const primary = Color(0xFF0B6B57);
  static const primaryDark = Color(0xFF084E40);
  static const light = Color(0xFFE3F4EC);
  static const accent = Color(0xFFF2A93B);
  static const ink = Color(0xFF14201B);
  static const muted = Color(0xFF586761);
  static const bg = Color(0xFFF4F6F4);
  static const line = Color(0xFFE1E7E3);
  static const fieldBorder = Color(0xFFC9D3CE);
  static const warnInk = Color(0xFF8A5A00);
  static const warnBg = Color(0xFFFFF3DB);
  static const errorInk = Color(0xFFB3261E);
  static const errorBg = Color(0xFFFCE9E7);
  static const infoInk = Color(0xFF245B9E);
  static const infoBg = Color(0xFFE8F0FA);
  static const okBar = Color(0xFF2F9A6B);
  static const lowBar = Color(0xFFC8443A);
  static const tagBg = Color(0xFFEEF2F0);
  static const tagInk = Color(0xFF33433C);
  static const rowLine = Color(0xFFEDF1EE);
  static const softBg = Color(0xFFEDF1EF);
  static const softInk = Color(0xFF4A5953);
  static const chipsBg = Color(0xFFE7ECE9);
  static const barBg = Color(0xFFE4EAE7);
  static const stepBg = Color(0xFFDDE4E0);
  static const offBg = Color(0xFFDCE3DF);
  static const offInk = Color(0xFF63716B);
  static const outlineBorder = Color(0xFFB5CFC5);
}

enum PdTone { ok, warn, error, info, neutral }

class PdToneColors {
  const PdToneColors(this.fg, this.bg);
  final Color fg;
  final Color bg;

  static PdToneColors of(PdTone tone) => switch (tone) {
    PdTone.ok => const PdToneColors(Color(0xFF0A5A49), PdColors.light),
    PdTone.warn => const PdToneColors(PdColors.warnInk, PdColors.warnBg),
    PdTone.error => const PdToneColors(PdColors.errorInk, PdColors.errorBg),
    PdTone.info => const PdToneColors(PdColors.infoInk, PdColors.infoBg),
    PdTone.neutral => const PdToneColors(PdColors.softInk, PdColors.softBg),
  };
}

/// Localises ASCII digits to Bengali ones, leaving everything else intact.
String pdDigits(String value, {bool bengali = true}) {
  if (!bengali) return value;
  const map = '০১২৩৪৫৬৭৮৯';
  return value.replaceAllMapped(RegExp(r'[0-9]'), (m) => map[int.parse(m[0]!)]);
}

/// Kilos to the farmer's unit: zero stays zero, under 1 kg → grams, under 1 g → "১ গ্রামের কম".
String pdAmount(double? kg, {bool bengali = true}) {
  final bn = bengali;
  if (kg == null || !kg.isFinite) {
    return bn ? 'তথ্য নেই' : 'No data';
  }
  if (kg <= 0) return bn ? '০ কেজি' : '0 kg';
  final grams = kg * 1000;
  if (kg >= 1) {
    final s = kg.toStringAsFixed(kg == kg.roundToDouble() ? 0 : 1);
    return '${pdDigits(s, bengali: bn)} ${bn ? 'কেজি' : 'kg'}';
  }
  if (grams < 1) return bn ? '১ গ্রামের কম' : 'under 1 g';
  final g = grams >= 10 ? grams.round().toString() : grams.toStringAsFixed(1);
  return '${pdDigits(g, bengali: bn)} ${bn ? 'গ্রাম' : 'g'}';
}

/// `2026-12-24` → "২৪ ডিসেম্বর" (year added only when it is not this year).
String pdDate(String key, {bool bengali = true}) {
  final day = key.length >= 10 ? DateTime.tryParse(key.substring(0, 10)) : null;
  if (day == null) return pdDigits(key, bengali: bengali);
  const bn = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', //
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];
  const en = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final names = bengali ? bn : en;
  final year = day.year == DateTime.now().year ? '' : ' ${day.year}';
  return pdDigits('${day.day} ${names[day.month - 1]}$year', bengali: bengali);
}

/// Loads an authenticated animal photo. `Image.network` cannot send the
/// bearer token, so every photo comes through this callback.
typedef PdPhotoLoader = Future<Uint8List?> Function(String path);

// ---------------------------------------------------------------- structure

class PdHeader extends StatelessWidget {
  const PdHeader({
    required this.title,
    this.subtitle,
    this.onBack,
    this.leading,
    this.actions = const [],
    super.key,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: PdColors.line)),
    ),
    child: SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              if (onBack != null)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    onPressed: onBack,
                    tooltip: 'ফিরুন',
                    icon: const Icon(Icons.arrow_back_rounded, size: 24),
                    color: PdColors.ink,
                  ),
                )
              else if (leading != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: leading,
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          height: 26 / 19,
                          fontWeight: FontWeight.w700,
                          color: PdColors.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 18 / 13,
                            color: PdColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    ),
  );
}

enum PdButtonKind { filled, outline, ghost }

class PdButton extends StatelessWidget {
  const PdButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.kind = PdButtonKind.filled,
    this.small = false,
    this.expand = true,
    this.busy = false,
    this.tint,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final PdButtonKind kind;
  final bool small;
  final bool expand;
  final bool busy;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final (fg, bg, border) = switch (kind) {
      PdButtonKind.filled => (
        enabled ? Colors.white : PdColors.offInk,
        enabled ? (tint ?? PdColors.primary) : PdColors.offBg,
        enabled ? (tint ?? PdColors.primary) : PdColors.offBg,
      ),
      PdButtonKind.outline => (
        enabled ? PdColors.primary : PdColors.offInk,
        Colors.white,
        enabled ? PdColors.outlineBorder : PdColors.line,
      ),
      PdButtonKind.ghost => (
        enabled ? PdColors.primary : PdColors.offInk,
        Colors.transparent,
        Colors.transparent,
      ),
    };
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: small ? 18 : 20, color: fg),
        if (busy || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: small ? 15 : 15.5,
              height: small ? 21 / 15 : 22 / 15.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ],
    );
    final radius = BorderRadius.circular(small ? 12 : 14);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: small ? 44 : 52),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: border,
            width: kind == PdButtonKind.filled ? 0 : 1.5,
          ),
        ),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

/// Sticky white footer below a page body. Honours SafeArea and the keyboard.
class PdStickyFooter extends StatelessWidget {
  const PdStickyFooter({required this.child, this.top, super.key});
  final Widget child;
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: PdColors.line)),
      ),
      padding: EdgeInsets.only(bottom: bottom > 0 ? bottom : 0),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (top != null) ...[top!, const SizedBox(height: 10)],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class PdCard extends StatelessWidget {
  const PdCard({
    required this.child,
    this.onTap,
    this.selected = false,
    this.flush = false,
    this.padding = const EdgeInsets.all(14),
    this.color = Colors.white,
    this.radius = 16,
    this.border = PdColors.line,
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final bool flush;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final content = Container(
      width: double.infinity,
      padding: flush ? EdgeInsets.zero : padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: r,
        border: Border.all(
          color: selected ? PdColors.primary : border,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: selected || flush ? Clip.antiAlias : Clip.none,
      child: child,
    );
    return Material(
      color: Colors.transparent,
      borderRadius: r,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, borderRadius: r, child: content),
    );
  }
}

/// The one search box: a white pill with the search glyph, used by the feed
/// library, the outside-animal check and the ration picker.
class PdSearchField extends StatelessWidget {
  const PdSearchField({
    required this.onChanged,
    required this.hint,
    this.controller,
    super.key,
  });
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 2,
        prefixIcon: const Icon(Icons.search_rounded, size: 22),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: border(PdColors.fieldBorder),
        enabledBorder: border(PdColors.fieldBorder),
        focusedBorder: border(PdColors.primary),
      ),
    );
  }
}

class PdTagChip extends StatelessWidget {
  const PdTagChip(this.tag, {super.key});
  final String tag;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: PdColors.tagBg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.sell_rounded, size: 13, color: PdColors.tagInk),
        const SizedBox(width: 4),
        Text(
          tag,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            height: 18 / 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            color: PdColors.tagInk,
          ),
        ),
      ],
    ),
  );
}

class PdStatusChip extends StatelessWidget {
  const PdStatusChip(
    this.label, {
    this.tone = PdTone.neutral,
    this.icon,
    super.key,
  });
  final String label;
  final PdTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = PdToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: colors.fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 20 / 13,
                fontWeight: FontWeight.w600,
                color: colors.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PdBanner extends StatelessWidget {
  const PdBanner({
    required this.message,
    this.tone = PdTone.info,
    this.icon,
    super.key,
  });
  final String message;
  final PdTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = PdToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ??
                switch (tone) {
                  PdTone.error => Icons.error_outline_rounded,
                  PdTone.warn => Icons.warning_amber_rounded,
                  _ => Icons.info_outline_rounded,
                },
            size: 20,
            color: colors.fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 14, height: 21 / 14, color: colors.fg),
            ),
          ),
        ],
      ),
    );
  }
}

class PdSteps extends StatelessWidget {
  const PdSteps({required this.current, required this.total, super.key});
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= total; i++) ...[
        if (i > 1) const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: i < current
                  ? PdColors.primary
                  : i == current
                  ? PdColors.accent
                  : PdColors.stepBg,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    ],
  );
}

class PdSegmented extends StatelessWidget {
  const PdSegmented({
    required this.values,
    required this.index,
    required this.onChanged,
    this.icons,
    super.key,
  });
  final List<String> values;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: PdColors.chipsBg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Container(
                  alignment: Alignment.center,
                  decoration: i == index
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x22000000),
                              blurRadius: 3,
                              offset: Offset(0, 1),
                            ),
                          ],
                        )
                      : null,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icons != null && i < icons!.length) ...[
                        Icon(
                          icons![i],
                          size: 16,
                          color: i == index
                              ? PdColors.primary
                              : PdColors.softInk,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          values[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 20 / 14.5,
                            fontWeight: FontWeight.w600,
                            color: i == index
                                ? PdColors.primary
                                : const Color(0xFF46554E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Pill-shaped selectable chip (design `.ch`).
class PdChoiceChip extends StatelessWidget {
  const PdChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 38),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? PdColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? PdColors.primary : const Color(0xFFCBD5D0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : PdColors.softInk,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : PdColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Large selectable card with a circle tick on the right (design `.cd.sel`).
class PdChoiceCard extends StatelessWidget {
  const PdChoiceCard({
    required this.title,
    this.subtitle,
    this.leading,
    this.selected = false,
    this.onTap,
    this.trailing,
    this.enabled = true,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : 0.5,
    child: PdCard(
      selected: selected,
      onTap: enabled ? onTap : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 23 / 16,
                    fontWeight: FontWeight.w700,
                    color: PdColors.ink,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    ),
  );
}

/// Black marker on a value bar: marker = the minimum the animal needs.
class PdNutrientBar extends StatelessWidget {
  const PdNutrientBar({
    required this.label,
    required this.code,
    required this.tone,
    this.valuePercent,
    this.minPercent,
    this.toneLabel,
    super.key,
  });
  final String label;
  final String code;
  final PdTone tone;

  /// Width of the filled part, 0..100. Null when the server sent no value.
  final double? valuePercent;

  /// Position of the black minimum marker, 0..100.
  final double? minPercent;
  final String? toneLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 6,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 23 / 16,
                        fontWeight: FontWeight.w600,
                        color: PdColors.ink,
                      ),
                    ),
                    Text(
                      code,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PdStatusChip(
                toneLabel ??
                    switch (tone) {
                      PdTone.ok => 'ঠিক আছে',
                      PdTone.error => 'কম',
                      PdTone.warn => 'বেশি',
                      _ => 'তথ্য নেই',
                    },
                tone: tone,
              ),
            ],
          ),
          const SizedBox(height: 7),
          if (valuePercent == null)
            const Text(
              'তথ্য নেই',
              style: TextStyle(fontSize: 13.5, color: PdColors.muted),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                double clamp(double v) =>
                    v.isFinite ? v.clamp(0, 100).toDouble() : 0;
                final value = clamp(valuePercent!);
                final min = minPercent == null ? null : clamp(minPercent!);
                return SizedBox(
                  height: 18,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: PdColors.barBg,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: value / 100,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: tone == PdTone.ok
                                ? PdColors.okBar
                                : PdColors.lowBar,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                      if (min != null)
                        Positioned(
                          left: (width * min / 100).clamp(0, width - 2),
                          top: 0,
                          bottom: 0,
                          child: Container(width: 2, color: PdColors.ink),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class PdAvatar extends StatelessWidget {
  const PdAvatar({
    this.photoUrl,
    this.loader,
    this.size = 60,
    this.radius,
    this.bytes,
    super.key,
  });
  final String? photoUrl;
  final PdPhotoLoader? loader;
  final double size;
  final double? radius;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? (size >= 80 ? 20 : 14));
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFDFE6E2),
        borderRadius: r,
      ),
      child: Icon(Icons.pets_rounded, size: size * 0.42, color: PdColors.muted),
    );
    final url = photoUrl?.trim() ?? '';
    if (bytes != null && bytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: r,
        child: Image.memory(
          bytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }
    if (url.isEmpty || loader == null) return fallback();
    return SizedBox(
      width: size,
      height: size,
      child: FutureBuilder<Uint8List?>(
        key: ValueKey(url),
        future: loader!(url),
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null || data.isEmpty) return fallback();
          return ClipRRect(
            borderRadius: r,
            child: Image.memory(
              data,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            ),
          );
        },
      ),
    );
  }
}

class PdAnimalTile extends StatelessWidget {
  const PdAnimalTile({
    required this.name,
    this.tag,
    this.meta,
    this.extra,
    this.photoUrl,
    this.loader,
    this.selected = false,
    this.onTap,
    this.trailing,
    this.leading,
    this.padding = const EdgeInsets.all(14),
    this.size = 60,
    super.key,
  });
  final String name;
  final String? tag;
  final String? meta;
  final String? extra;
  final String? photoUrl;
  final PdPhotoLoader? loader;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;
  final EdgeInsetsGeometry padding;
  final double size;

  @override
  Widget build(BuildContext context) => PdCard(
    selected: selected,
    onTap: onTap,
    padding: padding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        PdAvatar(photoUrl: photoUrl, loader: loader, size: size),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 23 / 16,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  if (tag != null && tag!.trim().isNotEmpty)
                    PdTagChip(tag!.trim()),
                ],
              ),
              if (meta != null && meta!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    meta!.trim(),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
                ),
              if (extra != null && extra!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    extra!.trim(),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

/// One row inside a flush card (design `.ln`).
class PdLineRow extends StatelessWidget {
  const PdLineRow({
    required this.label,
    this.note,
    this.value,
    this.leading,
    this.onTap,
    super.key,
  });
  final String label;
  final String? note;
  final String? value;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    height: 22 / 15.5,
                    fontWeight: FontWeight.w600,
                    color: PdColors.ink,
                  ),
                ),
                if (note != null)
                  Text(
                    note!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 8),
            Text(
              value!,
              style: const TextStyle(
                fontSize: 16,
                height: 23 / 16,
                fontWeight: FontWeight.w700,
                color: PdColors.ink,
              ),
            ),
          ],
        ],
      ),
    );
    return Material(
      color: Colors.transparent,
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}

class PdNotice extends StatelessWidget {
  const PdNotice({
    required this.title,
    required this.body,
    this.tone = PdTone.info,
    this.icon,
    super.key,
  });
  final String title;
  final String body;
  final PdTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = PdToneColors.of(tone);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline_rounded, size: 20, color: colors.fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    height: 22 / 15,
                    fontWeight: FontWeight.w700,
                    color: colors.fg,
                  ),
                ),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 14,
                    height: 21 / 14,
                    color: colors.fg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- states

class PdLoading extends StatelessWidget {
  const PdLoading({this.label, this.skeleton = true, super.key});
  final String? label;

  /// Design 38 draws the loading state as skeleton cards; a short inline wait
  /// (a recalculation under the form) uses the plain spinner instead.
  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    if (!skeleton) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const CircularProgressIndicator(color: PdColors.primary),
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  label!,
                  style: const TextStyle(fontSize: 14, color: PdColors.muted),
                ),
              ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < 3; i++)
          PdCard(
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: PdColors.line,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PdSkeletonBar(widthFactor: 0.6),
                      const SizedBox(height: 8),
                      _PdSkeletonBar(widthFactor: 0.85),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              label!,
              style: const TextStyle(fontSize: 14, color: PdColors.muted),
            ),
          ),
      ],
    );
  }
}

class _PdSkeletonBar extends StatelessWidget {
  const _PdSkeletonBar({required this.widthFactor});
  final double widthFactor;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: widthFactor,
    child: Container(
      height: 14,
      decoration: BoxDecoration(
        color: PdColors.line,
        borderRadius: BorderRadius.circular(7),
      ),
    ),
  );
}

class PdEmpty extends StatelessWidget {
  const PdEmpty({
    required this.title,
    this.body,
    this.icon = Icons.inbox_rounded,
    this.actionLabel,
    this.onAction,
    super.key,
  });
  final String title;
  final String? body;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final cardColor = dark ? scheme.surfaceContainer : Colors.white;
    final softBg = dark ? scheme.surfaceContainerHighest : PdColors.softBg;
    final softInk = dark ? scheme.onSurfaceVariant : PdColors.softInk;
    final ink = dark ? scheme.onSurface : PdColors.ink;
    final muted = dark ? scheme.onSurfaceVariant : PdColors.muted;
    return PdCard(
      color: cardColor,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: softBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 24, color: softInk),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 24 / 16,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          if (body != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                body!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 20 / 14, color: muted),
              ),
            ),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            PdButton(
              label: actionLabel!,
              onPressed: onAction,
              kind: PdButtonKind.outline,
              small: true,
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}

class PdError extends StatelessWidget {
  const PdError({
    this.title = 'তথ্য আনা যায়নি',
    this.message = 'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
    required this.onRetry,
    this.retryLabel = 'আবার চেষ্টা করুন',
    super.key,
  });
  final String title;
  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) => PdEmpty(
    title: title,
    body: message,
    icon: Icons.wifi_off_rounded,
    actionLabel: retryLabel,
    onAction: onRetry,
  );
}

/// Bottom sheet with the design's 24 px top corners and drag handle.
Future<T?> showPdSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0xA80F1A16),
  builder: (context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFC4CEC9),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: builder(context),
            ),
          ),
        ],
      ),
    ),
  ),
);

/// Small tinted square icon (design `.tile`, 44 px, radius 13).
class PdIconTile extends StatelessWidget {
  const PdIconTile({
    required this.icon,
    this.tone = PdTone.neutral,
    this.size = 44,
    super.key,
  });
  final IconData icon;
  final PdTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = PdToneColors.of(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: size * 0.5, color: colors.fg),
    );
  }
}

class PdSectionTitle extends StatelessWidget {
  const PdSectionTitle(this.title, {this.action, this.onAction, super.key});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            height: 24 / 17,
            fontWeight: FontWeight.w700,
            color: PdColors.ink,
          ),
        ),
      ),
      if (action != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: PdColors.primary,
            minimumSize: const Size(48, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text(
            action!,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
    ],
  );
}

/// Centred, scrollable page body with 16 px gutters and 12 px gaps.
class PdBody extends StatelessWidget {
  const PdBody({
    required this.children,
    this.padding,
    this.controller,
    super.key,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PdColors.bg,
    child: ListView(
      controller: controller,
      padding: padding ?? const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          children[i],
        ],
      ],
    ),
  );
}

/// Complete page frame: header, scrollable body, sticky footer.
class PdPage extends StatelessWidget {
  const PdPage({
    required this.title,
    required this.children,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.footer,
    this.actionsOnHeader = const [],
    this.loading = false,
    this.bottomInset = false,
    super.key,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? footer;
  final List<Widget> children;
  final List<Widget> actions;
  final List<Widget> actionsOnHeader;
  final bool loading;
  final bool bottomInset;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    resizeToAvoidBottomInset: true,
    body: Column(
      children: [
        PdHeader(
          title: title,
          subtitle: subtitle,
          onBack:
              onBack ??
              (Navigator.of(context).canPop()
                  ? () => Navigator.of(context).pop()
                  : null),
          actions: actionsOnHeader,
        ),
        if (loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: PdBody(children: children)),
        if (footer != null) ?footer,
        if (actions.isNotEmpty)
          PdStickyFooter(child: Column(children: actions)),
      ],
    ),
  );
}
