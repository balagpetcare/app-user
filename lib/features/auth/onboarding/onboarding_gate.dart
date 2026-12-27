import 'package:material_ui/material_ui.dart';

import '../auth_api.dart';
import '../../pd_ui/pd_ui.dart';
import 'onboarding_flags.dart';
import 'onboarding_screen.dart';
import 'onboarding_workflow.dart';

/// Shows the onboarding flow once, before [child], and never blocks the app:
/// any error, a signed-out user, a disabled server flag or a completed workflow
/// all fall straight through to [child].
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({
    super.key,
    required this.api,
    required this.bengali,
    required this.child,
    this.onCompleted,
  });

  final AuthApi api;
  final bool bengali;
  final Widget child;

  /// Called once, after [child] is on screen, only when the workflow was
  /// completed (not when skipped), with the chosen context (`PET`, `FARM` or
  /// `BOTH`).
  final void Function(String? context)? onCompleted;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  bool? needsOnboarding;

  @override
  void initState() {
    super.initState();
    if (!DynamicOnboardingFlags.enabled) {
      needsOnboarding = false;
    } else {
      _check();
    }
  }

  Future<void> _check() async {
    var needs = false;
    try {
      final data = unwrapOnboardingData(
        await widget.api.onboarding('GET', '/$customerWorkflowKey'),
      );
      final progress = data['progress'];
      needs = !(progress is Map && progress['status'] == 'COMPLETED');
    } catch (_) {
      needs = false;
    }
    if (mounted) setState(() => needsOnboarding = needs);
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
      onFinished: (chosen, {required completed}) => _finish(chosen, completed: completed),
    );
  }
}
