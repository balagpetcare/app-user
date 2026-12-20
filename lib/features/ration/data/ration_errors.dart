import '../../auth/auth_api.dart';

enum RationRecovery {
  unavailable,
  weight,
  library,
  emergency,
  validation,
  retry,
  signIn,
}

class RationFailure {
  const RationFailure(this.bn, this.en, this.recovery);
  final String bn, en;
  final RationRecovery recovery;
  static RationFailure from(Object error) {
    final e = error is ApiException ? error : null;
    if (e?.statusCode == 401) {
      return const RationFailure(
        'আবার লগইন করুন।',
        'Sign in again.',
        RationRecovery.signIn,
      );
    }
    if (e?.statusCode == 503) {
      return const RationFailure(
        'রেশন সেবা এখনো চালু হয়নি',
        'Ration service is not available yet',
        RationRecovery.unavailable,
      );
    }
    return switch (e?.code) {
      'WEIGHT_REQUIRED' || 'WEIGHT_STALE' => const RationFailure(
        'নিশ্চিত ওজন দিন, তারপর আবার হিসাব করুন।',
        'Confirm the weight, then calculate again.',
        RationRecovery.weight,
      ),
      'FARM_LIBRARY_EMPTY' ||
      'FEED_NOT_IN_LIBRARY' ||
      'FEED_UNAVAILABLE' => const RationFailure(
        'খামারের খাদ্য-ভাণ্ডার হালনাগাদ করুন।',
        'Update the farm feed library.',
        RationRecovery.library,
      ),
      'RATION_LOCKED' || 'EMERGENCY_REASON_NEEDED' => const RationFailure(
        'দানাদার বদলাতে জরুরি কারণ দিন।',
        'Provide an emergency reason to change concentrates.',
        RationRecovery.emergency,
      ),
      _ when e?.statusCode == 422 => const RationFailure(
        'তথ্যগুলো যাচাই করে আবার চেষ্টা করুন।',
        'Check the inputs and try again.',
        RationRecovery.validation,
      ),
      _ => const RationFailure(
        'হিসাব করা যায়নি। সংযোগ দেখে আবার চেষ্টা করুন।',
        'Could not complete the request. Check your connection and retry.',
        RationRecovery.retry,
      ),
    };
  }
}
