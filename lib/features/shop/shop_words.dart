/// The shop's own words for the four animal groups the catalogue filters by, and the small labels
/// that repeat on every screen.
library;

import 'models/shop_models.dart';
import 'widgets/shop_ui.dart';

const List<String> shopAnimalOrder = ['pet', 'cattle', 'poultry', 'fish'];

String shopAnimalName(String key, bool bengali) => switch (key) {
  'pet' => bengali ? 'পোষা প্রাণী' : 'Pets',
  'cattle' => bengali ? 'গবাদি পশু' : 'Cattle',
  'poultry' => bengali ? 'মুরগি-হাঁস' : 'Poultry',
  'fish' => bengali ? 'মাছ' : 'Fish',
  _ => key.isEmpty ? (bengali ? 'অন্য' : 'Other') : key,
};

/// The heading for one animal's own shop (S03). The Bengali is written out per animal: the
/// genitive ending differs, so a suffix rule would print "মুরগি-হাঁসর".
String shopAnimalShopTitle(String key, bool bengali) => switch (key) {
  'pet' => bengali ? 'পোষা প্রাণীর দোকান' : 'Pet shop',
  'cattle' => bengali ? 'গবাদি পশুর দোকান' : 'Cattle shop',
  'poultry' => bengali ? 'মুরগি-হাঁসের দোকান' : 'Poultry shop',
  'fish' => bengali ? 'মাছের দোকান' : 'Fish shop',
  _ => shopAnimalName(key, bengali),
};

/// The fulfilment words the server sends, spelled out for the customer.
String shopPaymentMethodName(String method, bool bengali) => switch (method) {
  'COD' => bengali ? 'হাতে পেয়ে টাকা' : 'Cash on delivery',
  'WALLET' => bengali ? 'ওয়ালেট থেকে' : 'From wallet',
  'ONLINE' => bengali ? 'অনলাইনে' : 'Online',
  _ => method,
};

String shopPaymentStatusName(String status, bool bengali) => switch (status) {
  // A cash-on-delivery order sits on PENDING until the courier is paid; the customer reads the
  // same sentence either way.
  'PENDING' || 'UNPAID' => bengali ? 'টাকা দেওয়া বাকি' : 'Not paid',
  'PAID' => bengali ? 'টাকা দেওয়া হয়েছে' : 'Paid',
  'REFUNDED' => bengali ? 'টাকা ফেরত দেওয়া হয়েছে' : 'Refunded',
  'FAILED' => bengali ? 'টাকা নেওয়া হয়নি' : 'Payment failed',
  _ => status,
};

String shopOrderStatusName(String status, bool bengali) => switch (status) {
  'PLACED' => bengali ? 'অর্ডার হয়েছে' : 'Placed',
  'CONFIRMED' => bengali ? 'নিশ্চিত হয়েছে' : 'Confirmed',
  'PACKING' => bengali ? 'প্যাকিং হচ্ছে' : 'Packing',
  'ON_THE_WAY' => bengali ? 'পথে আছে' : 'On the way',
  'DELIVERED' => bengali ? 'পৌঁছে দেওয়া হয়েছে' : 'Delivered',
  'CANCELLED' => bengali ? 'বাতিল হয়েছে' : 'Cancelled',
  // The timeline also carries payment events, so they need the same treatment.
  'PAYMENT_PAID' => bengali ? 'টাকা দেওয়া হয়েছে' : 'Paid',
  'PAYMENT_FAILED' => bengali ? 'টাকা নেওয়া হয়নি' : 'Payment failed',
  'REFUNDED' => bengali ? 'টাকা ফেরত দেওয়া হয়েছে' : 'Refunded',
  _ => status,
};

bool shopOrderIsActive(String status) =>
    status != 'DELIVERED' && status != 'CANCELLED';

/// The four things that can go wrong on a return, in the order the server accepts them.
const List<String> shopReturnReasons = [
  'DAMAGED',
  'WRONG_ITEM',
  'EXPIRED',
  'NOT_AS_DESCRIBED',
  'OTHER',
];

String shopReturnReasonName(String reason, bool bengali) => switch (reason) {
  'DAMAGED' => bengali ? 'ভাঙা বা নষ্ট' : 'Damaged',
  'WRONG_ITEM' => bengali ? 'ভুল পণ্য এসেছে' : 'Wrong item',
  'EXPIRED' => bengali ? 'মেয়াদ শেষ' : 'Expired',
  'NOT_AS_DESCRIBED' =>
    bengali ? 'যেমন বলা হয়েছে তেমন নয়' : 'Not as described',
  'OTHER' => bengali ? 'অন্য কারণ' : 'Other',
  _ => reason,
};

String shopReturnStatusName(String status, bool bengali) => switch (status) {
  'PENDING' || 'REQUESTED' => bengali ? 'আবেদন জমা হয়েছে' : 'Requested',
  'APPROVED' => bengali ? 'মঞ্জুর হয়েছে' : 'Approved',
  'REJECTED' => bengali ? 'মঞ্জুর হয়নি' : 'Declined',
  _ => status,
};

/// The reason the cart refused to be paid for, already worded for the customer.
String shopBlockedText(ShopBlockedReason reason, ShopText text) =>
    reason.messageBn.isEmpty
    ? text('এই পণ্যটি এখন কেনা যাচ্ছে না।', 'This item cannot be bought now.')
    : reason.messageBn;
