/// Localised copy for the dynamic customer onboarding screens.
///
/// Every Bengali string below is new copy that has NOT yet been reviewed by a
/// native speaker. They are marked `// needsReview` so none ships unreviewed.
library;

class OnboardingStrings {
  const OnboardingStrings._();

  static const titleBn = 'শুরু করি'; // needsReview
  static const titleEn = 'Get started';

  static const stepOfBn = 'ধাপ @current / @total'; // needsReview
  static const stepOfEn = 'Step @current of @total';

  /// Progress bar announcement for screen readers.
  static const progressSemanticsBn = 'ধাপ @current, মোট @total'; // needsReview
  static const progressSemanticsEn = 'Step @current of @total';

  static const loadingBn = 'লোড হচ্ছে…'; // needsReview
  static const loadingEn = 'Loading…';

  static const slowBn = 'এখনও লোড হচ্ছে… একটু বেশি সময় লাগছে।'; // needsReview
  static const slowEn = 'Still loading… this is taking longer than usual.';

  static const loadErrorTitleBn = 'শুরুর ধাপ লোড হয়নি'; // needsReview
  static const loadErrorTitleEn = 'Could not load setup';

  static const loadErrorMessageBn =
      'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন, অথবা পরে করুন।'; // needsReview
  static const loadErrorMessageEn =
      'Check your connection and try again, or do it later.';

  static const offlineTitleBn = 'ইন্টারনেট সংযোগ নেই'; // needsReview
  static const offlineTitleEn = 'No internet connection';

  static const offlineMessageBn =
      'সংযোগ ফিরে এলে আবার চেষ্টা করুন। আপনার উত্তরগুলো নিরাপদে সংরক্ষিত আছে।'; // needsReview
  static const offlineMessageEn =
      'Try again when you are back online. Your answers are saved safely.';

  static const emptyTitleBn = 'এখনো কোনো প্রশ্ন নেই'; // needsReview
  static const emptyTitleEn = 'No questions yet';

  static const emptyBodyBn = 'কিছুক্ষণ পরে আবার চেষ্টা করুন।'; // needsReview
  static const emptyBodyEn = 'Please try again in a moment.';

  static const retryBn = 'আবার চেষ্টা করুন'; // needsReview
  static const retryEn = 'Try again';

  static const laterBn = 'পরে করব'; // needsReview
  static const laterEn = 'Do it later';

  static const previousBn = 'পূর্ববর্তী'; // needsReview
  static const previousEn = 'Previous';

  static const continueBn = 'চালিয়ে যান'; // needsReview
  static const continueEn = 'Continue';

  static const finishBn = 'শেষ করুন'; // needsReview
  static const finishEn = 'Finish';

  static const multiChoiceHintBn = 'একাধিক বেছে নেওয়া যাবে।'; // needsReview
  static const multiChoiceHintEn = 'You can choose more than one.';

  static const saveErrorTitleBn = 'সংরক্ষণ হয়নি'; // needsReview
  static const saveErrorTitleEn = 'Not saved';

  static const saveErrorMessageBn =
      'সংরক্ষণ করা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।'; // needsReview
  static const saveErrorMessageEn =
      'Could not save. Check your connection and try again.';

  static const saveSlowBn = 'সংরক্ষণ হতে একটু বেশি সময় লাগছে…'; // needsReview
  static const saveSlowEn = 'Saving is taking longer than usual…';

  static const savedBn = 'সংরক্ষিত হয়েছে'; // needsReview
  static const savedEn = 'Saved';

  /// Completion confirmation screen (shown once, after the workflow is done).
  static const doneTitleBn = 'সেটআপ সম্পন্ন'; // needsReview
  static const doneTitleEn = 'Setup complete';

  static const doneBodyBn =
      'আপনার পছন্দগুলো সংরক্ষিত হয়েছে। এখন থেকে আপনার জন্য প্রাসঙ্গিক সেবা দেখানো হবে।'; // needsReview
  static const doneBodyEn =
      'Your choices are saved. From now on you will see services that matter to you.';

  static const doneActionBn = 'চলুন শুরু করি'; // needsReview
  static const doneActionEn = "Let's get started";
}

/// Resolves a per-language string pair.
String obStr(String bn, String en, bool bengali) => bengali ? bn : en;
