part of '../../main.dart';

// Shared widgets for the Haat screens (design: haat-2026-12-28).

class HaatHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const HaatHeaderBar({
    required this.title,
    required this.copy,
    this.actions = const [],
    super.key,
  });
  final String title;
  final HaatCopy copy;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Container(
      color: HaatColors.header(context),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                tooltip: copy.tr('পেছনে', 'Back'),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              ...actions,
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The white strip under a page that holds its main button.
class HaatBottomBar extends StatelessWidget {
  const HaatBottomBar({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: HaatColors.card(context),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              children[i],
            ],
          ],
        ),
      ),
    ),
  );
}

class HaatLoading extends StatelessWidget {
  const HaatLoading({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          color: HaatColors.green(context),
        ),
      ),
    ),
  );
}

class HaatError extends StatelessWidget {
  const HaatError({
    required this.onRetry,
    required this.copy,
    this.error,
    super.key,
  });
  final VoidCallback onRetry;
  final HaatCopy copy;
  final Object? error;

  @override
  Widget build(BuildContext context) => _HaatNotice(
    icon: Icons.wifi_off_rounded,
    title: copy.tr('তথ্য আনা যায়নি', 'Could not load'),
    body: error == null
        ? copy.tr(
            'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
            'Check your connection and try again.',
          )
        : _haatErrorText(copy, error!),
    actionLabel: copy.tr('আবার চেষ্টা করুন', 'Try again'),
    onAction: onRetry,
  );
}

class HaatEmpty extends StatelessWidget {
  const HaatEmpty({
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _HaatNotice(
    icon: Icons.storefront_outlined,
    title: title,
    body: body,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

class _HaatNotice extends StatelessWidget {
  const _HaatNotice({
    required this.icon,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: HaatColors.muted(context)),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: HaatColors.ink(context),
          ),
        ),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(
            body!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: HaatColors.muted(context)),
          ),
        ],
        if (actionLabel != null) ...[
          const SizedBox(height: 14),
          HaatButton(label: actionLabel!, onPressed: onAction, outlined: true),
        ],
      ],
    ),
  );
}

class HaatButton extends StatelessWidget {
  const HaatButton({
    required this.label,
    this.onPressed,
    this.outlined = false,
    this.gold = false,
    this.busy = false,
    this.height = 48,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final bool gold;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final (bg, fg) = outlined
        ? (
            HaatColors.card(context),
            _haatDark(context) ? _kHaatDarkGreen : _kHaatHeaderGreen,
          )
        : gold
        ? (HaatColors.gold(context), HaatColors.goldInk(context))
        : (HaatColors.green(context), HaatColors.onGreen(context));
    return Opacity(
      opacity: enabled || busy ? 1 : 0.55,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: outlined
              ? BorderSide(color: HaatColors.green(context), width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy) ...[
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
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

/// A small text action such as "Edit" or "Report listing".
class HaatLink extends StatelessWidget {
  const HaatLink({
    required this.label,
    required this.onPressed,
    this.color,
    this.underline = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool underline;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color ?? HaatColors.muted(context),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size(44, 40),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 13,
        fontWeight: underline ? FontWeight.w400 : FontWeight.w700,
        decoration: underline ? TextDecoration.underline : null,
      ),
    ),
  );
}

class HaatChip extends StatelessWidget {
  const HaatChip({
    required this.label,
    required this.selected,
    this.onTap,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? HaatColors.green(context) : HaatColors.card(context),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? HaatColors.green(context)
              : HaatColors.line(context),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: selected
                  ? HaatColors.onGreen(context)
                  : HaatColors.ink(context),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A label above a white, thin-bordered box; the box is either tappable text or an input.
class HaatField extends StatelessWidget {
  const HaatField({
    required this.label,
    this.controller,
    this.value,
    this.onTap,
    this.hint,
    this.caption,
    this.number = false,
    this.maxLines = 1,
    this.maxLength,
    this.prefix,
    this.suffix,
    this.onChanged,
    super.key,
  });
  final String label;
  final TextEditingController? controller;
  final String? value;
  final VoidCallback? onTap;
  final String? hint;
  final String? caption;
  final bool number;
  final int maxLines;
  final int? maxLength;
  final String? prefix;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 15,
      height: 1.4,
      color: HaatColors.ink(context),
    );
    final hintStyle = style.copyWith(color: HaatColors.muted(context));
    final chosen = value ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: HaatColors.ink(context),
          ),
        ),
        const SizedBox(height: 4),
        Material(
          color: HaatColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: HaatColors.line(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    if (prefix != null) ...[
                      Text(prefix!, style: style),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: controller == null
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                chosen.isEmpty ? (hint ?? '') : chosen,
                                style: chosen.isEmpty ? hintStyle : style,
                              ),
                            )
                          : TextField(
                              controller: controller,
                              onChanged: onChanged,
                              keyboardType: number
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true,
                                    )
                                  : maxLines > 1
                                  ? TextInputType.multiline
                                  : TextInputType.text,
                              minLines: 1,
                              maxLines: maxLines,
                              inputFormatters: [
                                if (maxLength != null)
                                  LengthLimitingTextInputFormatter(maxLength),
                              ],
                              style: style,
                              cursorColor: HaatColors.green(context),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                hintText: hint,
                                hintStyle: hintStyle,
                                hintMaxLines: 2,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                    ),
                    if (suffix != null) ...[const SizedBox(width: 8), suffix!],
                    if (onTap != null && suffix == null)
                      Icon(
                        Icons.expand_more_rounded,
                        color: HaatColors.muted(context),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 3),
          Text(
            caption!,
            style: TextStyle(fontSize: 12, color: HaatColors.muted(context)),
          ),
        ],
      ],
    );
  }
}

class HaatSwitch extends StatelessWidget {
  const HaatSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.caption,
    super.key,
  });
  final String label;
  final String? caption;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Material(
      color: HaatColors.card(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: HaatColors.ink(context),
                      ),
                    ),
                    if (caption != null)
                      Text(
                        caption!,
                        style: TextStyle(
                          fontSize: 12,
                          color: HaatColors.muted(context),
                        ),
                      ),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    ),
  );
}

class HaatSection extends StatelessWidget {
  const HaatSection({required this.children, this.soft = false, super.key});
  final List<Widget> children;

  /// The pale green box used for price guidance.
  final bool soft;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: soft ? HaatColors.greenSoft(context) : HaatColors.card(context),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          children[i],
        ],
      ],
    ),
  );
}

class HaatInfoRow extends StatelessWidget {
  const HaatInfoRow({required this.label, required this.value, super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: Text(
          label,
          style: TextStyle(fontSize: 14, color: HaatColors.muted(context)),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 3,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: HaatColors.ink(context),
          ),
        ),
      ),
    ],
  );
}

class HaatFeedCard extends StatelessWidget {
  const HaatFeedCard({
    required this.scope,
    required this.listing,
    this.onTap,
    this.photoSize = 96,
    super.key,
  });
  final HaatScope scope;
  final Map<String, dynamic> listing;
  final VoidCallback? onTap;
  final double photoSize;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final photos = _haatMaps(listing['photos']);
    final price = _haatNum(listing['priceBdt']);
    final km = _haatNum(listing['distanceKm']);
    final facts = _haatFacts(copy, listing);
    final type = _haatType(_haatMap(listing['category']));
    final muted = TextStyle(fontSize: 13, color: HaatColors.muted(context));
    final place = km == null ? _haatArea(copy, listing['area']) : copy.km(km);
    return Material(
      color: HaatColors.card(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.square(
                  dimension: photoSize,
                  child: photos.isEmpty
                      ? HaatNoPhoto(type: type)
                      : HaatPhotoView(
                          api: scope.api,
                          assetId: _haatText(photos.first['assetId']),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _haatText(listing['title']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: HaatColors.ink(context),
                      ),
                    ),
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(facts, style: muted),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      price == null
                          ? copy.tr(
                              'দাম জানতে যোগাযোগ করুন',
                              'Ask for the price',
                            )
                          : copy.taka(price),
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: HaatColors.green(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (place.isNotEmpty) place,
                        if (listing['negotiable'] == true)
                          copy.tr('দরদাম চলবে', 'Negotiable'),
                      ].join(' · '),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HaatNoPhoto extends StatelessWidget {
  const HaatNoPhoto({required this.type, this.size = 34, super.key});
  final String type;
  final double size;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: HaatColors.photoBg(context, produce: type == 'PRODUCE'),
    child: Center(
      child: Icon(
        switch (type) {
          'PRODUCE' => Icons.grass,
          'POULTRY_LOT' => Icons.egg_outlined,
          'EQUIPMENT' => Icons.handyman_outlined,
          _ => Icons.pets,
        },
        size: size,
        color: HaatColors.muted(context),
      ),
    ),
  );
}

// ---------------------------------------------------------------- photos

/// Photo squares of a sell form. Each photo is uploaded as soon as it is chosen, so [ids] are server file ids.
class HaatPhotoPicker extends StatefulWidget {
  const HaatPhotoPicker({
    required this.scope,
    required this.ids,
    required this.onChanged,
    this.hints = const [],
    this.columns = 4,
    super.key,
  });
  final HaatScope scope;
  final List<String> ids;
  final ValueChanged<List<String>> onChanged;

  /// What the first photos should show, e.g. front, back, left, right.
  final List<String> hints;
  final int columns;
  static const max = 8;

  @override
  State<HaatPhotoPicker> createState() => _HaatPhotoPickerState();
}

class _HaatPhotoPickerState extends State<HaatPhotoPicker> {
  bool busy = false;

  Future<void> _add() async {
    if (busy) return;
    final copy = widget.scope.copy;
    setState(() => busy = true);
    try {
      final result = await const MethodChannel('pranidoctor/photo')
          .invokeMapMethod<String, dynamic>('pick');
      final bytes = result?['bytes'];
      final mime = result?['mime'];
      if (bytes is! Uint8List || mime is! String) return;
      final id = await widget.scope.api.uploadAnimalPhoto(bytes, mime);
      if (mounted) widget.onChanged([...widget.ids, id]);
    } catch (_) {
      if (mounted) {
        _haatSnack(
          context,
          copy.tr(
            'ছবি যোগ হয়নি। আবার চেষ্টা করুন।',
            'The photo was not added. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.scope.copy;
    final ids = widget.ids;
    final hints = widget.hints;
    final canAdd = ids.length < HaatPhotoPicker.max;
    final empty = !canAdd ? 0 : math.max(1, hints.length - ids.length);
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxWidth - 8 * (widget.columns - 1)) / widget.columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < ids.length; i++)
              SizedBox.square(dimension: size, child: _photo(context, ids[i])),
            for (var i = 0; i < empty; i++)
              SizedBox.square(
                dimension: size,
                child: _slot(
                  context,
                  ids.length + i < hints.length
                      ? hints[ids.length + i]
                      : copy.tr('ছবি যোগ', 'Add photo'),
                  busy && i == 0,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _photo(BuildContext context, String id) => Stack(
    fit: StackFit.expand,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: HaatPhotoView(api: widget.scope.api, assetId: id),
      ),
      Align(
        alignment: Alignment.topRight,
        child: Semantics(
          button: true,
          label: widget.scope.copy.tr('ছবি বাদ দিন', 'Remove photo'),
          child: InkWell(
            onTap: () => widget.onChanged([
              for (final other in widget.ids)
                if (other != id) other,
            ]),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 4, 12),
              child: CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _slot(BuildContext context, String label, bool loading) => Material(
    color: HaatColors.photoBg(context),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      onTap: _add,
      borderRadius: BorderRadius.circular(10),
      child: Center(
        child: loading
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: HaatColors.green(context),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Icon(
                        Icons.add_a_photo_outlined,
                        size: 20,
                        color: HaatColors.muted(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Flexible(
                      child: FittedBox(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: HaatColors.muted(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- sheets

Future<R?> _haatSheet<R>(
  BuildContext context,
  String title,
  List<Widget> Function(BuildContext context) children,
) => showModalBottomSheet<R>(
  context: context,
  isScrollControlled: true,
  backgroundColor: HaatColors.bg(context),
  builder: (context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: HaatColors.ink(context),
              ),
            ),
            const SizedBox(height: 12),
            ...children(context),
          ],
        ),
      ),
    ),
  ),
);

/// Null = closed without choosing; `km: null` = any distance.
Future<({double? km})?> _haatPickDistance(
  BuildContext context,
  HaatCopy copy,
  double? current,
) => _haatSheet<({double? km})>(
  context,
  copy.tr('কত দূরের বিজ্ঞাপন দেখবেন?', 'How far away?'),
  (context) => [
    Wrap(
      spacing: 8,
      runSpacing: 10,
      children: [
        for (final km in const [10.0, 25.0, 50.0, 100.0, 200.0])
          HaatChip(
            label: copy.tr('${copy.number(km)} কিমি', '${copy.number(km)} km'),
            selected: current == km,
            onTap: () => Navigator.pop(context, (km: km)),
          ),
        HaatChip(
          label: copy.tr('সব দূরত্ব', 'Any distance'),
          selected: current == null,
          onTap: () => Navigator.pop(context, (km: null)),
        ),
      ],
    ),
  ],
);

/// One text answer from a sheet, with optional ready-made choices. Null = cancelled.
Future<String?> _haatAskText(
  BuildContext context,
  HaatCopy copy, {
  required String title,
  required String label,
  required String action,
  String? hint,
  List<String> choices = const [],
  bool mustAnswer = true,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: HaatColors.bg(context),
  builder: (_) => _HaatTextSheet(
    copy: copy,
    title: title,
    label: label,
    action: action,
    hint: hint,
    choices: choices,
    mustAnswer: mustAnswer,
  ),
);

class _HaatTextSheet extends StatefulWidget {
  const _HaatTextSheet({
    required this.copy,
    required this.title,
    required this.label,
    required this.action,
    required this.hint,
    required this.choices,
    required this.mustAnswer,
  });
  final HaatCopy copy;
  final String title;
  final String label;
  final String action;
  final String? hint;
  final List<String> choices;
  final bool mustAnswer;

  @override
  State<_HaatTextSheet> createState() => _HaatTextSheetState();
}

class _HaatTextSheetState extends State<_HaatTextSheet> {
  final text = TextEditingController();
  String? choice;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = text.text.trim();
    final answer = [
      if (choice != null) choice!,
      if (typed.isNotEmpty) typed,
    ].join(': ');
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: HaatColors.ink(context),
              ),
            ),
            const SizedBox(height: 12),
            if (widget.choices.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in widget.choices)
                    HaatChip(
                      label: option,
                      selected: choice == option,
                      onTap: () => setState(() => choice = option),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            HaatField(
              label: widget.label,
              controller: text,
              hint: widget.hint,
              maxLines: 4,
              maxLength: 400,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            HaatButton(
              label: widget.action,
              onPressed: widget.mustAnswer && answer.isEmpty
                  ? null
                  : () => Navigator.pop(context, answer),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search the upazila list as you type; the server returns each with its district.
Future<({String id, String label})?> showHaatLocationPicker(
  BuildContext context, {
  required HaatScope scope,
}) => showModalBottomSheet<({String id, String label})>(
  context: context,
  isScrollControlled: true,
  backgroundColor: HaatColors.bg(context),
  builder: (_) => _HaatAreaSheet(scope: scope),
);

class _HaatAreaSheet extends StatefulWidget {
  const _HaatAreaSheet({required this.scope});
  final HaatScope scope;

  @override
  State<_HaatAreaSheet> createState() => _HaatAreaSheetState();
}

class _HaatAreaSheetState extends State<_HaatAreaSheet> {
  final text = TextEditingController();
  Timer? _wait;
  int _run = 0;
  List<Map<String, dynamic>> rows = const [];
  bool loading = false;
  String searched = '';
  Object? failure;

  @override
  void dispose() {
    _wait?.cancel();
    text.dispose();
    super.dispose();
  }

  void _changed(String _) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final term = text.text.trim();
    final run = ++_run;
    if (term.isEmpty) {
      setState(() {
        rows = const [];
        searched = '';
        loading = false;
      });
      return;
    }
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final data = await widget.scope.api.haatRequest(
        'GET',
        '/areas',
        query: {'q': term},
      );
      if (!mounted || run != _run) return;
      setState(() {
        rows = _haatMaps(data['items']);
        searched = term;
        loading = false;
      });
    } catch (error) {
      if (!mounted || run != _run) return;
      setState(() {
        failure = error;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.scope.copy;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              HaatField(
                label: copy.tr(
                  'উপজেলা বা জেলার নাম লিখুন',
                  'Type an upazila or district name',
                ),
                hint: copy.tr('যেমন: কোটালীপাড়া', 'e.g. Kotalipara'),
                controller: text,
                onChanged: _changed,
              ),
              const SizedBox(height: 10),
              if (loading) const HaatLoading(),
              if (failure != null && !loading)
                HaatError(onRetry: _search, copy: copy, error: failure),
              if (!loading && failure == null && rows.isEmpty && searched != '')
                HaatEmpty(
                  title: copy.tr('কোনো এলাকা পাওয়া যায়নি', 'No area found'),
                  body: copy.tr(
                    'বানান বদলে বা জেলার নাম দিয়ে দেখুন।',
                    'Try another spelling or the district name.',
                  ),
                ),
              if (!loading && failure == null)
                for (final row in rows) _option(context, copy, row),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context,
    HaatCopy copy,
    Map<String, dynamic> row,
  ) {
    final name = _haatText(row[copy.bengali ? 'nameBn' : 'nameEn']);
    final district = _haatText(row[copy.bengali ? 'districtBn' : 'districtEn']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: HaatColors.card(context),
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            name,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: HaatColors.ink(context),
            ),
          ),
          subtitle: Text(
            district,
            style: TextStyle(color: HaatColors.muted(context)),
          ),
          onTap: () => Navigator.pop(context, (
            id: _haatText(row['id']),
            label: '$name, $district',
          )),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- messages to the user

void _haatSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> _haatConfirm(
  BuildContext context,
  HaatCopy copy, {
  required String title,
  required String body,
  required String action,
  String? cancel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel ?? copy.tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

const _haatEnglishErrors = {
  'HAAT_CATEGORY_CLOSED': 'This category is closed now.',
  'HAAT_TITLE_REQUIRED': 'Add a title.',
  'HAAT_PRICE_INVALID': 'Enter a valid price.',
  'HAAT_AREA_REQUIRED': 'Choose an upazila from the list.',
  'HAAT_ANIMAL_REQUIRED': 'Choose a registered animal.',
  'HAAT_ANIMAL_NOT_ELIGIBLE': 'This animal cannot be sold now. Sick, sold or dead animals cannot be listed.',
  'HAAT_ANIMAL_WRONG_CATEGORY': 'This animal does not belong in this category.',
  'HAAT_WEIGHT_REQUIRED':
      'The weight is old or missing. Weigh the animal first.',
  'HAAT_ANIMAL_ALREADY_LISTED': 'This animal already has an open listing.',
  'HAAT_MEAT_DATE_REQUIRED':
      'Give the date until which meat must not be eaten.',
  'HAAT_MILK_DATE_REQUIRED': 'Give the date until which milk must not be used.',
  'HAAT_POULTRY_REQUIRED': 'Enter the count and average weight.',
  'HAAT_PRODUCE_REQUIRED': 'Enter the kind, quantity and unit.',
  'HAAT_LAND_REQUIRED': 'Enter the land size and harvest date.',
  'HAAT_PHOTO_INVALID': 'A photo was not accepted. Remove it and add it again.',
  'HAAT_LISTING_LIMIT': 'You have reached the limit of open listings.',
  'HAAT_SELLER_BANNED': 'Your selling in the Haat is stopped. Contact support.',
  'HAAT_NOT_FOUND': 'This listing was not found or is no longer live.',
  'HAAT_NOT_ALLOWED': 'This cannot be done in the current state.',
  'HAAT_OWN_LISTING': 'You cannot send a request to your own listing.',
  'HAAT_BLOCKED': 'Contact with this person is blocked.',
  'HAAT_REQUEST_LIMIT': 'You have used today\'s requests. Try again tomorrow.',
  'HAAT_REQUEST_NOT_FOUND': 'The request was not found.',
  'HAAT_REVEAL_DISABLED': 'Showing numbers is switched off now.',
  'HAAT_NOT_ACCEPTED': 'You can write after the seller accepts the request.',
  'HAAT_MESSAGE_REQUIRED': 'Write a message.',
  'HAAT_REASON_REQUIRED': 'Give a reason.',
};

final _haatBengaliText = RegExp('[\u0980-\u09FF]');

/// The server's own Bengali text where there is one, never raw technical wording.
String _haatErrorText(HaatCopy copy, Object error) {
  if (error is ApiException) {
    if (copy.bengali && _haatBengaliText.hasMatch(error.message)) {
      return error.message;
    }
    final known = _haatEnglishErrors[error.code];
    if (!copy.bengali && known != null) return known;
    if (error.statusCode == null) {
      return copy.tr(
        'সংযোগ পাওয়া যাচ্ছে না। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
        'No connection. Check the internet and try again.',
      );
    }
    if (error.statusCode == 401) {
      return copy.tr('আবার লগইন করুন।', 'Please log in again.');
    }
  }
  return copy.tr(
    'কাজটি হয়নি। একটু পরে আবার চেষ্টা করুন।',
    'That did not work. Try again in a moment.',
  );
}
