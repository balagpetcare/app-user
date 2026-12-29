import '../../auth/auth_api.dart';

/// What the customer can do about a failed shop call. The widget decides where it appears:
/// [blocking] problems go in a centred dialog, the rest at the field or in the row.
enum ShopRecovery {
  /// Sign in, then come back to the same place.
  signIn,

  /// The phone is offline or the server did not answer.
  offline,

  /// Something on the row is wrong (quantity, phone, note).
  field,

  /// The cart or the price moved: re-quote and show the change.
  priceChanged,

  /// The server said no for a reason the customer can read.
  refused,

  /// Try again; nothing was written.
  retry,
}

class ShopFailure implements Exception {
  const ShopFailure(this.bn, this.en, this.recovery, {this.code});

  final String bn;
  final String en;
  final ShopRecovery recovery;
  final String? code;

  bool get blocking => recovery != ShopRecovery.field;

  /// Every server code the shop can answer with, mapped once. An unknown code keeps the server's
  /// own Bengali message, because it was written for the customer.
  static ShopFailure from(Object error) {
    final api = error is ApiException ? error : null;
    if (api == null) {
      return const ShopFailure(
        'কিছু একটা ভুল হয়েছে। আবার চেষ্টা করুন।',
        'Something went wrong. Try again.',
        ShopRecovery.retry,
      );
    }
    if (api.statusCode == 401 || api.statusCode == 403) {
      return const ShopFailure(
        'এটি দেখতে আবার লগইন করুন।',
        'Sign in to see this.',
        ShopRecovery.signIn,
        code: 'UNAUTHORIZED',
      );
    }
    final mapped = _byCode(api.code);
    if (mapped != null) {
      return ShopFailure(
        api.message.isEmpty ? mapped.bn : api.message,
        mapped.en,
        mapped.recovery,
        code: api.code,
      );
    }
    if (api.statusCode == 409) {
      return ShopFailure(
        api.message.isEmpty ? 'তথ্য বদলে গেছে। আবার দেখে নিন।' : api.message,
        'Something changed. Check again.',
        ShopRecovery.priceChanged,
        code: api.code,
      );
    }
    if (api.statusCode == 422) {
      return ShopFailure(
        api.message.isEmpty ? 'তথ্যগুলো যাচাই করুন।' : api.message,
        'Check the details and try again.',
        ShopRecovery.field,
        code: api.code,
      );
    }
    if (api.statusCode == 429) {
      return ShopFailure(
        'একটু পরে আবার চেষ্টা করুন।',
        'Please wait a moment and try again.',
        ShopRecovery.retry,
        code: api.code,
      );
    }
    if (api.statusCode == null) {
      // A transport failure carries no server text worth showing, and the transport's own wording
      // is English-only. Use the shop's own sentence in both languages.
      return ShopFailure(
        'ইন্টারনেট সংযোগ নেই।',
        'No internet connection.',
        ShopRecovery.offline,
        code: 'OFFLINE',
      );
    }
    return ShopFailure(
      api.message.isEmpty ? 'অনুরোধটি সম্পন্ন হয়নি।' : api.message,
      'The request did not complete.',
      ShopRecovery.retry,
      code: api.code,
    );
  }
}

typedef _Mapped = ({String bn, String en, ShopRecovery recovery});

_Mapped? _byCode(String? code) => switch (code) {
  'CART_EMPTY' => (
    bn: 'ঝুড়িতে কোনো পণ্য নেই।',
    en: 'The cart is empty.',
    recovery: ShopRecovery.field,
  ),
  'OUT_OF_STOCK' => (
    bn: 'কিছু পণ্য এখন মজুদে নেই। সরিয়ে নিয়ে আবার চেষ্টা করুন।',
    en: 'Some items are out of stock. Remove them and try again.',
    recovery: ShopRecovery.priceChanged,
  ),
  'PRICE_CHANGED' => (
    bn: 'দাম বদলেছে। ঝুড়িটি আবার দেখে নিন।',
    en: 'The price changed. Review the cart.',
    recovery: ShopRecovery.priceChanged,
  ),
  'ADDRESS_REQUIRED' => (
    bn: 'ডেলিভারির ঠিকানা বেছে নিন।',
    en: 'Choose a delivery address.',
    recovery: ShopRecovery.field,
  ),
  'ADDRESS_LIMIT' => (
    bn: 'সর্বোচ্চ ঠিকানা সংখ্যা পূরণ হয়েছে। একটি মুছে আবার যোগ করুন।',
    en: 'The address limit is reached. Delete one and add another.',
    recovery: ShopRecovery.refused,
  ),
  'PRESCRIPTION_REQUIRED' => (
    bn: 'প্রেসক্রিপশন ছাড়া এই ওষুধ কেনা যায় না।',
    en: 'This medicine needs a prescription.',
    recovery: ShopRecovery.refused,
  ),
  'PRESCRIPTION_NOT_FOUND' => (
    bn: 'প্রেসক্রিপশনটি পাওয়া যায়নি।',
    en: 'The prescription was not found.',
    recovery: ShopRecovery.refused,
  ),
  'QUANTITY_LIMIT' => (
    bn: 'প্রেসক্রিপশনের ওষুধের সর্বোচ্চ সংখ্যা ছাড়িয়ে গেছে।',
    en: 'Over the prescription quantity limit.',
    recovery: ShopRecovery.field,
  ),
  'PAYMENT_METHOD_UNAVAILABLE' => (
    bn: 'এই পেমেন্ট পদ্ধতিটি এখন পাওয়া যাচ্ছে না।',
    en: 'That payment method is not available now.',
    recovery: ShopRecovery.refused,
  ),
  'INSUFFICIENT_BALANCE' => (
    bn: 'ওয়ালেটে পর্যাপ্ত টাকা নেই।',
    en: 'Not enough money in the wallet.',
    recovery: ShopRecovery.refused,
  ),
  'ORDER_NOT_FOUND' => (
    bn: 'অর্ডারটি পাওয়া যায়নি।',
    en: 'The order was not found.',
    recovery: ShopRecovery.refused,
  ),
  'NOT_CANCELLABLE' => (
    bn: 'এই অর্ডারটি এখন বাতিল করা যায় না।',
    en: 'This order cannot be cancelled now.',
    recovery: ShopRecovery.refused,
  ),
  'ALREADY_REVIEWED' => (
    bn: 'এই পণ্যের মতামত আগে দেওয়া হয়েছে।',
    en: 'This item already has your review.',
    recovery: ShopRecovery.refused,
  ),
  'RETURN_NOT_FOUND' => (
    bn: 'আবেদনটি পাওয়া যায়নি।',
    en: 'The request was not found.',
    recovery: ShopRecovery.refused,
  ),
  'RETURN_WINDOW_CLOSED' => (
    bn: 'ফেরতের সময়সীমা শেষ হয়েছে।',
    en: 'The return window has closed.',
    recovery: ShopRecovery.refused,
  ),
  'COUPON_NOT_FOUND' => (
    bn: 'কুপনটি পাওয়া যায়নি।',
    en: 'The coupon was not found.',
    recovery: ShopRecovery.field,
  ),
  'COUPON_EXPIRED' => (
    bn: 'কুপনের মেয়াদ শেষ হয়েছে।',
    en: 'The coupon has expired.',
    recovery: ShopRecovery.field,
  ),
  'COUPON_NOT_STARTED' => (
    bn: 'কুপনটি এখনো শুরু হয়নি।',
    en: 'The coupon has not started yet.',
    recovery: ShopRecovery.field,
  ),
  'COUPON_USED_UP' => (
    bn: 'কুপনটি শেষ হয়েছে।',
    en: 'The coupon is used up.',
    recovery: ShopRecovery.field,
  ),
  'COUPON_ALREADY_USED' => (
    bn: 'আপনি এটি আগে ব্যবহার করেছেন।',
    en: 'You already used this coupon.',
    recovery: ShopRecovery.field,
  ),
  'COUPON_MIN_SUBTOTAL' => (
    bn: 'এই কুপনের জন্য কেনাকাটার পরিমাণ কম।',
    en: 'The basket is under this coupon’s minimum.',
    recovery: ShopRecovery.field,
  ),
  'QUERY_TOO_SHORT' => (
    bn: 'অন্তত দুই অক্ষর লিখুন।',
    en: 'Type at least two letters.',
    recovery: ShopRecovery.field,
  ),
  'DEPARTMENT_NOT_FOUND' => (
    bn: 'বিভাগটি পাওয়া যায়নি।',
    en: 'That department was not found.',
    recovery: ShopRecovery.refused,
  ),
  'IDEMPOTENCY_KEY_REQUIRED' => (
    bn: 'আবার চেষ্টা করুন।',
    en: 'Try again.',
    recovery: ShopRecovery.retry,
  ),
  'RATE_LIMITED' => (
    bn: 'একটু পরে আবার চেষ্টা করুন।',
    en: 'Please wait a moment and try again.',
    recovery: ShopRecovery.retry,
  ),
  'VALIDATION_ERROR' => (
    bn: 'তথ্যগুলো যাচাই করে আবার চেষ্টা করুন।',
    en: 'Check the details and try again.',
    recovery: ShopRecovery.field,
  ),
  _ => null,
};
