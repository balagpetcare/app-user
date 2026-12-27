/// Compile-time switch (`--dart-define=DYNAMIC_ONBOARDING_ENABLED=true`). The
/// server has its own switch; both must be on before anyone sees this flow.
class DynamicOnboardingFlags {
  const DynamicOnboardingFlags._();
  static const enabled = bool.fromEnvironment('DYNAMIC_ONBOARDING_ENABLED');
}
