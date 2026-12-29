part of '../../main.dart';

/// White card surface: one-point outline, 16-point radius, no shadow.
class BookingCard extends StatelessWidget {
  const BookingCard({
    required this.child,
    this.padding = const EdgeInsets.all(TelemedTokens.spaceLG),
    this.selected = false,
    this.background,
    this.radius = TelemedTokens.radiusCard,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool selected;
  final Color? background;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(
        color: selected ? scheme.primary : scheme.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
    );
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color:
            background ?? (selected ? scheme.primaryContainer : scheme.surface),
        borderRadius: BorderRadius.circular(radius),
        border: Border.fromBorderSide(shape.side),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return surface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        customBorder: shape,
        child: surface,
      ),
    );
  }
}

/// A 44-point pill outline button — the artboard's "পরিবর্তন" affordance.
class BookingChangeButton extends StatelessWidget {
  const BookingChangeButton({
    required this.label,
    required this.onPressed,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: BookingMetrics.rowHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: TelemedTokens.spaceLG,
          ),
          side: BorderSide(color: scheme.primary),
          foregroundColor: scheme.primary,
          shape: const StadiumBorder(),
          textStyle: BookingType.option(context),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Animal artwork: the animal's own photo when it has one, otherwise the
/// species placeholder. Never an emoji.
class BookingAnimalPhoto extends StatelessWidget {
  const BookingAnimalPhoto({
    required this.api,
    required this.animal,
    required this.size,
    this.height,
    this.radius = 12,
    super.key,
  });

  final AuthApi api;
  final BookingAnimal animal;
  final double size;

  /// Defaults to [size]; pass it for a non-square frame.
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final boxHeight = height ?? size;
    final placeholder = ColoredBox(
      color: scheme.primaryContainer,
      child: SizedBox(
        width: size,
        height: boxHeight,
        child: Image.asset(
          _animalArtworkPath(animal.imageKey),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => Center(
            child: Icon(
              Icons.pets_outlined,
              size: (size < boxHeight ? size : boxHeight) * 0.42,
              color: scheme.primary,
            ),
          ),
        ),
      ),
    );
    final path = animal.photoPath;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: boxHeight,
        child: path == null
            ? placeholder
            : _BookingRemotePhoto(api: api, path: path, fallback: placeholder),
      ),
    );
  }
}

class _BookingRemotePhoto extends StatefulWidget {
  const _BookingRemotePhoto({
    required this.api,
    required this.path,
    required this.fallback,
  });
  final AuthApi api;
  final String path;
  final Widget fallback;

  @override
  State<_BookingRemotePhoto> createState() => _BookingRemotePhotoState();
}

class _BookingRemotePhotoState extends State<_BookingRemotePhoto> {
  late Future<Uint8List?> image = widget.api.animalPhoto(widget.path);

  @override
  void didUpdateWidget(_BookingRemotePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      image = widget.api.animalPhoto(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: image,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done ||
          bytes == null ||
          bytes.isEmpty) {
        return widget.fallback;
      }
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}

/// The selected-animal card on the booking screen, or the dashed prompt that
/// opens the picker when nothing is chosen yet.
class BookingSelectedAnimalCard extends StatelessWidget {
  const BookingSelectedAnimalCard({
    required this.api,
    required this.language,
    required this.animal,
    required this.onChange,
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final BookingAnimal? animal;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = animal;
    if (chosen == null) {
      return BookingCard(
        selected: false,
        background: scheme.surface,
        onTap: onChange,
        child: Row(
          children: [
            Container(
              width: BookingMetrics.selectedThumb,
              height: BookingMetrics.selectedThumb,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.primary, width: 1.5),
              ),
              child: Icon(Icons.add, color: scheme.primary, size: 26),
            ),
            const SizedBox(width: TelemedTokens.spaceMD),
            Expanded(
              child: Text(
                _authCopy(
                  language,
                  'প্রাণী বাছুন বা যোগ করুন',
                  'Choose or add an animal',
                ),
                style: BookingType.cardTitle(context)
                    .copyWith(color: scheme.primary),
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.primary),
          ],
        ),
      );
    }
    return BookingCard(
      selected: true,
      padding: const EdgeInsets.all(TelemedTokens.spaceMD),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          BookingAnimalPhoto(
            api: api,
            animal: chosen,
            size: BookingMetrics.selectedThumb,
          ),
          const SizedBox(width: TelemedTokens.spaceMD),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chosen.hasName ? chosen.name! : chosen.speciesLabel(language),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BookingType.cardTitle(context),
                ),
                Text(
                  chosen.typeLine(language),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BookingType.meta(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
                if (chosen.registered)
                  Text(
                    chosen.ageAndSex(language),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BookingType.meta(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          const SizedBox(width: TelemedTokens.spaceSM),
          BookingChangeButton(
            label: _authCopy(language, 'পরিবর্তন', 'Change'),
            onPressed: onChange,
          ),
        ],
      ),
    );
  }
}

/// The 48-point search field the picker and the add-species screens use.
class BookingSearchField extends StatefulWidget {
  const BookingSearchField({
    required this.hint,
    required this.onChanged,
    this.fill,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final Color? fill;

  @override
  State<BookingSearchField> createState() => _BookingSearchFieldState();
}

class _BookingSearchFieldState extends State<BookingSearchField> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: BookingMetrics.fieldHeight,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        style: BookingType.body(context),
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: widget.fill ?? scheme.surface,
          hintText: widget.hint,
          hintStyle: BookingType.meta(context)
              .copyWith(color: scheme.onSurfaceVariant, fontSize: 15),
          prefixIcon: Icon(
            Icons.search,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.primary, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// The 36-point filter pill with its count.
class BookingFilterChip extends StatelessWidget {
  const BookingFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primary : scheme.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Container(
            height: BookingMetrics.chipHeight,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BookingType.option(context).copyWith(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 24-point selection dot used by the list rows.
class BookingSelectionDot extends StatelessWidget {
  const BookingSelectionDot({required this.selected, super.key});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? scheme.primary : Colors.transparent,
        border: Border.all(
          color: selected ? scheme.primary : scheme.outline,
          width: 2,
        ),
      ),
      child: selected
          ? Icon(Icons.check, size: 14, color: scheme.onPrimary)
          : null,
    );
  }
}

/// Section heading inside the list surfaces: small, bold, secondary.
class BookingSectionLabel extends StatelessWidget {
  const BookingSectionLabel(this.label, {this.trailing, super.key});
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = BookingType.tiny(context)
        .copyWith(fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TelemedTokens.spaceLG,
        TelemedTokens.spaceMD,
        TelemedTokens.spaceLG,
        TelemedTokens.spaceXS,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          ?trailing,
        ],
      ),
    );
  }
}

/// One slot cell: free, chosen, or taken and therefore not tappable.
class BookingSlotButton extends StatelessWidget {
  const BookingSlotButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = !enabled
        ? scheme.surfaceContainerLow
        : selected
        ? scheme.primaryContainer
        : scheme.surface;
    final border = !enabled
        ? scheme.outlineVariant
        : selected
        ? scheme.primary
        : scheme.outlineVariant;
    final text = !enabled
        ? scheme.onSurfaceVariant
        : selected
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    final body = Container(
      height: BookingMetrics.slotHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
        border: Border.all(color: border, width: selected ? 2 : 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: BookingType.slot(context).copyWith(
          color: enabled ? text : text.withValues(alpha: 0.75),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          decoration: enabled ? null : TextDecoration.lineThrough,
          decorationColor: text,
        ),
      ),
    );
    if (!enabled) {
      return Semantics(enabled: false, child: body);
    }
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
          child: body,
        ),
      ),
    );
  }
}

/// The sticky bottom bar: surface, a hairline top border, and the 28-point
/// gesture inset.
class BookingFooter extends StatelessWidget {
  const BookingFooter({required this.child, this.padding, super.key});
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(
            bottom: BookingMetrics.footerBottomInset,
          ),
          child: Padding(
            padding: padding ?? BookingMetrics.footerPadding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Centred body column: full width on a phone, capped on a tablet.
class BookingBody extends StatelessWidget {
  const BookingBody({required this.children, this.padding, super.key});
  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: ListView(
        padding: padding ?? BookingMetrics.pagePadding,
        children: children,
      ),
    ),
  );
}

/// Doctor name, what is being booked, and the fee. 48-point avatar on the
/// booking screen, 40-point on the time screen.
class BookingDoctorCard extends StatelessWidget {
  const BookingDoctorCard({
    required this.language,
    required this.doctorName,
    required this.detail,
    required this.fee,
    this.compact = false,
    this.notice,
    super.key,
  });

  final AppLanguage language;
  final String? doctorName;

  /// Second line: `জরুরি অনলাইন পরামর্শ`, or the animal and service.
  final String detail;
  final String? fee;
  final bool compact;
  final Widget? notice;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = (doctorName ?? '').trim();
    final edge = compact ? 40.0 : 48.0;
    final row = Row(
      children: [
        Container(
          width: edge,
          height: edge,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Text(
            name.isEmpty ? '?' : name.characters.first,
            style: BookingType.sectionTitle(context)
                .copyWith(fontSize: compact ? 15 : 18, color: scheme.primary),
          ),
        ),
        const SizedBox(width: TelemedTokens.spaceMD),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? _authCopy(language, 'ডাক্তার', 'Doctor') : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BookingType.cardTitle(context)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: BookingType.meta(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: TelemedTokens.spaceSM),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!compact)
              Text(
                _authCopy(language, 'ফি', 'Fee'),
                maxLines: 1,
                style: BookingType.tiny(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            Text(
              '৳${bookingMoney(fee, language == AppLanguage.english)}',
              style: compact
                  ? BookingType.cardTitle(context)
                        .copyWith(color: scheme.primary)
                  : BookingType.money(context),
            ),
          ],
        ),
      ],
    );
    final content = notice == null
        ? row
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row,
              const SizedBox(height: TelemedTokens.spaceMD),
              notice!,
            ],
          );
    return BookingCard(
      padding: const EdgeInsets.all(TelemedTokens.spaceMD),
      child: content,
    );
  }
}

/// The amber strip inside the doctor card: how long the doctor has to accept.
class BookingNotice extends StatelessWidget {
  const BookingNotice({
    required this.text,
    this.icon = Icons.schedule,
    super.key,
  });
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    // A status chip, not a surface: these two have no dark variant in the token
    // set, and a light chip on a dark card still reads as a warning.
    return Container(
      decoration: BoxDecoration(
        color: TelemedTokens.warningContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: TelemedTokens.spaceMD,
        vertical: 8,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: TelemedTokens.onWarningContainer),
          const SizedBox(width: TelemedTokens.spaceSM),
          Expanded(
            child: Text(
              text,
              style: BookingType.meta(context)
                  .copyWith(color: TelemedTokens.onWarningContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wallet balance and the top-up affordance.
class BookingWalletCard extends StatelessWidget {
  const BookingWalletCard({
    required this.language,
    required this.balance,
    required this.onTopUp,
    super.key,
  });

  final AppLanguage language;
  final num? balance;
  final VoidCallback? onTopUp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BookingCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TelemedTokens.spaceLG,
        vertical: TelemedTokens.spaceMD,
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 24,
            color: scheme.primary,
          ),
          const SizedBox(width: TelemedTokens.spaceMD),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _authCopy(language, 'ওয়ালেট ব্যালেন্স', 'Wallet balance'),
                  style: BookingType.tiny(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
                Text(
                  balance == null
                      ? '—'
                      : '৳${bookingMoney(balance, language == AppLanguage.english)}',
                  style: BookingType.cardTitle(context),
                ),
              ],
            ),
          ),
          SizedBox(
            height: BookingMetrics.rowHeight,
            child: TextButton(
              onPressed: onTopUp,
              style: TextButton.styleFrom(
                foregroundColor: scheme.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: TelemedTokens.spaceSM,
                ),
                textStyle: BookingType.option(context),
              ),
              child: Text(
                _authCopy(language, '+ টাকা যোগ করুন', '+ Add money'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 96-point problem description with its live counter.
class BookingProblemField extends StatelessWidget {
  const BookingProblemField({
    required this.controller,
    required this.hint,
    required this.counterStyle,
    required this.english,
    this.maxLength = 300,
    this.errorText,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final TextStyle counterStyle;
  final bool english;
  final int maxLength;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: errorText == null ? scheme.outlineVariant : scheme.error,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        maxLines: 4,
        minLines: 3,
        textInputAction: TextInputAction.newline,
        style: BookingType.body(context),
        // Flutter's own counter is ASCII; every other number on these screens
        // is Bengali, so the counter is drawn here instead.
        buildCounter:
            (
              context, {
              required currentLength,
              required isFocused,
              required maxLength,
            }) => Text(
              '${_numLabel(currentLength, english)}/'
              '${_numLabel(maxLength ?? 0, english)}',
              style: counterStyle,
            ),
        decoration: InputDecoration(
          border: InputBorder.none,
          isDense: true,
          hintText: hint,
          hintStyle: BookingType.body(context)
              .copyWith(color: scheme.onSurfaceVariant),
          counterStyle: counterStyle,
          errorText: errorText,
          errorStyle: BookingType.tiny(context).copyWith(color: scheme.error),
        ),
      ),
    );
  }
}

/// A dashed outline box. Flutter has no dashed border, and the artboard uses
/// one for both "add" affordances.
class BookingDashedBox extends StatelessWidget {
  const BookingDashedBox({
    required this.child,
    required this.color,
    this.radius = TelemedTokens.radiusCard,
    this.width = 1.5,
    super.key,
  });

  final Widget child;
  final Color color;
  final double radius;
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
    // The outline is painted over the child: an opaque surface behind it hid
    // the dashes entirely and the add tile looked like a blank cell.
    foregroundPainter: _BookingDashPainter(
      color: color,
      radius: radius,
      width: width,
    ),
    child: child,
  );
}

class _BookingDashPainter extends CustomPainter {
  const _BookingDashPainter({
    required this.color,
    required this.radius,
    required this.width,
  });

  final Color color;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            width / 2,
            width / 2,
            size.width - width,
            size.height - width,
          ),
          Radius.circular(radius),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + 6;
        canvas.drawPath(
          metric.extractPath(
            distance,
            next < metric.length ? next : metric.length,
          ),
          paint,
        );
        distance = next + 4;
      }
    }
  }

  @override
  bool shouldRepaint(_BookingDashPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.width != width;
}
