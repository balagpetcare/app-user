import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth_api.dart';
import '../../pd_ui/pd_ui.dart';
import 'onboarding_flags.dart';
import 'onboarding_screen.dart';
import 'onboarding_workflow.dart';

/// Attach this to the app's navigator (`navigatorObservers`) so the gate learns
/// when the home route is visible again after a sign-in screen was closed.
final RouteObserver<ModalRoute<dynamic>> onboardingRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();

/// Remembers, on this device and per account, that the person chose "later",
/// so the questions are not asked again at every app start.
class OnboardingSnooze {
  const OnboardingSnooze._();

  /// How long a "later" answer is respected.
  static const duration = Duration(days: 7);

  static String _key(String userId) =>
      'onboarding.later.$customerWorkflowKey.$userId';

  static Future<bool> isActive(String userId, {DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final at = prefs.getInt(_key(userId));
      if (at == null) return false;
      final elapsed = (now ?? DateTime.now()).millisecondsSinceEpoch - at;
      return elapsed >= 0 && elapsed < duration.inMilliseconds;
    } catch (_) {
      return false;
    }
  }

  static Future<void> start(String userId, {DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _key(userId),
        (now ?? DateTime.now()).millisecondsSinceEpoch,
      );
    } catch (_) {
      // Best effort: the worst case is that the question is asked again.
    }
  }
}

/// Shows the onboarding flow once, before [child], and never blocks the app:
/// any error, a signed-out user, a disabled server flag, a completed workflow
/// or a recent "later" all fall straight through to [child].
///
/// [userId] is the signed-in account (null when signed out). When it changes
/// from null to a person, the check runs then: right away if the home route is
/// visible, otherwise as soon as the sign-in screens above it are closed.
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({
    super.key,
    required this.api,
    required this.bengali,
    required this.child,
    this.userId,
    this.onCompleted,
    this.forceEnabled = false,
  });

  final AuthApi api;
  final bool bengali;
  final Widget child;
  final String? userId;

  /// Called once, after [child] is on screen, only when the workflow was
  /// completed (not when skipped), with the chosen context (`PET`, `FARM` or
  /// `BOTH`).
  final void Function(String? context)? onCompleted;

  /// Test-only bypass for the compile-time flag so widget tests can exercise
  /// the gate without a `--dart-define`. Production code never sets this.
  final bool forceEnabled;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> with RouteAware {
  bool? needsOnboarding;
  bool get _enabled => widget.forceEnabled || DynamicOnboardingFlags.enabled;
  bool _checking = false;
  bool _waitingForHomeRoute = false;
  ModalRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    final userId = widget.userId;
    if (!_enabled || userId == null) {
      needsOnboarding = false;
    } else {
      _check(userId);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (!identical(route, _route)) {
      onboardingRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) onboardingRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) return;
    final userId = widget.userId;
    if (userId == oldWidget.userId) return;
    _waitingForHomeRoute = false;
    if (userId == null) {
      // Signed out: never leave another account's questions on screen.
      needsOnboarding = false; // the rebuild that follows applies this
      return;
    }
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      _check(userId);
    } else {
      _waitingForHomeRoute = true;
    }
  }

  @override
  void dispose() {
    onboardingRouteObserver.unsubscribe(this);
    super.dispose();
  }

  /// A route above the home route was closed and home is visible again.
  @override
  void didPopNext() {
    final userId = widget.userId;
    if (!_waitingForHomeRoute || userId == null || !mounted) return;
    _waitingForHomeRoute = false;
    _check(userId);
  }

  Future<void> _check(String userId) async {
    if (_checking) return;
    _checking = true;
    var needs = false;
    try {
      if (!await OnboardingSnooze.isActive(userId)) {
        final data = unwrapOnboardingData(
          await widget.api.onboarding('GET', '/$customerWorkflowKey'),
        );
        final progress = data['progress'];
        needs = !(progress is Map && progress['status'] == 'COMPLETED');
      }
    } catch (_) {
      needs = false;
    }
    _checking = false;
    if (mounted && widget.userId == userId) {
      setState(() => needsOnboarding = needs);
    }
  }

  void _later() {
    final userId = widget.userId;
    if (userId != null) OnboardingSnooze.start(userId);
  }

  void _finish(String? chosen, {required bool completed}) {
    if (!mounted) return;
    setState(() => needsOnboarding = false);
    final callback = widget.onCompleted;
    if (completed && callback != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) callback(chosen);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final needs = needsOnboarding;
    if (needs == null) {
      return const Scaffold(backgroundColor: PdColors.bg, body: PdLoading());
    }
    if (!needs) return widget.child;
    return DynamicOnboardingPage(
      api: widget.api,
      bengali: widget.bengali,
      onLater: _later,
      onFinished: (chosen, {required completed}) =>
          _finish(chosen, completed: completed),
    );
  }
}
