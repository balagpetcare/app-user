/// The book page's round download control and the small helpers behind the chapter rows.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pranidoctor_user/features/books/books.dart';
import 'package:pranidoctor_user/features/books/pages/books_pages_book.dart';
import 'package:pranidoctor_user/features/books/widgets/books_download.dart';

Widget host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 120, child: child)),
  ),
);

void main() {
  group('chapter rows', () {
    TocEntry entry(String? label) =>
        TocEntry(id: 'e', title: 't', chapterLabel: label);

    test('the number comes from the label, ASCII or Bengali digits', () {
      expect(chapterNumberOf(entry('অধ্যায় 7'), 0), 7);
      expect(chapterNumberOf(entry('অধ্যায় ১২'), 0), 12);
      expect(chapterNumberOf(entry(null), 3), 4);
      expect(chapterNumberOf(entry('ভূমিকা'), 0), 1);
    });

    test('digits follow the app language', () {
      expect(bookDigits('অধ্যায় 1', true), 'অধ্যায় ১');
      expect(bookDigits('Chapter 1', false), 'Chapter 1');
    });

    test('language codes become words', () {
      expect(bookLanguage('bn', true), 'বাংলা');
      expect(bookLanguage('bn', false), 'Bengali');
      expect(bookLanguage('fr', true), 'fr');
    });
  });

  group('BookDownloadRing', () {
    for (final phase in BookDownloadPhase.values) {
      testWidgets('draws $phase without overflow', (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          host(
            BookDownloadRing(
              phase: phase,
              percent: 45,
              bengali: true,
              onTap: () => taps++,
            ),
          ),
        );
        await tester.tap(find.byType(BookDownloadRing));
        expect(taps, 1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows the percent in Bengali digits while it runs', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          BookDownloadRing(
            phase: BookDownloadPhase.running,
            percent: 45,
            bengali: true,
            onTap: () {},
          ),
        ),
      );
      expect(find.text('৪৫%'), findsOneWidget);
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value, 0.45);
    });

    testWidgets('a finished book is a full ring with a tick', (tester) async {
      await tester.pumpWidget(
        host(
          BookDownloadRing(
            phase: BookDownloadPhase.ready,
            percent: 100,
            bengali: false,
            onTap: () {},
          ),
        ),
      );
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .value,
        1.0,
      );
    });
  });

  group('carrying on a half-finished download', () {
    test('only a download that stopped on purpose is carried on', () {
      // Paused half way: the bytes on disk are good.
      expect(
        booksCanResume(hasMark: true, partBytes: 500, totalBytes: 1000),
        isTrue,
      );
      // No mark: a crash, or a part file written by the older code that saved an error page into
      // it. Appending there could never pass the check, so it starts again.
      expect(
        booksCanResume(hasMark: false, partBytes: 500, totalBytes: 1000),
        isFalse,
      );
    });

    test('a part file as long as the package, or longer, starts again', () {
      expect(
        booksCanResume(hasMark: true, partBytes: 1000, totalBytes: 1000),
        isFalse,
      );
      expect(
        booksCanResume(hasMark: true, partBytes: 1200, totalBytes: 1000),
        isFalse,
      );
    });

    test('nothing on disk means nothing to carry on', () {
      expect(
        booksCanResume(hasMark: true, partBytes: 0, totalBytes: 1000),
        isFalse,
      );
    });

    test('an unknown package size still carries on from the mark', () {
      expect(booksCanResume(hasMark: true, partBytes: 500), isTrue);
    });
  });
}
