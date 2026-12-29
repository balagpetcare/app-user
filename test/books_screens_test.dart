/// H2: every library screen laid out at 320 dp with text scale 1.3, in Bengali, light. The test only
/// proves the layouts settle without an overflow or an exception; the pictures themselves are the
/// goldens (H3).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/features/books/books.dart';
import 'package:pranidoctor_user/features/books/pages/books_pages_book.dart';
import 'package:pranidoctor_user/features/books/pages/books_pages_find.dart';
import 'package:pranidoctor_user/features/books/pages/books_pages_mine.dart';

const card = BookCard(
  id: 'book_1',
  slug: 'biral-palon',
  title: 'বিড়াল পালন ও চিকিৎসা',
  subtitle: 'একটি পূর্ণাঙ্গ বাংলা গাইডলাইন',
  access: 'FREE',
  pageCount: 12,
  downloadAllowed: true,
  authors: [
    BookAuthorRef(
      id: 'author_1',
      name: 'ডা. গোবিন্দ বালা',
      title: 'পশু চিকিৎসক',
    ),
  ],
  subjects: [BookSubjectRef(id: 'subject_1', name: 'বিড়াল', slug: 'cat')],
);

const detail = BookDetail(
  card: card,
  description:
      'বিড়াল পালন, ব্যবস্থাপনা এবং চিকিৎসার একটি পূর্ণাঙ্গ বাংলা গাইডলাইন।',
  language: 'bn',
  ratingAverage: 4.5,
  ratingCount: 12,
  sizeMb: 0.4,
  hasText: true,
  owned: true,
  doctorAvailable: true,
);

const myBook = MyBook(
  id: 'book_1',
  title: 'বিড়াল পালন ও চিকিৎসা',
  access: 'FREE',
  pageCount: 12,
  author: 'ডা. গোবিন্দ বালা',
  progress: ReadingProgress(pdfPage: 5, printedPage: 9, percent: 0.4),
);

const bookToc = BookToc(
  bookId: 'book_1',
  owned: true,
  hasEmergency: true,
  entries: [
    TocEntry(
      id: 't1',
      title: 'ভূমিকা',
      printedPage: 1,
      pdfPage: 1,
      printedPageBn: '১',
      isSample: true,
      openable: true,
    ),
    TocEntry(
      id: 't2',
      title: 'বিড়ালের জাত ও স্বভাব',
      printedPage: 9,
      pdfPage: 5,
      printedPageBn: '৯',
      openable: true,
    ),
    TocEntry(
      id: 't3',
      title: 'জরুরি অবস্থায়',
      printedPage: 300,
      pdfPage: 11,
      printedPageBn: '৩০০',
      isEmergency: true,
      openable: true,
    ),
  ],
);

class FakeSource implements BooksSource {
  @override
  Future<BooksHome> home() async => const BooksHome(
    continueReading: [myBook],
    shelves: [
      BookShelf(id: 'shelf-1', title: 'নতুন বই', books: [card]),
    ],
    subjects: [
      BookSubject(id: 'subject_1', slug: 'cat', name: 'বিড়াল', bookCount: 1),
    ],
    salesOpen: false,
  );

  @override
  Future<List<BookSubject>> subjects() async => const [
    BookSubject(id: 'subject_1', slug: 'cat', name: 'বিড়াল', bookCount: 1),
  ];

  @override
  Future<BookListResult> list({
    String? subject,
    String? access,
    String? q,
    String sort = 'new',
    String? cursor,
    int limit = 20,
  }) async => const BookListResult(items: [card]);

  @override
  Future<BookSearchResults> search(String q) async => BookSearchResults(
    books: const [card],
    authors: const [
      BookAuthorRef(
        id: 'author_1',
        name: 'ডা. গোবিন্দ বালা',
        title: 'পশু চিকিৎসক',
      ),
    ],
    inside: const [
      BookSearchHit(
        bookId: 'book_1',
        title: 'বিড়াল পালন',
        pdfPage: 5,
        snippet: 'বিড়ালের খাদ্য',
      ),
    ],
  );

  @override
  Future<List<MyBook>> mine() async => const [myBook];

  @override
  Future<BookDetail> book(String idOrSlug) async => detail;

  @override
  Future<BookToc> toc(String bookId) async => bookToc;

  @override
  Future<List<BookReview>> reviews(String bookId) async => const [
    BookReview(
      id: 'r1',
      stars: 5,
      tags: ['easy', 'useful'],
      text: 'খুব সহজ ভাষায় লেখা।',
    ),
  ];

  @override
  Future<void> writeReview(
    String bookId, {
    required int stars,
    List<String> tags = const [],
    String? text,
  }) async {}

  @override
  Future<Uint8List> sample(String bookId) async => Uint8List(0);

  @override
  Future<bool> claim(String bookId) async => true;

  @override
  Future<BookLicence> licence(String bookId, String installationId) async =>
      throw UnimplementedError();

  @override
  Future<String?> pageText(String bookId, int pdfPage) async => null;

  @override
  Future<BookPrice> price(String bookId) async =>
      const BookPrice(priceBdt: 150, methods: ['WALLET']);

  @override
  Future<PlacedBookOrder> order(
    String bookId, {
    required String method,
    required String idempotencyKey,
  }) async => throw UnimplementedError();

  @override
  Future<String> verifyOrder(
    String orderId,
    String merchantTransactionId,
  ) async => throw UnimplementedError();

  @override
  Future<void> favorite(String bookId, bool on) async {}

  @override
  Future<void> follow(String authorId, bool on) async {}

  @override
  Future<AuthorPage> author(String authorId) async => const AuthorPage(
    id: 'author_1',
    name: 'ডা. গোবিন্দ বালা',
    title: 'পশু চিকিৎসক',
    degree: 'DVM (PSTU)',
    following: true,
    doctorAvailable: true,
    books: [card],
  );

  @override
  Future<BookSyncState> sync(
    String bookId, {
    List<Json> progress = const [],
    List<Json> bookmarks = const [],
    List<Json> notes = const [],
  }) async => const BookSyncState(bookId: 'book_1');

  @override
  Future<void> forgetDevices() async {}

  @override
  Future<int> download(
    String route,
    IOSink sink, {
    String? range,
    void Function(int received)? onReceived,
    bool Function()? stopped,
  }) async => 0;

  @override
  String mediaUrl(String path) => path;
}

Future<void> pumpScreen(WidgetTester tester, BooksNav nav, Widget page) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(1.3),
        ),
        child: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late SharedPreferences prefs;
  late BooksNav nav;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    nav = BooksNav(
      store: BooksStore(source: FakeSource(), prefs: prefs),
      bengali: true,
    );
  });

  testWidgets('S02 home, S03 subjects and S04 search fit 320 dp at 1.3', (
    tester,
  ) async {
    for (final page in <Widget>[
      BooksHomePage(nav: nav),
      BooksSubjectsPage(nav: nav),
      BookSearchPage(nav: nav),
    ]) {
      await pumpScreen(tester, nav, page);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S05 list, S08 details, S09 contents fit 320 dp at 1.3', (
    tester,
  ) async {
    for (final page in <Widget>[
      BookListPage(nav: nav, title: 'সব বই'),
      BookPage(nav: nav, idOrSlug: 'book_1'),
      BookContentsPage(nav: nav, detail: detail, toc: bookToc),
    ]) {
      await pumpScreen(tester, nav, page);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S11 review, S12 checkout, S13 paid and S20 emergency fit', (
    tester,
  ) async {
    for (final page in <Widget>[
      BookReviewPage(nav: nav, detail: detail),
      BookCheckoutPage(nav: nav, detail: detail),
      BookPaidPage(nav: nav, detail: detail),
      BookEmergencyPage(nav: nav, detail: detail, toc: bookToc),
    ]) {
      await pumpScreen(tester, nav, page);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S21 my books and S22 downloads fit 320 dp at 1.3', (
    tester,
  ) async {
    for (final page in <Widget>[
      BooksMyBooksPage(nav: nav),
      BooksDownloadsPage(nav: nav),
    ]) {
      await pumpScreen(tester, nav, page);
      expect(tester.takeException(), isNull);
    }
  });
}
