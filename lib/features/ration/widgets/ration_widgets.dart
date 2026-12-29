import 'package:material_ui/material_ui.dart';

import '../../pd_ui/pd_ui.dart';
import '../models/ration_models.dart';

typedef RationCopy = String Function(String bn, String en);

/// True when the farm's chosen language is Bengali.
bool rationIsBn(RationCopy tr) => tr('বাংলা', 'English') == 'বাংলা';

String rationBengaliNumber(dynamic value) =>
    value == null ? '—' : pdDigits('$value');

/// Colours the older ration screens and the preview harness still name.
class RationColors {
  const RationColors._();
  static const primary = PdColors.primary;
  static const light = PdColors.light;
  static const ink = PdColors.ink;
  static const muted = PdColors.muted;
  static const line = PdColors.line;
  static const success = PdColors.okBar;
  static const warning = PdColors.warnInk;
  static const error = PdColors.errorInk;
}

class RationTheme extends StatelessWidget {
  const RationTheme({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: RationColors.primary),
      ),
      child: child,
    );
  }
}

class RationCard extends StatelessWidget {
  const RationCard({
    required this.child,
    this.selected = false,
    this.padding = const EdgeInsets.all(14),
    super.key,
  });
  final Widget child;
  final bool selected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => PdCard(
    selected: selected,
    padding: padding,
    // ListTiles inside a ration card need their own Material (PdCard paints a
    // coloured Container).
    child: Material(type: MaterialType.transparency, child: child),
  );
}

enum RationButtonKind { primary, outline, text }

class RationButton extends StatelessWidget {
  const RationButton(
    this.label, {
    this.kind = RationButtonKind.primary,
    this.onPressed,
    super.key,
  });
  final String label;
  final RationButtonKind kind;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => PdButton(
    label: label,
    kind: switch (kind) {
      RationButtonKind.primary => PdButtonKind.filled,
      RationButtonKind.outline => PdButtonKind.outline,
      RationButtonKind.text => PdButtonKind.ghost,
    },
    onPressed: onPressed,
  );
}

enum RationTone { success, warning, error, info, neutral }

class RationStatus extends StatelessWidget {
  const RationStatus(
    this.label,
    this.icon, {
    this.tone = RationTone.neutral,
    super.key,
  });
  final String label;
  final IconData icon;
  final RationTone tone;

  @override
  Widget build(BuildContext context) => PdStatusChip(
    label,
    icon: icon,
    tone: switch (tone) {
      RationTone.success => PdTone.ok,
      RationTone.warning => PdTone.warn,
      RationTone.error => PdTone.error,
      RationTone.info => PdTone.info,
      RationTone.neutral => PdTone.neutral,
    },
  );
}

/// Bars that mark how rich a tier is.
class TierMark extends StatelessWidget {
  const TierMark(this.tier, {super.key});
  final RationTier tier;

  @override
  Widget build(BuildContext context) {
    final filled = switch (tier) {
      RationTier.economy => 1,
      RationTier.balanced => 2,
      RationTier.high => 3,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              width: 18,
              height: 6,
              decoration: BoxDecoration(
                color: i < filled ? RationColors.primary : PdColors.barBg,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }
}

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
  Widget build(BuildContext context) => PdCard(
    child: Row(
      children: [
        const PdAvatar(),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: PdColors.muted,
                ),
              ),
              if (measuredAt != null)
                Text(
                  measuredAt!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 20 / 13.5,
                    color: PdColors.muted,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class RationStateCard extends StatelessWidget {
  const RationStateCard({
    required this.title,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.tone = RationTone.neutral,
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
  Widget build(BuildContext context) => PdCard(
    child: Column(
      children: [
        PdIconTile(
          icon: icon,
          tone: switch (tone) {
            RationTone.success => PdTone.ok,
            RationTone.warning => PdTone.warn,
            RationTone.error => PdTone.error,
            RationTone.info => PdTone.info,
            RationTone.neutral => PdTone.neutral,
          },
          size: 48,
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 24 / 16,
            fontWeight: FontWeight.w700,
            color: PdColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            height: 20 / 14,
            color: PdColors.muted,
          ),
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: 14),
          PdButton(
            label: actionLabel!,
            onPressed: action,
            kind: PdButtonKind.outline,
            small: true,
            expand: false,
          ),
        ],
      ],
    ),
  );
}

class RationNoticeBar extends StatelessWidget {
  const RationNoticeBar(this.message, {this.tone = PdTone.info, super.key});
  final String message;
  final PdTone tone;

  @override
  Widget build(BuildContext context) => PdBanner(message: message, tone: tone);
}

class RationLoading extends StatelessWidget {
  const RationLoading({super.key});

  @override
  Widget build(BuildContext context) => const PdLoading();
}

class RationProgress extends StatelessWidget {
  const RationProgress({required this.current, required this.total, super.key});
  final int current, total;

  @override
  Widget build(BuildContext context) => PdSteps(current: current, total: total);
}

// ------------------------------------------------------------ shared wording

String tierLabel(RationTier tier, RationCopy tr) => switch (tier) {
  RationTier.economy => tr('কম খরচের', 'Low cost'),
  RationTier.balanced => tr('মাঝারি', 'Medium'),
  RationTier.high => tr('বেশি পুষ্টির', 'High nutrition'),
};

String tierName(RationTier tier, RationCopy tr) => switch (tier) {
  RationTier.economy => tr('খরচ সবচেয়ে কম', 'Lowest cost'),
  RationTier.balanced => tr('সুষম', 'Balanced'),
  RationTier.high => tr('বেশি পুষ্টি', 'High nutrition'),
};

String tierTitle(RationTier tier, RationCopy tr) => tierLabel(tier, tr);

String tierNote(RationTier tier, RationCopy tr) => switch (tier) {
  RationTier.economy => tr(
    'চাহিদা মেটে, খরচ সবচেয়ে কম',
    'Meets needs at the lowest cost',
  ),
  RationTier.balanced => tr(
    'ঘাস-খড় বেশি, পেটের জন্য আরামদায়ক',
    'More roughage, easy on the rumen',
  ),
  RationTier.high => tr(
    'দানাদার বেশি, ধীরে শুরু করতে হয়',
    'More concentrate, start slowly',
  ),
};

// ------------------------------------------------------------ design v2 bits

String rationSex(Json animal, RationCopy tr) => switch (textOf(animal['sex'])) {
  'MALE' => tr('ষাঁড়', 'Bull'),
  'FEMALE' => tr('গাই', 'Cow'),
  _ => '',
};

String rationAge(Json animal, RationCopy tr) {
  final months = numberOf(animal['ageMonths'])?.round();
  if (months == null || months < 0) return '';
  final n = pdDigits('$months', bengali: rationIsBn(tr));
  return tr('$n মাস', '$n months');
}

String rationBreed(Json animal, RationCopy tr) {
  final breed = objectOf(animal['breed']);
  final bn = rationIsBn(tr);
  return (bn ? textOf(breed['labelBn']) : textOf(breed['labelEn'])) ??
      textOf(animal['breedNote']) ??
      '';
}

/// "ষাঁড় · ৩২ মাস · সংকর" — only the parts the server sent.
String rationAnimalMeta(Json animal, RationCopy tr) => [
  rationSex(animal, tr),
  rationAge(animal, tr),
  rationBreed(animal, tr),
].where((v) => v.trim().isNotEmpty).join(' · ');

String rationAnimalTag(Json animal) =>
    textOf(animal['tagNumber'])?.trim() ?? '';

String? rationPhotoUrl(Json animal) {
  for (final photo in objectsOf(animal['photos'])) {
    final url = textOf(photo['url']);
    if (url != null && url.trim().isNotEmpty) return url;
  }
  return null;
}

String rationWeightDate(Json? weight, RationCopy tr) {
  final at = textOf(weight?['measuredAt']);
  return at == null ? '' : pdDate(at, bengali: rationIsBn(tr));
}

String? rationWeightStale(Json? weight, RationCopy tr) {
  if (textOf(weight?['status']) != 'STALE') return null;
  final days = numberOf(weight?['ageDays'])?.round();
  if (days == null) {
    return tr('ওজন পুরোনো, আবার মাপুন', 'Weight is old, measure again');
  }
  final n = pdDigits('$days', bengali: rationIsBn(tr));
  return tr(
    'ওজন $n দিনের পুরোনো, আবার মাপুন',
    'Weight is $n days old, measure again',
  );
}

/// Chip text for the weight card: "আজ মাপা হয়েছে" only when the server says
/// the measurement is from today.
String rationWeightChip(Json? weight, RationCopy tr) {
  final status = textOf(weight?['status']);
  if (status == null) return tr('ওজন নেই', 'No weight');
  final days = numberOf(weight?['ageDays'])?.round();
  if (days == 0) return tr('আজ মাপা হয়েছে', 'Measured today');
  if (status == 'STALE') return tr('পুরোনো ওজন', 'Old weight');
  final date = rationWeightDate(weight, tr);
  return date.isEmpty ? tr('মাপা আছে', 'Measured') : date;
}

/// Animal card: photo, name, tag, meta and the measured weight when known.
class RationAnimalTile extends StatelessWidget {
  const RationAnimalTile({
    required this.animal,
    required this.tr,
    this.weight,
    this.loader,
    this.selected = false,
    this.onTap,
    this.trailing,
    super.key,
  });
  final Json animal;
  final RationCopy tr;
  final Json? weight;
  final PdPhotoLoader? loader;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final kg = numberOf(weight?['kg']);
    final date = rationWeightDate(weight, tr);
    final line = kg == null
        ? null
        : '${tr('ওজন ', 'Weight ')}${pdAmount(kg, bengali: rationIsBn(tr))}'
              '${date.isEmpty ? '' : ' · $date'}';
    return PdAnimalTile(
      name: textOf(animal['name']) ?? rationAnimalTag(animal),
      tag: rationAnimalTag(animal),
      meta: rationAnimalMeta(animal, tr),
      extra: rationWeightStale(weight, tr) ?? line,
      photoUrl: rationPhotoUrl(animal),
      loader: loader,
      selected: selected,
      onTap: onTap,
      trailing: trailing,
    );
  }
}

/// Step label ("ধাপ ৩ / ৫") and the five-part bar above a wizard step.
class RationStepHead extends StatelessWidget {
  const RationStepHead({
    required this.title,
    required this.step,
    required this.tr,
    this.total = 5,
    super.key,
  });
  final String title;
  final int step, total;
  final RationCopy tr;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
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
          const SizedBox(width: 8),
          Text(
            tr(
              'ধাপ ${pdDigits('$step', bengali: rationIsBn(tr))} / ${pdDigits('$total', bengali: rationIsBn(tr))}',
              'Step $step / $total',
            ),
            style: const TextStyle(
              fontSize: 13.5,
              height: 20 / 13.5,
              color: PdColors.muted,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      PdSteps(current: step, total: total),
    ],
  );
}

/// Round tick used as the radio mark on the wizard cards.
class RationRadio extends StatelessWidget {
  const RationRadio({required this.on, super.key});
  final bool on;

  @override
  Widget build(BuildContext context) => Icon(
    on
        ? Icons.radio_button_checked_rounded
        : Icons.radio_button_unchecked_rounded,
    size: 24,
    color: on ? PdColors.primary : PdColors.fieldBorder,
  );
}

/// Square tick used inside the step-4 feed rows.
class RationCheck extends StatelessWidget {
  const RationCheck({required this.on, super.key});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: on ? PdColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(7),
      border: Border.all(
        color: on ? PdColors.primary : PdColors.fieldBorder,
        width: 1.5,
      ),
    ),
    child: on
        ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
        : null,
  );
}
