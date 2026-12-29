import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import 'community_share.dart';

/// The community palette as a [ThemeExtension] registered on the app theme for
/// both brightnesses. Screens read it through [CommunityColors.of(context)] so
/// dark mode uses the theme's semantic tokens instead of fixed light colours.
@immutable
class CommunityColors extends ThemeExtension<CommunityColors> {
  const CommunityColors({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.likeRed,
    required this.doctorAvatar,
    required this.goldSoft,
    required this.warnBg,
    required this.warnInk,
    required this.errorBg,
    required this.errorInk,
    required this.infoBg,
    required this.infoInk,
    required this.okBg,
    required this.okInk,
  });

  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color likeRed;
  final Color doctorAvatar;
  final Color goldSoft;
  final Color warnBg;
  final Color warnInk;
  final Color errorBg;
  final Color errorInk;
  final Color infoBg;
  final Color infoInk;
  final Color okBg;
  final Color okInk;

  /// Light palette — the community design mockups (01–15).
  static const light = CommunityColors(
    primary: Color(0xFF1F6B4A),
    primaryDark: Color(0xFF154D34),
    primaryLight: Color(0xFFE8F1EC),
    bg: Color(0xFFF5F6F2),
    surface: Colors.white,
    ink: Color(0xFF15261E),
    muted: Color(0xFF5C6B64),
    line: Color(0xFFE2E8E4),
    likeRed: Color(0xFFB93A32),
    doctorAvatar: Color(0xFFDCE8F5),
    goldSoft: Color(0xFFF0E4D2),
    warnBg: Color(0xFFFBF0E4),
    warnInk: Color(0xFF8A5611),
    errorBg: Color(0xFFFCE9E7),
    errorInk: Color(0xFFB3261E),
    infoBg: Color(0xFFE8F0FA),
    infoInk: Color(0xFF245B9E),
    okBg: Color(0xFFE3F4EC),
    okInk: Color(0xFF0A5A49),
  );

  /// Dark palette — derived from the app's dark semantic tokens.
  static const dark = CommunityColors(
    primary: Color(0xFF6BD6A7),
    primaryDark: Color(0xFFB5E9D1),
    primaryLight: Color(0xFF164D3C),
    bg: Color(0xFF101A16),
    surface: Color(0xFF17231F),
    ink: Color(0xFFE6EEE9),
    muted: Color(0xFF9FB0A6),
    line: Color(0xFF2A3A32),
    likeRed: Color(0xFFFFB4AB),
    doctorAvatar: Color(0xFF233041),
    goldSoft: Color(0xFF3A3226),
    warnBg: Color(0xFF3A2F1F),
    warnInk: Color(0xFFE8B56E),
    errorBg: Color(0xFF40201E),
    errorInk: Color(0xFFFFB4AB),
    infoBg: Color(0xFF1C2C42),
    infoInk: Color(0xFF9CC2EE),
    okBg: Color(0xFF173429),
    okInk: Color(0xFF7FD4AF),
  );

  static CommunityColors of(BuildContext context) =>
      Theme.of(context).extension<CommunityColors>() ?? light;

  @override
  CommunityColors copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? bg,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? likeRed,
    Color? doctorAvatar,
    Color? goldSoft,
    Color? warnBg,
    Color? warnInk,
    Color? errorBg,
    Color? errorInk,
    Color? infoBg,
    Color? infoInk,
    Color? okBg,
    Color? okInk,
  }) => CommunityColors(
    primary: primary ?? this.primary,
    primaryDark: primaryDark ?? this.primaryDark,
    primaryLight: primaryLight ?? this.primaryLight,
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    line: line ?? this.line,
    likeRed: likeRed ?? this.likeRed,
    doctorAvatar: doctorAvatar ?? this.doctorAvatar,
    goldSoft: goldSoft ?? this.goldSoft,
    warnBg: warnBg ?? this.warnBg,
    warnInk: warnInk ?? this.warnInk,
    errorBg: errorBg ?? this.errorBg,
    errorInk: errorInk ?? this.errorInk,
    infoBg: infoBg ?? this.infoBg,
    infoInk: infoInk ?? this.infoInk,
    okBg: okBg ?? this.okBg,
    okInk: okInk ?? this.okInk,
  );

  @override
  CommunityColors lerp(CommunityColors? other, double t) {
    if (other == null) return this;
    return CommunityColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      likeRed: Color.lerp(likeRed, other.likeRed, t)!,
      doctorAvatar: Color.lerp(doctorAvatar, other.doctorAvatar, t)!,
      goldSoft: Color.lerp(goldSoft, other.goldSoft, t)!,
      warnBg: Color.lerp(warnBg, other.warnBg, t)!,
      warnInk: Color.lerp(warnInk, other.warnInk, t)!,
      errorBg: Color.lerp(errorBg, other.errorBg, t)!,
      errorInk: Color.lerp(errorInk, other.errorInk, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      infoInk: Color.lerp(infoInk, other.infoInk, t)!,
      okBg: Color.lerp(okBg, other.okBg, t)!,
      okInk: Color.lerp(okInk, other.okInk, t)!,
    );
  }
}

/// Hands community cards to the app shell for targets that live outside the
/// community feature (shop, haat, doctor profile). Every callback receives the
/// tapping context plus the target id. When a callback is null the card's tap
/// falls back to a friendly "not available" snackbar.
class CommunityNavDelegate {
  const CommunityNavDelegate({
    this.openShopCategory,
    this.openShopProduct,
    this.openHaatListing,
    this.openDoctorTopic,
  });

  /// SHOP_CATEGORY / SHOP_MEDICINE: department key + display title.
  final void Function(BuildContext context, String department, String title)?
  openShopCategory;

  /// SHOP_PRODUCT (kind = 'product' / 'medicine') + product id.
  final void Function(BuildContext context, String kind, String id)?
  openShopProduct;

  /// HAAT_LISTING: listing id.
  final void Function(BuildContext context, String listingId)? openHaatListing;

  /// DOCTOR_TOPIC: doctor id.
  final void Function(BuildContext context, String doctorId)? openDoctorTopic;
}

/// Runtime feature gate: fetches `GET /status` and renders [child] only while
/// the backend says the community is enabled. Any error (or a missing api)
/// means off. A pre-fetched [status] can be injected for tests.
class CommunityFeatureGate extends StatefulWidget {
  const CommunityFeatureGate({super.key, required this.child, this.status});
  final Widget child;
  final CommunityStatus? status;

  @override
  State<CommunityFeatureGate> createState() => _CommunityFeatureGateState();
}

class _CommunityFeatureGateState extends State<CommunityFeatureGate> {
  CommunityApi? _api;
  CommunityStatus? _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.status != null) {
      _status = widget.status;
      return;
    }
    final api = CommunityScope.of(context);
    if (api != null && api != _api) {
      _api = api;
      api.status().then((status) {
        if (mounted) setState(() => _status = status);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status ?? _status;
    if (status == null || !status.enabled) return const SizedBox.shrink();
    return widget.child;
  }
}

/// Bengali digits for ASCII numbers (design uses ৫, ৪৮, ৭০০ …).
String bnDigits(String value) {
  const map = '০১২৩৪৫৬৭৮৯';
  return value.replaceAllMapped(RegExp(r'[0-9]'), (m) => map[int.parse(m[0]!)]);
}

/// Localised number with Bengali digits.
String bnNum(int value) => bnDigits('$value');

/// Bengali display label for an API role code (the backend sends English codes).
String communityRoleLabel(String? role) {
  final code = (role ?? '').toUpperCase();
  if (code.contains('DOCTOR') || code.contains('VET')) return 'ডাক্তার';
  if (code == 'TECHNICIAN') return 'এআই টেকনিশিয়ান';
  if (code == 'MEMBER') return 'সদস্য';
  return role ?? '';
}

/// Bengali display label for a course-card badge code (LOCKED/FREE/OWNED).
String communityBadgeLabel(String badge) {
  switch (badge.toUpperCase()) {
    case 'FREE':
      return 'ফ্রি';
    case 'LOCKED':
      return 'পেইড';
    case 'OWNED':
      return 'কেনা আছে';
    default:
      return badge;
  }
}

/// The part of the day as people say it: "সকাল", "সন্ধ্যা".
String bnPeriod(int hour) => switch (hour) {
  < 4 => 'রাত',
  < 12 => 'সকাল',
  < 16 => 'দুপুর',
  < 18 => 'বিকাল',
  < 20 => 'সন্ধ্যা',
  _ => 'রাত',
};

/// "৪.৮" style rating.
String bnRating(double value) => bnDigits(value.toStringAsFixed(1));

/// Bengali name of a notification type for the settings list.
String communityNoticeLabel(String type) => switch (type.toUpperCase()) {
  'POST_LIKE' || 'LIKE' => 'পোস্টে লাইক',
  'POST_COMMENT' || 'COMMENT' => 'পোস্টে মন্তব্য',
  'COMMENT_REPLY' => 'মন্তব্যের উত্তর',
  'FOLLOW' => 'নতুন অনুসারী',
  'MESSAGE' => 'নতুন বার্তা',
  'POST_PUBLISHED' => 'নির্ধারিত পোস্ট প্রকাশ',
  'POST_FAILED' => 'পোস্ট প্রকাশ না হলে',
  'POST_REMOVED' => 'পোস্ট সরানো হলে',
  'COURSE_PURCHASED' => 'কোর্স কেনা',
  'COURSE_SOLD' => 'কোর্স বিক্রি',
  'COURSE_REVIEWED' => 'কোর্স যাচাইয়ের ফল',
  'COURSE_REFUNDED' => 'কোর্সের টাকা ফেরত',
  _ => 'অন্যান্য',
};

/// "দুপুর ২:০৫" style time.
String bnTime(DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = bnPeriod(local.hour);
  return '$period ${bnDigits('$hour:$minute')}';
}

/// "২৪ ডিসেম্বর ২০২৬" style date.
String bnDate(DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  const bn = [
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
  return '${bnDigits('${local.day}')} ${bn[local.month - 1]} ${bnDigits('${local.year}')}';
}

/// Compact relative time: এইমাত্র / N মিনিট আগে / N ঘণ্টা আগে / date.
String bnRelative(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time.toLocal());
  if (diff.inMinutes < 1) return 'এইমাত্র';
  if (diff.inHours < 1) return '${bnNum(diff.inMinutes)} মিনিট আগে';
  if (diff.inDays < 1) return '${bnNum(diff.inHours)} ঘণ্টা আগে';
  if (diff.inDays < 7) return '${bnNum(diff.inDays)} দিন আগে';
  return bnDate(time);
}

/// Icons from the material set used across community screens.
class CommunityIcons {
  const CommunityIcons._();
  static const home = Icons.forest_outlined;
  static const bell = Icons.notifications_none_rounded;
  static const send = Icons.send_rounded;
  static const chat = Icons.chat_bubble_outline_rounded;
  static const lock = Icons.lock_outline_rounded;
  static const course = Icons.play_circle_outline_rounded;
  static const sold = Icons.sell_outlined;
  static const photo = Icons.photo_outlined;
  static const video = Icons.videocam_outlined;
  static const tag = Icons.sell_rounded;
  static const settings = Icons.settings_outlined;
  static const calendar = Icons.calendar_month_outlined;
  static const clock = Icons.schedule_rounded;
  static const pin = Icons.push_pin_outlined;
  static const search = Icons.search_rounded;
  static const person = Icons.person_outline_rounded;
  static const verified = Icons.verified_rounded;
  static const follow = Icons.person_add_alt_1_rounded;
  static const following = Icons.person_remove_alt_1_rounded;
  static const block = Icons.block_rounded;
  static const report = Icons.flag_outlined;
  static const share = Icons.share_outlined;
  static const thumbsUp = Icons.thumb_up_alt_outlined;
  static const thumbsUpFilled = Icons.thumb_up_alt_rounded;
  static const comment = Icons.chat_bubble_outline_rounded;
  static const draft = Icons.description_outlined;
  static const published = Icons.public_rounded;
  static const more = Icons.more_horiz_rounded;
}

/// Minimal rounded avatar: initial letter on a deterministically picked soft
/// background (doctor avatars use the palette's doctor colour).
class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({
    required this.name,
    this.size = 42,
    this.doctor = false,
    this.photoUrl,
    this.onTap,
    super.key,
  });
  final String name;
  final double size;
  final bool doctor;

  /// Absolute (resolved) photo URL; when present it is shown instead of the
  /// initial-letter fallback.
  final String? photoUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed.substring(0, 1);
    final palette = [
      colors.doctorAvatar,
      colors.primaryLight,
      colors.goldSoft,
      const Color(0xFFF4E3E8),
      const Color(0xFFE4E8F2),
    ];
    final color = palette[name.hashCode.abs() % palette.length];
    final photo = photoUrl;
    final Widget avatar;
    if (photo != null && photo.isNotEmpty) {
      avatar = Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        child: Image.network(
          photo,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (_, _, _) => Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: doctor ? colors.doctorAvatar : color,
              shape: BoxShape.circle,
            ),
            child: Text(
              letter,
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w700,
                color: colors.primaryDark,
              ),
            ),
          ),
        ),
      );
    } else {
      avatar = Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: doctor ? colors.doctorAvatar : color,
          shape: BoxShape.circle,
        ),
        child: Text(
          letter,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: colors.primaryDark,
          ),
        ),
      );
    }
    if (onTap == null) return avatar;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: avatar,
    );
  }
}

/// Header row of a post: avatar, author name, role chip and time.
class CommunityPostHeader extends StatelessWidget {
  const CommunityPostHeader({
    required this.authorName,
    required this.time,
    this.doctor = false,
    this.authorPhotoUrl,
    this.onAuthorTap,
    this.trailing,
    super.key,
  });
  final String authorName;
  final String time;
  final bool doctor;
  final String? authorPhotoUrl;
  final VoidCallback? onAuthorTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Row(
      children: [
        CommunityAvatar(
          name: authorName,
          doctor: doctor,
          photoUrl: authorPhotoUrl,
          onTap: onAuthorTap,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: InkWell(
                      onTap: onAuthorTap,
                      child: Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 21 / 15,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                  if (doctor) ...[
                    const SizedBox(width: 5),
                    Icon(
                      CommunityIcons.verified,
                      size: 16,
                      color: colors.primary,
                    ),
                  ],
                ],
              ),
              Text(time, style: TextStyle(fontSize: 12.5, color: colors.muted)),
            ],
          ),
        ),
        if (trailing != null) ...[trailing!],
      ],
    );
  }
}

/// Media block for post photos and videos. Photos render the resolved URL in
/// a networked image (with the tinted placeholder as fallback). Videos show
/// the resolved poster with a play button; tapping initialises the
/// `video_player` controller on demand (never auto-start) and disposes it
/// with the tile.
class CommunityMediaTile extends StatefulWidget {
  const CommunityMediaTile({
    super.key,
    required this.kind,
    this.url,
    this.posterUrl,
    this.resolve,
    this.height = 180,
  });
  final String kind;
  final String? url;
  final String? posterUrl;

  /// Resolves a relative `/api/…` URL to an absolute one (from the api).
  final String Function(String)? resolve;
  final double height;

  @override
  State<CommunityMediaTile> createState() => _CommunityMediaTileState();
}

class _CommunityMediaTileState extends State<CommunityMediaTile> {
  VideoPlayerController? _controller;
  bool _initializing = false;
  String? _videoError;

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _disposeController() {
    _controller?.removeListener(_onVideoUpdate);
    _controller?.dispose();
    _controller = null;
  }

  String _resolve(String url) {
    final fn = widget.resolve;
    if (fn != null) return fn(url);
    return url;
  }

  void _onVideoUpdate() {
    if (!mounted) return;
    final c = _controller;
    if (c == null) return;
    if (c.value.hasError) {
      // Drop the broken player so the next tap starts afresh.
      _disposeController();
      setState(() => _videoError = 'ভিডিওটি চালু করা যায়নি।');
      return;
    }
    setState(() {});
  }

  Future<void> _play() async {
    final url = widget.url;
    if (url == null || url.isEmpty) return;
    if (_initializing) return;
    final current = _controller;
    if (current != null) {
      await (current.value.isPlaying ? current.pause() : current.play());
      return;
    }
    setState(() {
      _initializing = true;
      _videoError = null;
    });
    final uri = Uri.tryParse(_resolve(url));
    if (uri == null) {
      setState(() {
        _initializing = false;
        _videoError = 'ভিডিওটি চালু করা যায়নি।';
      });
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    try {
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      controller.addListener(_onVideoUpdate);
      setState(() {
        _controller = controller;
        _initializing = false;
      });
      await controller.play();
      if (!mounted) return;
      setState(() {});
    } catch (_) {
      controller.dispose();
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _videoError = 'ভিডিওটি চালু করা যায়নি।';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final video = widget.kind.toUpperCase() == 'VIDEO';
    final imageUrl = widget.url;
    if (video) {
      return _buildVideo(context, colors);
    }
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Container(
        height: widget.height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
        child: Image.network(
          _resolve(imageUrl),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _placeholder(colors, false),
        ),
      );
    }
    return _placeholder(colors, false);
  }

  Widget _buildVideo(BuildContext context, CommunityColors colors) {
    final controller = _controller;
    final poster = widget.posterUrl;
    final canPlay = controller != null && controller.value.isInitialized;
    return Container(
      height: widget.height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1F3A2E),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (canPlay)
            Center(
              child: AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                image: poster != null && poster.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(_resolve(poster)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
            ),
          // Dimming + play affordance.
          Center(
            child: _initializing
                ? const CircularProgressIndicator(color: Colors.white70)
                : IconButton(
                    iconSize: 56,
                    onPressed: _play,
                    icon: Icon(
                      canPlay && controller.value.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      color: Colors.white70,
                    ),
                  ),
          ),
          if (canPlay && !_initializing)
            Positioned(
              left: 8,
              right: 8,
              bottom: 6,
              child: Text(
                '${_prettyDuration(controller.value.position)} / ${_prettyDuration(controller.value.duration)}',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
                ),
              ),
            ),
          if (_videoError != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 40,
              child: Text(
                _videoError!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  String _prettyDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _placeholder(CommunityColors colors, bool video) => Container(
    height: widget.height,
    width: double.infinity,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: video
            ? const [Color(0xFF1F3A2E), Color(0xFF2E5A43)]
            : [colors.primaryLight, colors.primaryLight.withValues(alpha: 0.6)],
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Center(
      child: Icon(
        video ? CommunityIcons.video : CommunityIcons.photo,
        size: 44,
        color: video ? Colors.white70 : colors.primary,
      ),
    ),
  );
}

/// One post card in the feed / profile lists (design 01).
class CommunityPostCard extends StatefulWidget {
  const CommunityPostCard({
    required this.post,
    required this.api,
    this.onAuthorTap,
    this.onOpenPost,
    this.onOpenComments,
    this.compact = false,
    this.flat = false,
    super.key,
  });

  /// Edge to edge without a border, as on the main home page.
  final bool flat;
  final CommunityPost post;
  final CommunityApi api;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onOpenPost;

  /// Opens the comments screen for this post. Falls back to [onOpenPost] when
  /// not provided by the caller.
  final VoidCallback? onOpenComments;
  final bool compact;

  @override
  State<CommunityPostCard> createState() => _CommunityPostCardState();
}

class _CommunityPostCardState extends State<CommunityPostCard>
    with AutomaticKeepAliveClientMixin {
  /// A post the reader has just liked must not fall back to its old count
  /// after it scrolls out of sight.
  @override
  bool get wantKeepAlive => liked != widget.post.liked;

  late bool liked = widget.post.liked;
  late int likeCount = widget.post.likeCount;
  bool busy = false;

  /// The share button is hidden when sharing is disabled or the audience is
  /// followers-only (the member can not share a followers-only post).
  bool _canShare(CommunityPost post) =>
      post.sharingEnabled && post.audience.toUpperCase() != 'FOLLOWERS';

  String _resolve(String url) => widget.api.resolveUrl(url);

  String? _resolvePhoto(String? url) {
    if (url == null || url.isEmpty) return null;
    return widget.api.resolveUrl(url);
  }

  Future<void> _toggleLike() async {
    if (busy) return;
    setState(() {
      busy = true;
      liked = !liked;
      likeCount += liked ? 1 : -1;
    });
    updateKeepAlive();
    try {
      await widget.api.toggleReaction(widget.post.id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        liked = !liked;
        likeCount += liked ? 1 : -1;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = CommunityColors.of(context);
    final post = widget.post;
    final area = post.authorArea ?? '';
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: widget.flat ? null : BorderRadius.circular(16),
        border: widget.flat ? null : Border.all(color: colors.line),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CommunityPostHeader(
            authorName: post.authorName ?? 'সদস্য',
            time:
                (area.isEmpty ? '' : '$area · ') +
                bnRelative(post.createdAt) +
                (post.scheduledAt != null
                    ? ' • ${bnTime(post.scheduledAt)}'
                    : ''),
            doctor: post.authorIsDoctor,
            authorPhotoUrl: _resolvePhoto(post.authorPhotoUrl),
            onAuthorTap: widget.onAuthorTap,
            trailing: IconButton(
              tooltip: 'আরও',
              onPressed: widget.onOpenPost,
              icon: Icon(CommunityIcons.more, color: colors.muted),
            ),
          ),
          if (!widget.compact &&
              post.bodyText != null &&
              post.bodyText!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              post.bodyText!,
              style: TextStyle(
                fontSize: 15,
                height: 23 / 15,
                color: colors.ink,
              ),
            ),
          ],
          if (widget.compact &&
              post.bodyText != null &&
              post.bodyText!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              post.bodyText!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                height: 21 / 14.5,
                color: colors.ink,
              ),
            ),
          ],
          if (post.hasMedia) ...[
            const SizedBox(height: 10),
            _PostMedia(media: post.media, resolve: _resolve),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              _ActionButton(
                icon: liked
                    ? CommunityIcons.thumbsUpFilled
                    : CommunityIcons.thumbsUp,
                label: bnNum(likeCount),
                active: liked,
                activeColor: colors.likeRed,
                onTap: _toggleLike,
              ),
              const SizedBox(width: 16),
              _ActionButton(
                icon: CommunityIcons.comment,
                label: bnNum(post.commentCount),
                onTap: widget.onOpenComments ?? widget.onOpenPost,
              ),
              const SizedBox(width: 16),
              if (_canShare(post))
                _ActionButton(
                  icon: CommunityIcons.share,
                  label: bnNum(post.shareCount),
                  onTap: () =>
                      ShareController.maybeShare(context, widget.api, post),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One photo or video, or several photos to swipe through with a counter.
class _PostMedia extends StatefulWidget {
  const _PostMedia({required this.media, required this.resolve});
  final List<CommunityPostMedia> media;
  final String Function(String) resolve;

  @override
  State<_PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<_PostMedia> {
  int _index = 0;

  Widget _tile(CommunityPostMedia media) => CommunityMediaTile(
    kind: media.kind,
    url: media.url,
    posterUrl: media.posterUrl,
    resolve: widget.resolve,
    height: 220,
  );

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    if (media.length == 1) return _tile(media.first);
    return SizedBox(
      height: 220,
      child: Stack(
        children: [
          PageView(
            onPageChanged: (value) => setState(() => _index = value),
            children: [for (final item in media) _tile(item)],
          ),
          Positioned(
            right: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${bnNum(_index + 1)}/${bnNum(media.length)}',
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small tap target with icon + count used by the post actions row.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    this.active = false,
    this.activeColor,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final Color? activeColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final color = active ? (activeColor ?? colors.primary) : colors.muted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sends a report and says honestly whether it arrived.
Future<void> sendCommunityReport(
  BuildContext context,
  CommunityApi api,
  String targetType,
  String targetId,
  String reasonCode,
) async {
  final messenger = ScaffoldMessenger.of(context);
  var message = 'রিপোর্ট পাঠানো হয়েছে। ধন্যবাদ।';
  try {
    await api.report(targetType, targetId, reasonCode);
  } catch (_) {
    message = 'রিপোর্ট পাঠানো যায়নি। আবার চেষ্টা করুন।';
  }
  if (!messenger.mounted) return;
  messenger.showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// Direct share helper used by post cards: opens the system share sheet and
/// records the share only when something was really handed over.
class ShareController {
  const ShareController._();
  static Future<bool> maybeShare(
    BuildContext context,
    CommunityApi api,
    CommunityPost post,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await shareCommunityPost(post);
    if (result != CommunityShareResult.opened && messenger.mounted) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result == CommunityShareResult.copied
                ? 'পোস্টের লেখা কপি হয়েছে। যেখানে খুশি পেস্ট করুন।'
                : 'শেয়ার করা যায়নি। আবার চেষ্টা করুন।',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    if (result == CommunityShareResult.failed) return false;
    try {
      await api.share(
        post.id,
        channel: result == CommunityShareResult.opened ? 'system' : 'copy',
      );
    } catch (_) {
      // The share itself happened; only the count is missed.
    }
    return true;
  }
}

/// A home section (design 01): title, then a horizontal row of cards. Courses,
/// shop and haat items show their picture; people show a round avatar. Doctor
/// topics list each topic with its doctors.
class CommunitySectionCard extends StatelessWidget {
  const CommunitySectionCard({
    required this.section,
    this.onCard,
    this.onSeeAll,
    this.resolve,
    this.flat = false,
    super.key,
  });
  final CommunitySection section;

  /// Opens the full list behind this section; without it no link is shown.
  final VoidCallback? onSeeAll;

  /// Edge to edge without a border, as on the main home page.
  final bool flat;
  final void Function(CommunityCard card)? onCard;

  /// Turns a relative `/api/…` picture address into a full one.
  final String Function(String)? resolve;

  static const _hints = {
    'COURSES': 'ডাক্তারদের কোর্স',
    'DOCTORS': 'যাচাইকৃত পশু চিকিৎসক',
    'TECHNICIANS': 'আপনার সেবায় টেকনিশিয়ান',
    'HAAT': 'পশু ও খামারের জিনিস কেনাবেচা',
    'SHOP_PRODUCTS': 'ওষুধ ও খামারের পণ্য',
  };

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final hint = _hints[section.source];
    final topics = section.source == 'DOCTOR_TOPICS';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: flat ? null : BorderRadius.circular(16),
        border: flat ? null : Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    section.title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                ),
                if (onSeeAll != null)
                  InkWell(
                    onTap: onSeeAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Text(
                        'সব দেখুন',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                hint,
                style: TextStyle(fontSize: 13, color: colors.muted),
              ),
            ),
          const SizedBox(height: 12),
          if (topics)
            for (final topic in section.items)
              _TopicRow(topic: topic, onCard: onCard, resolve: resolve)
          else
            _CardStrip(
              cards: section.items,
              category: section.source == 'SHOP_CATEGORIES',
              onCard: onCard,
              resolve: resolve,
            ),
        ],
      ),
    );
  }
}

/// A row that scrolls sideways and is as tall as its tallest card, so larger
/// text never clips.
class _CardStrip extends StatelessWidget {
  const _CardStrip({
    required this.cards,
    required this.onCard,
    required this.resolve,
    this.category = false,
  });
  final List<CommunityCard> cards;
  final void Function(CommunityCard card)? onCard;
  final String Function(String)? resolve;
  final bool category;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, card) in cards.indexed) ...[
            if (index > 0) const SizedBox(width: 10),
            _SectionItemCard(
              card: card,
              category: category,
              onTap: () => onCard?.call(card),
              resolve: resolve,
            ),
          ],
        ],
      ),
    ),
  );
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.onCard,
    required this.resolve,
  });
  final CommunityCard topic;
  final void Function(CommunityCard card)? onCard;
  final String Function(String)? resolve;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    topic.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                ),
                Text(
                  bnDigits(topic.subtitle),
                  style: TextStyle(fontSize: 12.5, color: colors.muted),
                ),
              ],
            ),
          ),
          _CardStrip(cards: topic.children, onCard: onCard, resolve: resolve),
        ],
      ),
    );
  }
}

class _SectionItemCard extends StatelessWidget {
  const _SectionItemCard({
    required this.card,
    required this.category,
    required this.onTap,
    required this.resolve,
  });
  final CommunityCard card;
  final bool category;
  final VoidCallback onTap;
  final String Function(String)? resolve;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final type = card.target?.type;
    final person = type == 'PROFILE';
    final raw = card.imageUrl ?? '';
    final image = raw.isEmpty ? '' : (resolve?.call(raw) ?? raw);
    // A category's badge is the key of its drawing, not something to read.
    final course = type == 'COURSE' && card.badge.isNotEmpty;
    final price = card.priceBdt ?? 0;
    final Widget picture;
    if (person) {
      picture = Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CommunityAvatar(
          name: card.title,
          size: 56,
          doctor: true,
          photoUrl: image,
        ),
      );
    } else {
      final blank = Center(
        child: Icon(
          switch (type) {
            'COURSE' => CommunityIcons.course,
            'HAAT_LISTING' => CommunityIcons.photo,
            _ => Icons.storefront_outlined,
          },
          size: 30,
          color: colors.primary,
        ),
      );
      picture = Container(
        height: category ? 64 : 92,
        width: double.infinity,
        color: colors.primaryLight,
        child: image.isEmpty
            ? blank
            : Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => blank,
              ),
      );
    }
    final align = person || category
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final textAlign = person || category ? TextAlign.center : TextAlign.start;
    return SizedBox(
      width: category
          ? 104
          : person
          ? 132
          : 168,
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              picture,
              Padding(
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: align,
                    children: [
                      Text(
                        card.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: textAlign,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                      ),
                      if (card.subtitle.isNotEmpty)
                        Text(
                          card.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: textAlign,
                          style: TextStyle(fontSize: 12, color: colors.muted),
                        ),
                      if (person && card.badge.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '★ ${bnDigits(card.badge)}',
                          style: TextStyle(fontSize: 12, color: colors.ink),
                        ),
                      ],
                      if (price > 0 || course) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (price > 0) '৳${bnNum(price)}',
                            if (course && card.badge != 'LOCKED')
                              communityBadgeLabel(card.badge),
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.primaryDark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading state.
class CommunityLoadingView extends StatelessWidget {
  const CommunityLoadingView({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: CircularProgressIndicator(
        color: CommunityColors.of(context).primary,
      ),
    ),
  );
}

/// Empty state with icon + message.
class CommunityEmptyView extends StatelessWidget {
  const CommunityEmptyView({
    required this.message,
    this.icon = Icons.inbox_outlined,
    super.key,
  });
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: colors.muted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error / offline state with a retry button.
class CommunityErrorView extends StatelessWidget {
  const CommunityErrorView({this.error, this.onRetry, super.key});
  final Object? error;
  final VoidCallback? onRetry;

  bool get offline => error is CommunityOfflineError;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final message = offline
        ? 'ইন্টারনেট সংযোগ নেই। সংযোগ ঠিক করে আবার চেষ্টা করুন।'
        : 'লোড করা যায়নি। আবার চেষ্টা করুন।';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 44,
              color: offline ? colors.warnInk : colors.errorInk,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: offline ? colors.warnInk : colors.errorInk,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('আবার চেষ্টা করুন'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.primary,
                  side: BorderSide(color: colors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Async view helper: manages loading / empty / error / data states for a
/// screen body. [build] receives the parsed data when ready.
class CommunityAsyncView<T> extends StatelessWidget {
  const CommunityAsyncView({
    required this.future,
    required this.builder,
    required this.empty,
    this.onRetry,
    super.key,
  });
  final Future<T>? future;
  final Widget Function(BuildContext context, T data) builder;
  final Widget empty;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final f = future;
    if (f == null) return empty;
    return FutureBuilder<T>(
      future: f,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const CommunityLoadingView();
        }
        if (snapshot.hasError) {
          return CommunityErrorView(error: snapshot.error, onRetry: onRetry);
        }
        final data = snapshot.data;
        if (data == null) return empty;
        return builder(context, data);
      },
    );
  }
}

/// Small selectable chip used by the composer tags.
class CommunityChoiceChip extends StatelessWidget {
  const CommunityChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? colors.primary : colors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : colors.ink,
          ),
        ),
      ),
    );
  }
}

/// Inherited scope that supplies the Community API to pushed screens.
class CommunityScope extends InheritedWidget {
  const CommunityScope({required this.api, required super.child, super.key});
  final CommunityApi api;

  static CommunityApi? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CommunityScope>()?.api;
  static CommunityApi? maybeOf(BuildContext context) => of(context);

  @override
  bool updateShouldNotify(CommunityScope oldWidget) => api != oldWidget.api;
}
