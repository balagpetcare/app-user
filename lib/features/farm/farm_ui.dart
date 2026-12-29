part of '../../main.dart';

/// Design tokens for the farm module (approved design v2, 2026-12-24).
class FarmPalette {
  const FarmPalette._();
  static const primary = Color(0xFF0B6B57);
  static const primaryDark = Color(0xFF084E40);
  static const light = Color(0xFFE3F4EC);
  static const accent = Color(0xFFF2A93B);
  static const ink = Color(0xFF14201B);
  static const muted = Color(0xFF586761);
  static const bg = Color(0xFFF4F6F4);
  static const border = Color(0xFFE1E7E3);
  static const warnInk = Color(0xFF8A5A00);
  static const warnBg = Color(0xFFFFF3DB);
  static const errorInk = Color(0xFFB3261E);
  static const errorBg = Color(0xFFFCE9E7);
  static const infoInk = Color(0xFF245B9E);
  static const infoBg = Color(0xFFE8F0FA);
  static const fieldBorder = Color(0xFFC9D3CE);
  static const softBg = Color(0xFFEDF1EF);
  static const softInk = Color(0xFF4A5953);
}

/// Chip tones used across the boards.
enum FarmTone { neutral, primary, warn, error, info, accent }

/// Language-aware copy + numeral rendering. The app never formats money or
/// dates it computed itself: those strings arrive from the server; only the
/// digit glyphs are localised here.
class FarmCopy {
  FarmCopy(this.language);
  final AppLanguage language;

  String call(String bn, String en) => _authCopy(language, bn, en);

  bool get bengali => language != AppLanguage.english;

  /// Server strings keep their digits in English; the design shows Bengali
  /// numerals, so the glyphs are swapped without touching the values.
  String digits(String value) {
    if (language == AppLanguage.english) return value;
    const map = '০১২৩৪৫৬৭৮৯';
    return value.replaceAllMapped(
      RegExp(r'[0-9]'),
      (m) => map[int.parse(m[0]!)],
    );
  }

  /// `2026-12-23` → "২৩ ডিসেম্বর"; the year is added when it is not this year.
  String date(String key) {
    final day = key.length >= 10
        ? DateTime.tryParse(key.substring(0, 10))
        : null;
    if (day == null) return digits(key);
    const bn = [
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', //
      'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
    ];
    const en = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final names = language == AppLanguage.english ? en : bn;
    final year = day.year == DateTime.now().year ? '' : ' ${day.year}';
    return digits('${day.day} ${names[day.month - 1]}$year');
  }

  String text(Object? value, [String fallback = '—']) {
    final s = value?.toString().trim() ?? '';
    return s.isEmpty ? fallback : digits(s);
  }
}

// ---------------------------------------------------------------- scaffolding

/// Page body: 16 px gutters, 12 px gaps, centred on wide screens.
class FarmBody extends StatelessWidget {
  const FarmBody({
    required this.children,
    this.padding,
    this.header,
    super.key,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final Widget? header;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: FarmPalette.bg,
    child: SafeArea(
      top: false,
      child: ListView(
        padding: padding ?? const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ?header,
          ...children.map(
            (w) =>
                Padding(padding: const EdgeInsets.only(bottom: 12), child: w),
          ),
        ],
      ),
    ),
  );
}

/// Standard farm screen: white header bar, body, optional sticky footer.
class FarmScaffold extends StatelessWidget {
  const FarmScaffold({
    required this.copy,
    required this.title,
    required this.children,
    this.subtitle,
    this.actions = const [],
    this.footer,
    this.onBack,
    this.leading,
    super.key,
  });

  final FarmCopy copy;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onBack;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: FarmPalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (onBack != null)
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  onPressed: onBack,
                  tooltip: copy('ফিরুন', 'Back'),
                  icon: const Icon(Icons.arrow_back, size: 24),
                  color: FarmPalette.ink,
                ),
              )
            else if (leading != null)
              leading!
            else
              const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 26 / 18,
                      fontWeight: FontWeight.w700,
                      color: FarmPalette.ink,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 18 / 12,
                        color: FarmPalette.muted,
                      ),
                    ),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: FarmPalette.bg,
      body: Column(
        children: [
          bar,
          Expanded(child: FarmBody(children: children)),
          if (footer != null)
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: FarmPalette.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: footer,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- content

class FarmCard extends StatelessWidget {
  const FarmCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.color = Colors.white,
    this.border = FarmPalette.border,
    this.radius = 16,
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color border;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      child: child,
    );
    // Cards hold InkWells (the health strip, list rows) that need a Material
    // ancestor of their own.
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              child: content,
            ),
    );
  }
}

class FarmChip extends StatelessWidget {
  const FarmChip({
    required this.label,
    this.icon,
    this.tone = FarmTone.neutral,
    super.key,
  });
  final String label;
  final IconData? icon;
  final FarmTone tone;

  static (Color fg, Color bg) colors(FarmTone tone) => switch (tone) {
    FarmTone.primary => (FarmPalette.primary, FarmPalette.light),
    FarmTone.warn => (FarmPalette.warnInk, FarmPalette.warnBg),
    FarmTone.error => (FarmPalette.errorInk, FarmPalette.errorBg),
    FarmTone.info => (FarmPalette.infoInk, FarmPalette.infoBg),
    FarmTone.accent => (const Color(0xFF7A4A00), const Color(0xFFFDF0D9)),
    FarmTone.neutral => (FarmPalette.softInk, FarmPalette.softBg),
  };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = colors(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: icon == null ? 9 : 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: fg),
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
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FarmSectionHead extends StatelessWidget {
  const FarmSectionHead({
    required this.title,
    this.action,
    this.onAction,
    super.key,
  });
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
            fontSize: 18,
            height: 26 / 18,
            fontWeight: FontWeight.w600,
            color: FarmPalette.ink,
          ),
        ),
      ),
      if (action != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: FarmPalette.primary,
            minimumSize: const Size(48, 40),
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

class FarmStat extends StatelessWidget {
  const FarmStat({
    required this.label,
    required this.value,
    this.note,
    this.icon,
    this.tone = FarmTone.neutral,
    this.onTap,
    super.key,
  });
  final String label;
  final String value;
  final String? note;
  final IconData? icon;
  final FarmTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = FarmChip.colors(tone);
    return FarmCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null)
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(icon, size: 15, color: fg),
                ),
              if (icon != null) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 18 / 12,
                    color: FarmPalette.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 22,
              height: 30 / 22,
              fontWeight: FontWeight.w700,
              color: FarmPalette.ink,
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                note!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 18 / 12,
                  color: FarmPalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FarmStatGrid extends StatelessWidget {
  const FarmStatGrid({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Tinted icon tile used by attention rows, quick actions and list rows.
class FarmIconTile extends StatelessWidget {
  const FarmIconTile({
    required this.icon,
    this.tone = FarmTone.neutral,
    this.size = 40,
    super.key,
  });
  final IconData icon;
  final FarmTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = FarmChip.colors(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: size * 0.5, color: fg),
    );
  }
}

class FarmRow extends StatelessWidget {
  const FarmRow({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => FarmCard(
    onTap: onTap,
    padding: padding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
                  height: 24 / 16,
                  fontWeight: FontWeight.w600,
                  color: FarmPalette.ink,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      color: FarmPalette.muted,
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

class FarmKeyValue extends StatelessWidget {
  const FarmKeyValue({
    required this.label,
    required this.value,
    this.tone,
    super.key,
  });
  final String label;
  final String value;
  final Color? tone;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Two per row leaves ~160 px per cell: there the fixed 132 px label column
    // squeezes the value into a wrap, so the label moves above it instead.
    builder: (context, constraints) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: constraints.maxWidth < 240
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_label(), const SizedBox(height: 2), _value()],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 132, child: _label()),
                Expanded(child: _value()),
              ],
            ),
    ),
  );

  Widget _label() => Text(
    label,
    style: const TextStyle(
      fontSize: 14,
      height: 20 / 14,
      color: FarmPalette.muted,
    ),
  );

  Widget _value() => Text(
    value,
    style: TextStyle(
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w600,
      color: tone ?? FarmPalette.ink,
    ),
  );
}

class FarmNotice extends StatelessWidget {
  const FarmNotice(
    this.message, {
    this.tone = FarmTone.info,
    this.icon = Icons.info_outline,
    super.key,
  });
  final String message;
  final FarmTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = FarmChip.colors(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 14,
                height: 20 / 14,
                color: fg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- inputs

class FarmButton extends StatelessWidget {
  const FarmButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.kind = FarmButtonKind.filled,
    this.expand = true,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final FarmButtonKind kind;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final (fg, bg, borderColor) = switch (kind) {
      FarmButtonKind.filled => (
        Colors.white,
        enabled ? FarmPalette.primary : const Color(0xFFDCE3DF),
        Colors.transparent,
      ),
      FarmButtonKind.outline => (
        enabled ? FarmPalette.primary : FarmPalette.muted,
        Colors.white,
        enabled ? const Color(0xFFB5CFC5) : FarmPalette.border,
      ),
      FarmButtonKind.ghost => (
        enabled ? FarmPalette.primary : FarmPalette.muted,
        Colors.transparent,
        Colors.transparent,
      ),
    };
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 20,
            color: kind == FarmButtonKind.filled && !enabled
                ? const Color(0xFF63716B)
                : fg,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              height: 22 / 15.5,
              fontWeight: FontWeight.w700,
              color: kind == FarmButtonKind.filled && !enabled
                  ? const Color(0xFF63716B)
                  : fg,
            ),
          ),
        ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor, width: 1.5),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

enum FarmButtonKind { filled, outline, ghost }

class FarmField extends StatelessWidget {
  const FarmField({
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.keyboard,
    this.obscure = false,
    this.maxLines = 1,
    this.suffix,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final TextInputType? keyboard;
  final bool obscure;
  final int maxLines;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            height: 18 / 12,
            color: FarmPalette.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          obscureText: obscure,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 16, color: FarmPalette.ink),
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffix,
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: _fieldBorder(FarmPalette.fieldBorder, 1),
            enabledBorder: _fieldBorder(FarmPalette.fieldBorder, 1),
            focusedBorder: _fieldBorder(FarmPalette.primary, 2),
          ),
        ),
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              helper!,
              style: const TextStyle(
                fontSize: 12,
                height: 18 / 12,
                color: FarmPalette.muted,
              ),
            ),
          ),
      ],
    ),
  );

  static OutlineInputBorder _fieldBorder(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Read-only key/value block that looks like a form field (design `.fld`).
class FarmReadField extends StatelessWidget {
  const FarmReadField({
    required this.label,
    required this.value,
    this.onTap,
    super.key,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: FarmPalette.fieldBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                height: 18 / 12,
                color: FarmPalette.muted,
              ),
            ),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                height: 24 / 16,
                fontWeight: FontWeight.w600,
                color: FarmPalette.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Horizontal filter chips (design: always icon + label).
class FarmFilters extends StatelessWidget {
  const FarmFilters({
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
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var i = 0; i < values.length; i++)
          Padding(
            padding: EdgeInsets.only(right: i == values.length - 1 ? 0 : 8),
            child: GestureDetector(
              onTap: () => onChanged(i),
              behavior: HitTestBehavior.opaque,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index ? FarmPalette.primary : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: i == index
                        ? FarmPalette.primary
                        : FarmPalette.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icons != null && i < icons!.length) ...[
                      Icon(
                        icons![i],
                        size: 16,
                        color: i == index ? Colors.white : FarmPalette.muted,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      values[i],
                      style: TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        fontWeight: FontWeight.w600,
                        color: i == index ? Colors.white : FarmPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Big choice tile used by the wizard/branch steps.
class FarmChoiceTile extends StatelessWidget {
  const FarmChoiceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.selected = false,
    this.onTap,
    this.trailing,
    super.key,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: selected ? const Color(0xFFF1FAF6) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? FarmPalette.primary : FarmPalette.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              FarmIconTile(icon: icon, tone: FarmTone.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 24 / 16,
                        fontWeight: FontWeight.w600,
                        color: FarmPalette.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    ),
  );
}

// --------------------------------------------------------------------- states

class FarmLoading extends StatelessWidget {
  const FarmLoading({this.label, super.key});
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const CircularProgressIndicator(color: FarmPalette.primary),
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              label!,
              style: const TextStyle(fontSize: 14, color: FarmPalette.muted),
            ),
          ),
      ],
    ),
  );
}

class FarmEmpty extends StatelessWidget {
  const FarmEmpty({
    required this.title,
    this.body,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.onAction,
    super.key,
  });
  final String title;
  final String? body;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => FarmCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    child: Column(
      children: [
        FarmIconTile(icon: icon, size: 48),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 24 / 16,
            fontWeight: FontWeight.w600,
            color: FarmPalette.ink,
          ),
        ),
        if (body != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              body!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 20 / 14,
                color: FarmPalette.muted,
              ),
            ),
          ),
        if (action != null) ...[
          const SizedBox(height: 16),
          FarmButton(
            label: action!,
            onPressed: onAction,
            kind: FarmButtonKind.outline,
            expand: false,
          ),
        ],
      ],
    ),
  );
}

class FarmErrorView extends StatelessWidget {
  const FarmErrorView({
    required this.copy,
    required this.onRetry,
    this.message,
    this.icon = Icons.wifi_off_rounded,
    super.key,
  });
  final FarmCopy copy;
  final VoidCallback onRetry;
  final String? message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return FarmCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          FarmIconTile(icon: icon, tone: FarmTone.error, size: 48),
          const SizedBox(height: 12),
          Text(
            copy('তথ্য আনা যায়নি', 'Could not load'),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: FarmPalette.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message ??
                copy(
                  'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
                  'Check the connection and try again.',
                ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 20 / 14,
              color: FarmPalette.muted,
            ),
          ),
          const SizedBox(height: 16),
          FarmButton(
            label: copy('আবার চেষ্টা করুন', 'Try again'),
            icon: Icons.refresh,
            onPressed: onRetry,
            kind: FarmButtonKind.outline,
            expand: false,
          ),
        ],
      ),
    );
  }
}

/// Async wrapper: loading → error → empty → content, in that order.
class FarmAsync<V> extends StatefulWidget {
  const FarmAsync({
    required this.copy,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.empty,
    super.key,
  });
  final FarmCopy copy;
  final Future<V> Function() load;
  final Widget Function(V value, VoidCallback reload) builder;
  final bool Function(V value)? isEmpty;
  final Widget? empty;

  @override
  State<FarmAsync<V>> createState() => FarmAsyncState<V>();
}

class FarmAsyncState<V> extends State<FarmAsync<V>> {
  late Future<V> _future;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  void reload() {
    if (!mounted) return;
    setState(() {
      _revision++;
      _future = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<V>(
    key: ValueKey(_revision),
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const FarmLoading();
      }
      if (snapshot.hasError) {
        final error = snapshot.error!;
        return FarmErrorView(
          copy: widget.copy,
          onRetry: reload,
          message: _farmLoadFail(error, widget.copy),
          // A server answer is not a dead connection, so it does not get the
          // crossed-out Wi-Fi icon.
          icon: error is ApiException && error.statusCode != null
              ? Icons.error_outline_rounded
              : Icons.wifi_off_rounded,
        );
      }
      final value = snapshot.data;
      if (value == null) {
        return FarmErrorView(copy: widget.copy, onRetry: reload);
      }
      if (widget.isEmpty?.call(value) == true) {
        return widget.empty ?? const SizedBox.shrink();
      }
      return widget.builder(value, reload);
    },
  );
}

/// Segmented progress used by the registration wizard.
class FarmStepBar extends StatelessWidget {
  const FarmStepBar({required this.current, required this.total, super.key});
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= total; i++)
        Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: i == total ? 0 : 6),
            decoration: BoxDecoration(
              color: i <= current ? FarmPalette.primary : FarmPalette.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
    ],
  );
}

/// Simple bar chart from server-supplied points (no client maths).
class FarmBarChart extends StatelessWidget {
  const FarmBarChart({
    required this.points,
    this.highlightLast = true,
    super.key,
  });

  /// Each entry is a value already normalised 0..1 by the server or, when the
  /// server sends only magnitudes, the caller passes absolute values and the
  /// chart normalises for display only.
  final List<({String label, double value})> points;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final maxValue = points
        .map((p) => p.value)
        .fold<double>(0, (a, b) => a > b ? a : b);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < points.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == points.length - 1 ? 0 : 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height:
                        4 +
                        (maxValue <= 0 ? 0 : 84 * points[i].value / maxValue),
                    decoration: BoxDecoration(
                      color: highlightLast && i == points.length - 1
                          ? FarmPalette.accent
                          : FarmPalette.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    points[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 18 / 12,
                      color: FarmPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
