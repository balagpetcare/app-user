import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/shop/shop_words.dart';
import 'package:pranidoctor_user/features/shop/widgets/shop_format.dart';

void main() {
  group('shopNumber', () {
    test('groups thousands and writes Bengali digits', () {
      expect(shopNumber(1234), '১,২৩৪');
      expect(shopNumber(1234567), '১,২৩৪,৫৬৭');
    });

    test('keeps the same grouping in English', () {
      expect(shopNumber(1234567, bengali: false), '1,234,567');
      expect(shopNumber(null, bengali: false), '0');
    });

    test('drops a trailing fraction and keeps two decimals otherwise', () {
      expect(shopNumber(420.00, bengali: false), '420');
      expect(shopNumber(420.5, bengali: false), '420.50');
      expect(shopNumber(-1500, bengali: false), '-1,500');
    });
  });

  group('money', () {
    test('taka sign is joined by a hard space', () {
      expect(shopTaka(1234), '৳\u00A0১,২৩৪');
      expect(shopTaka(null, bengali: false), '৳\u00A00');
    });

    test('percent drops a zero fraction', () {
      expect(shopPercent(10), '১০%');
      expect(shopPercent(12.5), '১২.৫%');
    });

    test('rating prints one decimal', () {
      expect(shopRating(4.6), '৪.৬');
      expect(shopRating(0), '০.০');
    });
  });

  group('dates', () {
    // 2026-12-23T12:05:00Z is 18:05 in Dhaka.
    final when = DateTime.utc(2026, 12, 23, 12, 5);

    test('date is read in Dhaka, not in the device zone', () {
      expect(shopDate(when), '২৩ ডিসেম্বর ২০২৬');
      expect(shopDate(when, bengali: false), 'December 23, 2026');
    });

    test('clock is 12-hour with the part of the day in front', () {
      expect(shopTime(when), 'সন্ধ্যা ৬:০৫');
      expect(shopTime(when, bengali: false), '6:05 PM');
    });

    test('a missing date is a dash, not an empty string', () {
      expect(shopDate(null), '—');
      expect(shopTime(null), '—');
    });

    test('short date is dd/mm/yy in Bengali digits', () {
      expect(shopDateShort(when), '২৩/১২/২৬');
    });

    test('ago says today, yesterday, then days', () {
      expect(shopAgo(when, now: when), 'আজ');
      expect(
        shopAgo(when.subtract(const Duration(days: 1)), now: when),
        'গতকাল',
      );
      expect(
        shopAgo(when.subtract(const Duration(days: 5)), now: when),
        '৫ দিন আগে',
      );
    });
  });

  group('words', () {
    test('every order status has a Bengali and an English name', () {
      for (final status in [
        'PLACED',
        'CONFIRMED',
        'PACKING',
        'ON_THE_WAY',
        'DELIVERED',
        'CANCELLED',
      ]) {
        final bn = shopOrderStatusName(status, true);
        final en = shopOrderStatusName(status, false);
        expect(bn, isNotEmpty);
        expect(en, isNotEmpty);
        expect(bn, isNot(status));
        expect(en, isNot(status));
      }
    });

    test('an unknown status falls back to the raw value', () {
      expect(shopOrderStatusName('REFUNDING', true), 'REFUNDING');
    });

    test('active means neither delivered nor cancelled', () {
      expect(shopOrderIsActive('ON_THE_WAY'), isTrue);
      expect(shopOrderIsActive('DELIVERED'), isFalse);
      expect(shopOrderIsActive('CANCELLED'), isFalse);
    });

    test('every return reason offered is one the server accepts', () {
      expect(shopReturnReasons, contains('DAMAGED'));
      for (final reason in shopReturnReasons) {
        expect(shopReturnReasonName(reason, true), isNot(reason));
      }
    });

    test('the four animal groups keep the server keys', () {
      expect(shopAnimalOrder, ['pet', 'cattle', 'poultry', 'fish']);
      expect(shopAnimalName('pet', true), 'পোষা প্রাণী');
    });
  });
}
