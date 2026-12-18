part of '../../main.dart';

abstract final class _AppDestination {
  static const home = 0;
  static const farm = 1;
  static const services = 2;
  static const inbox = 3;
  static const shop = 4;
  static const profile = 5;
}

class _SlidingBar extends StatelessWidget {
  const _SlidingBar({required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      child: visible ? child : const SizedBox.shrink(),
    ),
  );
}

class _HeaderAvatar extends StatelessWidget {
  const _HeaderAvatar({required this.user});
  final AuthUser? user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Icon(
      Icons.person_outline,
      size: 20,
      color: scheme.onPrimaryContainer,
    );
    final raw = user?.avatarUrl?.trim();
    final uri = raw == null || raw.isEmpty
        ? null
        : Uri.tryParse(AppConfig.apiBaseUrl)?.resolve(raw);
    final imageUrl =
        uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri.toString()
        : null;
    return CircleAvatar(
      radius: 16,
      backgroundColor: scheme.primaryContainer,
      child: imageUrl == null
          ? fallback
          : ClipOval(
              child: Image(
                image: publicMediaImage(imageUrl),
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
    );
  }
}

class BottomAppNavigation extends StatelessWidget {
  const BottomAppNavigation({
    required this.language,
    required this.selectedIndex,
    required this.onSelect,
    super.key,
  });
  final AppLanguage language;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  static const labels = ['home', 'farmTab', 'services', 'inbox', 'shopTab'];
  static const icons = [
    Icons.home_outlined,
    Icons.agriculture_outlined,
    Icons.medical_services_outlined,
    Icons.chat_bubble_outline,
    Icons.storefront_outlined,
  ];
  static const selectedIcons = [
    Icons.home,
    Icons.agriculture,
    Icons.medical_services,
    Icons.chat_bubble,
    Icons.storefront,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: _NavigationItem(
                  label: T.of(language, labels[i]),
                  icon: selectedIndex == i ? selectedIcons[i] : icons[i],
                  selected: selectedIndex == i,
                  service: i == _AppDestination.services,
                  onTap: () => onSelect(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.service,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final bool service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 42,
                  child: Center(
                    child: service
                        ? Transform.translate(
                            offset: const Offset(0, -8),
                            child: _ServicePulse(selected: selected),
                          )
                        : Container(
                            width: 48,
                            height: 32,
                            decoration: BoxDecoration(
                              color: selected ? scheme.primaryContainer : null,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(icon, size: 24, color: foreground),
                          ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServicePulse extends StatefulWidget {
  const _ServicePulse({required this.selected});
  final bool selected;
  @override
  State<_ServicePulse> createState() => _ServicePulseState();
}

class _ServicePulseState extends State<_ServicePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  Timer? timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      controller.stop();
      controller.value = 0;
      return;
    }
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: widget.selected ? scheme.primary : scheme.primaryContainer,
      elevation: 2,
      shape: CircleBorder(side: BorderSide(color: scheme.surface, width: 3)),
      child: SizedBox.square(
        dimension: 52,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            final pulse = Curves.easeInOut.transform(controller.value);
            return Transform.scale(
              scale: 1 + 0.12 * (1 - (2 * pulse - 1).abs()),
              child: child,
            );
          },
          child: CustomPaint(
            painter: _DoctorIconPainter(
              widget.selected ? scheme.onPrimary : scheme.onPrimaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _DoctorIconPainter extends CustomPainter {
  const _DoctorIconPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate((size.width - 28) / 2, (size.height - 28) / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(const Offset(14, 6.5), 4.5, paint);
    final shoulders = Path()
      ..moveTo(3, 25)
      ..lineTo(3, 22)
      ..quadraticBezierTo(4, 13, 10, 13)
      ..moveTo(18, 13)
      ..quadraticBezierTo(25, 13, 25, 22)
      ..lineTo(25, 25);
    canvas.drawPath(shoulders, paint);
    final stethoscope = Path()
      ..moveTo(9, 14)
      ..lineTo(9, 18)
      ..quadraticBezierTo(9, 22, 13, 22)
      ..quadraticBezierTo(17, 22, 17, 18)
      ..lineTo(17, 14)
      ..moveTo(13, 22)
      ..lineTo(13, 24)
      ..quadraticBezierTo(13, 26, 18, 26)
      ..lineTo(19, 26);
    canvas.drawPath(stethoscope, paint);
    canvas.drawCircle(const Offset(21, 25), 1.8, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DoctorIconPainter oldDelegate) =>
      color != oldDelegate.color;
}

class _FarmTab extends StatelessWidget {
  const _FarmTab({
    required this.language,
    required this.onFarms,
    required this.onAnimals,
    required this.onFeed,
  });
  final AppLanguage language;
  final VoidCallback onFarms;
  final VoidCallback onAnimals;
  final VoidCallback onFeed;

  @override
  Widget build(BuildContext context) {
    String copy(String bn, String en) => _authCopy(language, bn, en);
    final scheme = Theme.of(context).colorScheme;
    return _DashboardScroll(
      children: [
        Text(
          T.of(language, 'farm'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          copy(
            'খামার, প্রাণী ও খাবারের তথ্য পরিচালনা করুন।',
            'Manage your farms, animals and feeding.',
          ),
        ),
        const SizedBox(height: 20),
        _DashboardPanel(
          child: Column(
            children: [
              _DashboardAction(
                icon: Icons.agriculture_outlined,
                title: T.of(language, 'farm'),
                subtitle: copy(
                  'খামার যোগ ও পরিচালনা করুন',
                  'Add and manage farms',
                ),
                onTap: onFarms,
              ),
              Divider(height: 24, color: scheme.outlineVariant),
              _DashboardAction(
                icon: Icons.pets_outlined,
                title: T.of(language, 'animals'),
                subtitle: copy(
                  'প্রাণী নিবন্ধন ও দেখুন',
                  'Register and view animals',
                ),
                onTap: onAnimals,
              ),
              Divider(height: 24, color: scheme.outlineVariant),
              _DashboardAction(
                icon: Icons.grass_outlined,
                title: copy('খাদ্য ও রেশন', 'Feed and rations'),
                subtitle: copy(
                  'খাদ্য তালিকা ও দৈনিক ফিডিং',
                  'Feed lists and daily feeding',
                ),
                onTap: onFeed,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShopTab extends StatelessWidget {
  const _ShopTab({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) => _DashboardScroll(
    children: [
      Text(
        T.of(language, 'shopTab'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 16),
      _DashboardPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.storefront_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              _authCopy(
                language,
                'দোকানের পণ্য তালিকা এখনো যুক্ত হয়নি।',
                'The shop catalog is not connected yet.',
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
