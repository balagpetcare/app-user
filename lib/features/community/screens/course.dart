import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'profile.dart';

/// Course page + player (design 04): hero header, player area, lesson list
/// with free / lock states, purchase button when not entitled. Prices come
/// only from the API. Purchase opens the same payment window the Shop uses
/// (`pranidoctor/payment`), then verifies the order — success only when
/// `owned` is true. Playback is HLS via `playlistUrl`, resumed at `resumeAt`,
/// with progress saved at most every 15 s and on pause/exit.
class CommunityCourseScreen extends StatefulWidget {
  const CommunityCourseScreen({
    super.key,
    this.api,
    required this.courseId,
    this.playbackBuilder,
  });
  final CommunityApi? api;
  final String courseId;

  /// Overridable in tests/goldens to render a deterministic playback area
  /// instead of touching the platform video plugin.
  final Widget Function(
    BuildContext context,
    CommunityCourse course,
    CommunityLesson lesson,
  )?
  playbackBuilder;

  @override
  State<CommunityCourseScreen> createState() => _CommunityCourseScreenState();
}

class _CommunityCourseScreenState extends State<CommunityCourseScreen> {
  CommunityApi? _api;
  Future<CommunityCourse>? _future;
  bool _purchasing = false;
  bool _verifying = false;
  String? _selectedLessonId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) {
        _future = api.course(widget.courseId);
      }
    }
  }

  void _reload() {
    final api = _api;
    if (api == null) return;
    setState(() {
      _future = api.course(widget.courseId);
    });
  }

  Future<void> _purchase() async {
    final api = _api;
    if (api == null || _purchasing || _verifying) return;
    setState(() {
      _purchasing = true;
      _verifying = false;
    });
    try {
      final order = await api.purchaseCourse(widget.courseId);
      if (!mounted) return;
      final status = (order['status'] ?? '').toString().toUpperCase();
      if (status == 'OWNED') {
        // Already owned (e.g. free course or an earlier purchase).
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('কোর্সটি কেনা হয়েছে। ধন্যবাদ!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _reload();
        return;
      }
      final redirectUrl = (order['redirectUrl'] ?? '').toString();
      final orderId = (order['orderId'] ?? '').toString();
      if (redirectUrl.isEmpty || orderId.isEmpty) {
        throw const CommunityApiException('পেমেন্ট শুরু করা যায়নি।');
      }
      // Same payment window the Shop uses.
      final opened = await openPaymentWindow(context, redirectUrl);
      if (!mounted) return;
      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('পেমেন্ট উইন্ডো খোলা যায়নি। আবার চেষ্টা করুন।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      setState(() {
        _purchasing = false;
        _verifying = true;
      });
      final verified = await api.verifyOrder(orderId);
      if (!mounted) return;
      final owned = verified['owned'] == true;
      final verifiedStatus = (verified['status'] ?? '')
          .toString()
          .toUpperCase();
      if (owned) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('কোর্সটি কেনা হয়েছে। ধন্যবাদ!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _reload();
      } else if (verifiedStatus == 'PENDING') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'পেমেন্ট প্রক্রিয়াধীন রয়েছে। কিছুক্ষণ পর আবার চেষ্টা করুন।',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('পেমেন্ট সম্পন্ন হয়নি। আবার চেষ্টা করুন।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on CommunityApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.message.isEmpty
                ? 'কেনাকাটা সম্পন্ন হয়নি। আবার চেষ্টা করুন।'
                : error.message,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('কেনাকাটা সম্পন্ন হয়নি। আবার চেষ্টা করুন।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _purchasing = false;
          _verifying = false;
        });
      }
    }
  }

  Future<bool> openPaymentWindow(
    BuildContext context,
    String redirectUrl,
  ) async {
    final url = Uri.tryParse(redirectUrl);
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      return false;
    }
    try {
      await const NativeMethodChannelApp().paymentCheckout(url, 'পেমেন্ট');
      return true;
    } catch (_) {
      return false;
    }
  }

  void _playLesson(CommunityCourse course, CommunityLesson lesson) {
    if (lesson.locked && !course.owned) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('পাঠটি কিনলে দেখতে পারবেন।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _selectedLessonId = lesson.id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final api = _api;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'পাঠশালা',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: api == null
          ? const SizedBox.shrink()
          : CommunityAsyncView<CommunityCourse>(
              future: _future,
              onRetry: _reload,
              empty: const CommunityEmptyView(message: 'কোর্স পাওয়া যায়নি'),
              builder: (context, course) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _PlayerAreaHost(
                      course: course,
                      lesson: _selectedLesson(course),
                      api: api,
                      selectedLessonId: _selectedLessonId,
                      onSelect: (lesson) => _playLesson(course, lesson),
                      builderOverride: widget.playbackBuilder,
                    ),
                    const SizedBox(height: 14),
                    _CourseIntro(
                      course: course,
                      photoUrl: api.resolveUrl(course.doctorPhotoUrl ?? ''),
                      onDoctor: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CommunityProfileScreen(
                            api: api,
                            userId: course.doctorId,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _PurchaseBar(
                      course: course,
                      busy: _purchasing,
                      verifying: _verifying,
                      onPurchase: _purchase,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'পাঠসমূহ · ${bnNum(course.lessons.length)}টি',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        children: [
                          for (final (index, lesson)
                              in course.lessons.indexed) ...[
                            if (index > 0)
                              Divider(height: 1, color: colors.line),
                            _LessonTile(
                              number: index + 1,
                              lesson: lesson,
                              selected:
                                  lesson.id == _selectedLesson(course)?.id,
                              onTap: () => _playLesson(course, lesson),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  CommunityLesson? _selectedLesson(CommunityCourse course) {
    if (_selectedLessonId == null) {
      return course.lessons.isEmpty ? null : course.lessons.first;
    }
    for (final lesson in course.lessons) {
      if (lesson.id == _selectedLessonId) return lesson;
    }
    return course.lessons.isEmpty ? null : course.lessons.first;
  }
}

/// Tiny wrapper over the native payment channel so tests can intercept it.
abstract class MethodChannelApp {
  const MethodChannelApp();
  Future<void> paymentCheckout(Uri url, String title);
}

class NativeMethodChannelApp extends MethodChannelApp {
  const NativeMethodChannelApp();
  @override
  Future<void> paymentCheckout(Uri url, String title) async {
    await const MethodChannel(
      'pranidoctor/payment',
    ).invokeMethod<String>('checkout', {
      'url': url.toString(),
      'apiOrigin': 'https://${url.host}',
      'title': title,
      'allowedHosts': const String.fromEnvironment('EPS_CHECKOUT_ALLOWED_HOSTS')
          .split(',')
          .map((host) => host.trim().toLowerCase())
          .where((host) => host.isNotEmpty)
          .toList(),
    });
  }
}

/// Course name, its doctor and what it is about (design 04).
class _CourseIntro extends StatelessWidget {
  const _CourseIntro({
    required this.course,
    required this.photoUrl,
    required this.onDoctor,
  });
  final CommunityCourse course;
  final String photoUrl;
  final VoidCallback onDoctor;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          course.title,
          style: TextStyle(
            fontSize: 20,
            height: 1.35,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        if (course.doctorName.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: course.doctorId.isEmpty ? null : onDoctor,
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                CommunityAvatar(
                  name: course.doctorName,
                  size: 30,
                  doctor: true,
                  photoUrl: photoUrl,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    course.doctorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(CommunityIcons.verified, size: 16, color: colors.primary),
              ],
            ),
          ),
        ],
        if (course.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            course.description,
            style: TextStyle(fontSize: 14.5, height: 1.5, color: colors.muted),
          ),
        ],
      ],
    );
  }
}

/// Host for the player area: delegates to the injected builder when provided
/// (tests/goldens), otherwise shows the real video player.
class _PlayerAreaHost extends StatelessWidget {
  const _PlayerAreaHost({
    required this.course,
    required this.lesson,
    required this.api,
    required this.selectedLessonId,
    required this.onSelect,
    required this.builderOverride,
  });
  final CommunityCourse course;
  final CommunityLesson? lesson;
  final CommunityApi api;
  final String? selectedLessonId;
  final ValueChanged<CommunityLesson> onSelect;
  final Widget Function(
    BuildContext context,
    CommunityCourse course,
    CommunityLesson lesson,
  )?
  builderOverride;

  @override
  Widget build(BuildContext context) {
    final lesson = this.lesson;
    if (lesson == null) return const _PlayerArea(lesson: null);
    final override = builderOverride;
    if (override != null) return override(context, course, lesson);
    return _HlsPlayerArea(
      key: ValueKey('${course.id}:${lesson.id}'),
      api: api,
      course: course,
      lesson: lesson,
      onSelect: onSelect,
    );
  }
}

/// Real HLS player area using `video_player`.
class _HlsPlayerArea extends StatefulWidget {
  const _HlsPlayerArea({
    super.key,
    required this.api,
    required this.course,
    required this.lesson,
    required this.onSelect,
  });
  final CommunityApi api;
  final CommunityCourse course;
  final CommunityLesson lesson;
  final ValueChanged<CommunityLesson> onSelect;

  @override
  State<_HlsPlayerArea> createState() => _HlsPlayerAreaState();
}

class _HlsPlayerAreaState extends State<_HlsPlayerArea> {
  VideoPlayerController? _controller;
  CommunityJson? _playback;
  bool _loading = false;
  String? _error;
  Timer? _expiryTimer;
  Timer? _progressDebounce;
  int _lastSavedSecond = 0;
  bool _completed = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    // Report progress on exit (position saved when the user paused; here we
    // capture whatever position was last reached).
    final controller = _controller;
    if (controller != null && controller.value.position.inSeconds > 0) {
      unawaited(
        widget.api
            .saveLessonProgress(
              widget.course.id,
              widget.lesson.id,
              controller.value.position.inSeconds,
            )
            .catchError((_) {}),
      );
    }
    _expiryTimer?.cancel();
    _progressDebounce?.cancel();
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  bool get _isFreeOrOwned => widget.lesson.isFree || widget.course.owned;

  Future<void> _load() async {
    if (!_isFreeOrOwned) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final playback = await widget.api.lessonPlayback(
        widget.course.id,
        widget.lesson.id,
      );
      if (_disposed || !mounted) return;
      final playlist = (playback['playlistUrl'] ?? '').toString();
      if (playlist.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'পাঠটি এখনো প্রস্তুত নয়।';
        });
        return;
      }
      final expiresAt = DateTime.tryParse(
        (playback['expiresAt'] ?? '').toString(),
      );
      setState(() {
        _playback = playback;
        _loading = false;
      });
      _scheduleExpiry(expiresAt);
      await _createController(playlist, playback);
    } on CommunityApiException catch (error) {
      if (_disposed || !mounted) return;
      if (error.code == 'COURSE_LOCKED' || error.statusCode == 403) {
        // Entitlement changed under us: reload the course so the UI shows the
        // purchase bar again.
        setState(() => _error = 'পাঠটি কিনলে দেখতে পারবেন।');
        // The parent handles reload via its own state; notify by popping back.
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message.isEmpty
            ? 'পাঠটি চালু করা যায়নি।'
            : error.message;
      });
    } catch (_) {
      if (_disposed || !mounted) return;
      setState(() {
        _loading = false;
        _error = 'পাঠটি চালু করা যায়নি। আবার চেষ্টা করুন।';
      });
    }
  }

  void _scheduleExpiry(DateTime? expiresAt) {
    _expiryTimer?.cancel();
    if (expiresAt == null) return;
    final delay = expiresAt.difference(DateTime.now());
    if (delay <= Duration.zero) return;
    _expiryTimer = Timer(delay, () {
      if (_disposed || !mounted) return;
      // Signed link expired: fetch a fresh one and swap the controller.
      final old = _controller;
      _controller = null;
      old?.removeListener(_onControllerUpdate);
      old?.dispose();
      _lastSavedSecond = 0;
      _load();
    });
  }

  Future<void> _createController(
    String playlist,
    CommunityJson playback,
  ) async {
    final uri = Uri.tryParse(widget.api.resolveUrl(playlist));
    if (uri == null) {
      setState(() => _error = 'পাঠটি চালু করা যায়নি।');
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    try {
      await controller.initialize();
      if (_disposed || !mounted) {
        controller.dispose();
        return;
      }
      final resume = ((playback['resumeAt'] ?? 0) as num).toInt();
      if (resume > 0) {
        await controller.seekTo(Duration(seconds: resume));
      }
      controller.addListener(_onControllerUpdate);
      setState(() => _controller = controller);
      // Do not auto-start playback: the user starts it via the play button.
      _scheduleExpiry(
        DateTime.tryParse((playback['expiresAt'] ?? '').toString()),
      );
    } catch (error) {
      controller.dispose();
      if (_disposed || !mounted) return;
      final message = error is PlatformException ? error.message : null;
      if (message?.contains('403') == true || error is CommunityApiException) {
        setState(() => _error = 'পাঠটি কিনলে দেখতে পারবেন।');
        return;
      }
      setState(() => _error = 'পাঠটি চালু করা যায়নি। আবার চেষ্টা করুন।');
    }
  }

  void _onControllerUpdate() {
    final controller = _controller;
    if (controller == null || _disposed || !mounted) return;
    // Keeps the clock, seek bar and play/pause icon in step with the video.
    setState(() {});
    final position = controller.value.position.inSeconds;
    if (controller.value.isCompleted && !_completed) {
      _completed = true;
      _saveProgress(position, completed: true);
    }
    // Save at most every 15 s while playing.
    if (!controller.value.isPlaying) return;
    if (position - _lastSavedSecond >= 15) {
      _lastSavedSecond = position;
      _saveProgress(position);
    }
  }

  void _saveProgress(int seconds, {bool completed = false}) {
    final controller = _controller;
    if (controller == null) return;
    _progressDebounce?.cancel();
    _progressDebounce = Timer(const Duration(milliseconds: 400), () {
      if (_disposed || !mounted) return;
      widget.api
          .saveLessonProgress(
            widget.course.id,
            widget.lesson.id,
            seconds,
            completed: completed,
          )
          .catchError((_) {});
    });
  }

  void _pauseAndSave() {
    final controller = _controller;
    if (controller == null) return;
    controller.pause();
    _saveProgress(controller.value.position.inSeconds);
  }

  void _togglePlayPause() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      _pauseAndSave();
    } else {
      if (_completed &&
          controller.value.position >= controller.value.duration) {
        controller.seekTo(Duration.zero);
      }
      controller.play();
    }
  }

  void _seekTo(double seconds) {
    final controller = _controller;
    if (controller == null) return;
    final target = seconds.clamp(
      0,
      controller.value.duration.inSeconds.toDouble(),
    );
    controller.seekTo(Duration(milliseconds: (target * 1000).round()));
  }

  void _toggleFullscreen() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullscreenPlayerScreen(
          controller: controller,
          title: widget.lesson.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final error = _error;
    final playback = _playback;
    if (error != null) {
      return _PlayerArea(
        lesson: widget.lesson,
        error: error,
        onRetry: error == 'পাঠটি কিনলে দেখতে পারবেন।' ? null : _load,
      );
    }
    if (controller == null) {
      final poster = playback != null
          ? (playback['posterUrl'] ?? '').toString()
          : '';
      return _PlayerArea(
        lesson: widget.lesson,
        posterUrl: poster.isEmpty ? null : widget.api.resolveUrl(poster),
        loading: _loading,
        onPlay: _isFreeOrOwned ? _load : null,
      );
    }
    final duration = controller.value.duration.inSeconds;
    final position = controller.value.position.inSeconds.clamp(0, duration);
    return Container(
      height: 180,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1B3A2D),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          Center(
            child: IconButton(
              iconSize: 52,
              onPressed: _togglePlayPause,
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_fill_rounded,
                color: Colors.white70,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _PcControlBar(
              position: position,
              duration: duration,
              isPlaying: controller.value.isPlaying,
              onPlayPause: _togglePlayPause,
              onSeek: _seekTo,
              onFullscreen: _toggleFullscreen,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared player control bar (seek slider + elapsed/total time + play/pause
/// + fullscreen). Used by the inline player and the fullscreen route.
class _PcControlBar extends StatelessWidget {
  const _PcControlBar({
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onSeek,
    required this.onFullscreen,
  });
  final int position;
  final int duration;
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final ValueChanged<double> onSeek;
  final VoidCallback onFullscreen;

  String _clock(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 2, 6, 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black54],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: isPlaying ? 'বিরাম দিন' : 'চালু করুন',
            onPressed: onPlayPause,
            icon: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 22,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
          ),
          Text(
            _clock(position),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white30,
                thumbColor: Colors.white,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              ),
              child: Slider(
                value: position.toDouble(),
                max: duration.toDouble() > 0 ? duration.toDouble() : 1,
                onChanged: onSeek,
              ),
            ),
          ),
          Text(
            _clock(duration),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
          IconButton(
            tooltip: 'ফুল স্ক্রিন',
            onPressed: onFullscreen,
            icon: const Icon(
              Icons.fullscreen_rounded,
              color: Colors.white,
              size: 20,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

/// Full-screen player route: reuses the same controller so playback state and
/// position continue seamlessly.
class _FullscreenPlayerScreen extends StatefulWidget {
  const _FullscreenPlayerScreen({
    required this.controller,
    required this.title,
  });
  final VideoPlayerController controller;
  final String title;

  @override
  State<_FullscreenPlayerScreen> createState() =>
      _FullscreenPlayerScreenState();
}

class _FullscreenPlayerScreenState extends State<_FullscreenPlayerScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (widget.controller.value.aspectRatio > 1) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _togglePlayPause() {
    final c = widget.controller;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      c.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final duration = c.value.duration.inSeconds;
    final position = c.value.position.inSeconds.clamp(0, duration);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio,
                child: VideoPlayer(c),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'বন্ধ করুন',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: IconButton(
                iconSize: 64,
                onPressed: _togglePlayPause,
                icon: Icon(
                  c.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  color: Colors.white70,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _PcControlBar(
                position: position,
                duration: duration,
                isPlaying: c.value.isPlaying,
                onPlayPause: _togglePlayPause,
                onSeek: (v) {
                  c.seekTo(Duration(milliseconds: (v * 1000).round()));
                },
                onFullscreen: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Static player area (poster + play). Used when nothing is selected, while
/// loading, or when the lesson is locked.
class _PlayerArea extends StatelessWidget {
  const _PlayerArea({
    required this.lesson,
    this.posterUrl,
    this.loading = false,
    this.error,
    this.onPlay,
    this.onRetry,
  });
  final CommunityLesson? lesson;
  final String? posterUrl;
  final bool loading;
  final String? error;
  final VoidCallback? onPlay;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final poster = posterUrl;
    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1B3A2D),
        borderRadius: BorderRadius.circular(18),
        image: poster != null && poster.isNotEmpty
            ? DecorationImage(image: NetworkImage(poster), fit: BoxFit.cover)
            : null,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const CircularProgressIndicator(color: Colors.white70)
            else if (error != null) ...[
              Icon(
                Icons.error_outline_rounded,
                color: error == 'পাঠটি কিনলে দেখতে পারবেন।'
                    ? const Color(0xFFFFC2A8)
                    : Colors.white70,
                size: 34,
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('আবার চেষ্টা করুন'),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                ),
              ],
            ] else ...[
              InkWell(
                onTap: onPlay,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: onPlay == null ? Colors.white12 : Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                lesson?.title ?? 'পাঠ নির্বাচন করুন',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.number,
    required this.lesson,
    required this.selected,
    required this.onTap,
  });
  final int number;
  final CommunityLesson lesson;
  final bool selected;
  final VoidCallback onTap;

  static String _length(int seconds) {
    String two(int value) => bnDigits(value.toString().padLeft(2, '0'));
    return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final locked = lesson.locked;
    return Material(
      color: selected ? colors.primaryLight : colors.surface,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: selected ? colors.primary : colors.bg,
          child: Text(
            bnNum(number),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : colors.ink,
            ),
          ),
        ),
        title: Text(
          lesson.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: colors.ink,
          ),
        ),
        subtitle: Text(
          [
            if (locked) 'কিনলে খুলবে' else if (lesson.isFree) 'ফ্রি',
            if (lesson.durationSec > 0) _length(lesson.durationSec),
            if (lesson.completed) 'দেখা হয়েছে',
          ].join(' · '),
          style: TextStyle(
            fontSize: 12.5,
            color: locked ? colors.muted : colors.primary,
          ),
        ),
        trailing: Icon(
          locked
              ? CommunityIcons.lock
              : lesson.completed
              ? Icons.check_rounded
              : Icons.play_arrow_rounded,
          color: locked ? colors.muted : colors.primary,
        ),
      ),
    );
  }
}

/// Price and buy button (design 04). Someone who owns the course, its doctor
/// and visitors of a free course see a short state line instead.
class _PurchaseBar extends StatelessWidget {
  const _PurchaseBar({
    required this.course,
    required this.busy,
    required this.verifying,
    required this.onPurchase,
  });
  final CommunityCourse course;
  final bool busy;
  final bool verifying;
  final VoidCallback onPurchase;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final working = busy || verifying;
    final state = course.mine
        ? 'এটি আপনার কোর্স'
        : course.owned
        ? 'কোর্সটি কেনা হয়েছে'
        : course.isFree
        ? 'ফ্রি কোর্স'
        : null;
    final free = course.lessons.where((l) => l.isFree).length;
    final rest = course.lessons.length - free;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      child: state != null
          ? Row(
              children: [
                Icon(Icons.check_circle_rounded, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'পুরো কোর্স',
                  style: TextStyle(fontSize: 13, color: colors.muted),
                ),
                Text(
                  '৳${bnNum(course.priceBdt)}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                if (free > 0 && rest > 0)
                  Text(
                    '${bnNum(free)}টি পাঠ ফ্রি, বাকি ${bnNum(rest)}টি কিনে দেখুন',
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: working ? null : onPurchase,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  child: Text(
                    verifying
                        ? 'পেমেন্ট নিশ্চিত হচ্ছে…'
                        : busy
                        ? 'কেনাকাটা হচ্ছে…'
                        : 'কোর্স কিনুন',
                  ),
                ),
              ],
            ),
    );
  }
}
