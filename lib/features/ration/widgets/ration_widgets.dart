import 'package:material_ui/material_ui.dart';

import '../models/ration_models.dart';

typedef RationCopy = String Function(String bn, String en);

String rationBengaliNumber(dynamic value) {
  const digits = '০১২৩৪৫৬৭৮৯';
  return value.toString().replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => digits[int.parse(m[0]!)],
  );
}

abstract final class RationSpace {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24;
  static const double radius = 12, target = 48;
}

abstract final class RationColors {
  static const primary = Color(0xff0b6b57);
  static const primaryLight = Color(0xffd8f3e8);
  static const accent = Color(0xfff2a93b);
  static const canvas = Color(0xfff6f8f6);
  static const border = Color(0xffe3e9e5);
  static const muted = Color(0xff5d6b65);
  static const success = Color(0xff18794e);
  static const warning = Color(0xff8a5a00);
  static const warningBg = Color(0xfffff1d6);
  static const error = Color(0xffb3261e);
  static const errorBg = Color(0xfffbe4e2);
  static const info = Color(0xff245b9e);
  static const infoBg = Color(0xffe6eef8);
}

class RationTheme extends StatelessWidget {
  const RationTheme({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = dark
        ? theme.colorScheme
        : theme.colorScheme.copyWith(
            primary: RationColors.primary,
            onPrimary: const Color(0xffffffff),
            primaryContainer: RationColors.primaryLight,
            onPrimaryContainer: RationColors.primary,
            surface: const Color(0xffffffff),
            onSurface: const Color(0xff17211d),
            onSurfaceVariant: RationColors.muted,
            outlineVariant: RationColors.border,
          );
    return Theme(
      data: theme.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: dark
            ? theme.scaffoldBackgroundColor
            : RationColors.canvas,
        textTheme: theme.textTheme.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
      ),
      child: child,
    );
  }
}

class RationCard extends StatelessWidget {
  const RationCard({
    required this.child,
    this.selected = false,
    this.padding = const EdgeInsets.all(RationSpace.lg),
    super.key,
  });
  final Widget child;
  final bool selected;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RationSpace.radius),
        side: BorderSide(
          color: selected ? c.primary : c.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

enum RationButtonKind { primary, outline, text }

class RationButton extends StatelessWidget {
  const RationButton(
    this.label, {
    required this.onPressed,
    this.kind = RationButtonKind.primary,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final RationButtonKind kind;
  @override
  Widget build(BuildContext context) {
    final child = Text(label, textAlign: TextAlign.center);
    const size = Size(0, RationSpace.target);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(RationSpace.radius),
    );
    return switch (kind) {
      RationButtonKind.primary => FilledButton(
        style: FilledButton.styleFrom(minimumSize: size, shape: shape),
        onPressed: onPressed,
        child: child,
      ),
      RationButtonKind.outline => OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: size,
          shape: shape,
          foregroundColor: Theme.of(context).colorScheme.primary,
          side: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        onPressed: onPressed,
        child: child,
      ),
      RationButtonKind.text => TextButton(
        style: TextButton.styleFrom(minimumSize: size),
        onPressed: onPressed,
        child: child,
      ),
    };
  }
}

enum RationTone { success, warning, error, info, primary }

class RationStatus extends StatelessWidget {
  const RationStatus(
    this.label,
    this.icon, {
    this.tone = RationTone.primary,
    super.key,
  });
  final String label;
  final IconData icon;
  final RationTone tone;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark
        ? c.onSurface
        : switch (tone) {
            RationTone.success => RationColors.success,
            RationTone.warning => RationColors.warning,
            RationTone.error => RationColors.error,
            RationTone.info => RationColors.info,
            RationTone.primary => c.primary,
          };
    final bg = dark
        ? c.surfaceContainerHighest
        : switch (tone) {
            RationTone.success ||
            RationTone.primary => RationColors.primaryLight,
            RationTone.warning => RationColors.warningBg,
            RationTone.error => RationColors.errorBg,
            RationTone.info => RationColors.infoBg,
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class TierMark extends StatelessWidget {
  const TierMark(this.tier, {super.key});
  final RationTier tier;
  @override
  Widget build(BuildContext context) {
    final count = RationTier.values.indexOf(tier) + 1;
    final c = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        height: 20,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Container(
                width: 8,
                height: 8.0 + i * 6,
                decoration: BoxDecoration(
                  color: i < count ? c.primary : c.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String tierLabel(RationTier tier, RationCopy tr) => switch (tier) {
  RationTier.economy => tr('নিম্ন পুষ্টি', 'Low nutrition'),
  RationTier.balanced => tr('মধ্য পুষ্টি', 'Balanced nutrition'),
  RationTier.high => tr('উচ্চ পুষ্টি', 'High nutrition'),
};
String tierName(RationTier tier, RationCopy tr) => switch (tier) {
  RationTier.economy => tr('সাশ্রয়ী', 'Economy'),
  RationTier.balanced => tr('সুষম', 'Balanced'),
  RationTier.high => tr('উচ্চমান', 'High performance'),
};

class RationAnimalCard extends StatelessWidget {
  const RationAnimalCard({
    required this.name,
    required this.description,
    this.measuredAt,
    super.key,
  });
  final String name, description;
  final String? measuredAt;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return RationCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: t.colorScheme.primaryContainer,
            foregroundColor: t.colorScheme.onPrimaryContainer,
            child: const Icon(Icons.pets_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.textTheme.titleMedium),
                Text(
                  description,
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (measuredAt != null)
                  Text(measuredAt!, style: t.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RationStateCard extends StatelessWidget {
  const RationStateCard({
    required this.title,
    required this.message,
    required this.icon,
    this.tone = RationTone.info,
    this.action,
    this.actionLabel,
    super.key,
  });
  final String title, message;
  final IconData icon;
  final RationTone tone;
  final VoidCallback? action;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => RationCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RationStatus(title, icon, tone: tone),
        const SizedBox(height: 12),
        Text(message, style: Theme.of(context).textTheme.bodyLarge),
        if (action != null && actionLabel != null) ...[
          const SizedBox(height: 12),
          RationButton(
            actionLabel!,
            onPressed: action,
            kind: RationButtonKind.outline,
          ),
        ],
      ],
    ),
  );
}

class RationNoticeBar extends StatelessWidget {
  const RationNoticeBar(
    this.message, {
    this.icon = Icons.info_outline,
    super.key,
  });
  final String message;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? c.onSurface : RationColors.info;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? c.surfaceContainerHighest : RationColors.infoBg,
        borderRadius: BorderRadius.circular(RationSpace.radius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class RationLoading extends StatelessWidget {
  const RationLoading({super.key});
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: CircularProgressIndicator(),
    ),
  );
}

class RationProgress extends StatelessWidget {
  const RationProgress(this.step, {super.key});
  final int step;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: rationBengaliNumber('$step / 9'),
      child: Row(
        children: [
          for (var i = 1; i <= 9; i++) ...[
            if (i > 1) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i < step
                      ? c.primary
                      : i == step
                      ? RationColors.accent
                      : c.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
