/// Server-supplied workflow definitions for the dynamic customer onboarding.
///
/// The server stays the authority on validation and visibility; this code only
/// mirrors the condition grammar (`equals` / `in`) so the right screens are
/// shown. All copy comes from the server (client labels are only a fallback for
/// malformed payloads).
library;

const customerWorkflowKey = 'customer_context_v1';

/// Unwraps the `{ data: ... }` envelope used by the mobile API.
Map<String, dynamic> unwrapOnboardingData(dynamic raw) {
  final map = raw is Map ? raw : const <String, dynamic>{};
  final data = map['data'];
  return Map<String, dynamic>.from(data is Map ? data : map);
}

/// Localises ASCII digits to Bengali ones, leaving everything else intact.
String bengaliDigits(String value) {
  const map = '০১২৩৪৫৬৭৮৯';
  return value.replaceAllMapped(RegExp(r'[0-9]'), (m) => map[int.parse(m[0]!)]);
}

/// Reads a `{ bn, en }` label pair for the active language.
String onboardingLabel(Object? label, bool bengali) {
  if (label is! Map) return '';
  final text = label[bengali ? 'bn' : 'en'] ?? label['bn'] ?? label['en'];
  return text is String ? text : '';
}

/// One step of a server-supplied workflow.
class OnboardingStepDef {
  OnboardingStepDef.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String? ?? '',
      type = json['type'] as String? ?? 'single_choice',
      required = json['required'] == true,
      label = json['label'],
      help = json['help'],
      options = (json['options'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      optionLabels = json['optionLabels'] is Map
          ? Map<String, dynamic>.from(json['optionLabels'] as Map)
          : const {},
      condition = json['condition'] is Map
          ? Map<String, dynamic>.from(json['condition'] as Map)
          : null;

  final String id;
  final String type;
  final bool required;
  final Object? label;
  final Object? help;
  final List<String> options;
  final Map<String, dynamic> optionLabels;
  final Map<String, dynamic>? condition;

  bool appliesTo(Map<String, Object?> answers) {
    final rule = condition;
    if (rule == null) return true;
    final value = answers[rule['field']];
    if (value == null) return false;
    if (rule['equals'] != null) return value == rule['equals'];
    final allowed = rule['in'];
    return allowed is List && allowed.contains(value.toString());
  }
}
