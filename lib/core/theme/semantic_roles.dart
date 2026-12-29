import 'package:material_ui/material_ui.dart';

/// The colours the app needs that [ColorScheme] has no role for: the gold price tag, the
/// wooden shelf, the prescription info panel, the reproduction panel and the savings text.
///
/// One place, both brightnesses, registered in `PraniDoctorUserApp.themeFor`. Read it through
/// [PdSemanticColors.of] so a widget never hard-codes a hex value and dark mode keeps working.
@immutable
class PdSemanticColors extends ThemeExtension<PdSemanticColors> {
  const PdSemanticColors({
    required this.priceTag,
    required this.onPriceTag,
    required this.shelf,
    required this.shelfEdge,
    required this.info,
    required this.infoSurface,
    required this.reproduction,
    required this.reproductionSurface,
    required this.savings,
  });

  /// Face of the hanging price tag.
  final Color priceTag;

  /// Text and numeral on the price tag, and its string.
  final Color onPriceTag;

  /// Front face of the wooden shelf a product stands on.
  final Color shelf;

  /// The shadowed edge of that shelf.
  final Color shelfEdge;

  /// Text and icon of the prescription info panel.
  final Color info;

  /// Background of the prescription info panel.
  final Color infoSurface;

  /// Text and icon of the reproduction panel.
  final Color reproduction;

  /// Background of the reproduction panel.
  final Color reproductionSurface;

  /// A price that went down: text colour, never the only cue.
  final Color savings;

  static const light = PdSemanticColors(
    priceTag: Color(0xFFEABF42),
    onPriceTag: Color(0xFF2B2100),
    shelf: Color(0xFFB98B54),
    shelfEdge: Color(0xFF94693A),
    info: Color(0xFF163A69),
    infoSurface: Color(0xFFE6EEF8),
    reproduction: Color(0xFF5C4300),
    reproductionSurface: Color(0xFFFBF0CF),
    savings: Color(0xFF087F5B),
  );

  static const dark = PdSemanticColors(
    priceTag: Color(0xFFECCB69),
    onPriceTag: Color(0xFF2B2100),
    shelf: Color(0xFF8A6540),
    shelfEdge: Color(0xFF5F4529),
    info: Color(0xFFAECDEF),
    infoSurface: Color(0xFF1B2A3D),
    reproduction: Color(0xFFE8C97A),
    reproductionSurface: Color(0xFF2D2617),
    savings: Color(0xFF6BD6A7),
  );

  static PdSemanticColors of(BuildContext context) =>
      Theme.of(context).extension<PdSemanticColors>() ?? light;

  @override
  PdSemanticColors copyWith({
    Color? priceTag,
    Color? onPriceTag,
    Color? shelf,
    Color? shelfEdge,
    Color? info,
    Color? infoSurface,
    Color? reproduction,
    Color? reproductionSurface,
    Color? savings,
  }) => PdSemanticColors(
    priceTag: priceTag ?? this.priceTag,
    onPriceTag: onPriceTag ?? this.onPriceTag,
    shelf: shelf ?? this.shelf,
    shelfEdge: shelfEdge ?? this.shelfEdge,
    info: info ?? this.info,
    infoSurface: infoSurface ?? this.infoSurface,
    reproduction: reproduction ?? this.reproduction,
    reproductionSurface: reproductionSurface ?? this.reproductionSurface,
    savings: savings ?? this.savings,
  );

  @override
  PdSemanticColors lerp(ThemeExtension<PdSemanticColors>? other, double t) {
    if (other is! PdSemanticColors) return this;
    return PdSemanticColors(
      priceTag: Color.lerp(priceTag, other.priceTag, t)!,
      onPriceTag: Color.lerp(onPriceTag, other.onPriceTag, t)!,
      shelf: Color.lerp(shelf, other.shelf, t)!,
      shelfEdge: Color.lerp(shelfEdge, other.shelfEdge, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      reproduction: Color.lerp(reproduction, other.reproduction, t)!,
      reproductionSurface: Color.lerp(
        reproductionSurface,
        other.reproductionSurface,
        t,
      )!,
      savings: Color.lerp(savings, other.savings, t)!,
    );
  }
}
