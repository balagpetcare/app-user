/// Public entry point for the dynamic customer onboarding.
///
/// Keeps the previous file path and public API so `main.dart` and existing
/// tests keep working. Implementation lives in `onboarding/`.
library;

export 'onboarding/onboarding_flags.dart' show DynamicOnboardingFlags;
export 'onboarding/onboarding_gate.dart'
    show OnboardingGate, OnboardingSnooze, onboardingRouteObserver;
export 'onboarding/onboarding_screen.dart'
    show DynamicOnboardingPage, isOfflineError;
export 'onboarding/onboarding_workflow.dart'
    show OnboardingStepDef, customerWorkflowKey;
