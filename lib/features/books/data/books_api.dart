/// What a library screen may ask the server. One production implementation ([BooksApi]); the
/// route allowlist lives in `AuthApi.booksRequest` so a wrong path never opens a socket (C3).
library;

import 'dart:io';
import 'dart:typed_data';

import '../../auth/auth_api.dart';
import '../models/books_models.dart';

abstract class BooksSource {
  Future<BooksHome> home();

  Future<List<BookSubject>> subjects();

  Future<BookListResult> list({
    String? subject,
    String? access,
    String? q,
    String sort,
    String? cursor,
    int limit,
  });

  Future<BookSearchResults> search(String q);

  Future<List<MyBook>> mine();

  Future<BookDetail> book(String idOrSlug);

  Future<BookToc> toc(String bookId);

  Future<List<BookReview>> reviews(String bookId);

  Future<void> writeReview(
    String bookId, {
    required int stars,
    List<String> tags = const [],
    String? text,
  });

  /// The sample PDF's bytes. Small by design: it holds only the sample pages (S10).
  Future<Uint8List> sample(String bookId);

  /// Take a free book, one tap (D3). Answers whether the entitlement is new.
  Future<bool> claim(String bookId);

  Future<BookLicence> licence(String bookId, String installationId);

  Future<String?> pageText(String bookId, int pdfPage);

  Future<BookPrice> price(String bookId);

  Future<PlacedBookOrder> order(
    String bookId, {
    required String method,
    required String idempotencyKey,
  });

  Future<String> verifyOrder(String orderId, String merchantTransactionId);

  Future<void> favorite(String bookId, bool on);

  Future<void> follow(String authorId, bool on);

  Future<AuthorPage> author(String authorId);

  Future<BookSyncState> sync(
    String bookId, {
    List<Json> progress = const [],
    List<Json> bookmarks = const [],
    List<Json> notes = const [],
  });

  Future<void> forgetDevices();

  /// Package bytes or the sample, streamed into [sink] with an optional `Range` to resume.
  Future<int> download(
    String route,
    IOSink sink, {
    String? range,
    void Function(int received)? onReceived,
    bool Function()? stopped,
  });

  /// The absolute address of a server picture path such as `/api/mobile/books/covers/<id>`.
  String mediaUrl(String path);
}

class BooksApi implements BooksSource {
  const BooksApi(this.auth);

  final AuthApi auth;

  Future<Json> _get(String path, [Map<String, String> query = const {}]) =>
      auth.booksRequest('GET', path, query: query);

  Future<Json> _post(String path, [Json? body]) =>
      auth.booksRequest('POST', path, body: body);

  @override
  Future<BooksHome> home() async => BooksHome.fromJson(await _get('/home'));

  @override
  Future<List<BookSubject>> subjects() async =>
      rowsOf((await _get('/subjects'))['items'])
          .map(BookSubject.fromJson)
          .toList(growable: false);

  @override
  Future<BookListResult> list({
    String? subject,
    String? access,
    String? q,
    String sort = 'new',
    String? cursor,
    int limit = 20,
  }) async => BookListResult.fromJson(
    await _get('/list', {
      if (subject != null && subject.isNotEmpty) 'subject': subject,
      if (access == 'FREE' || access == 'PAID') 'access': access!,
      if (q != null && q.isNotEmpty) 'q': q,
      'sort': sort,
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      'limit': '$limit',
    }),
  );

  @override
  Future<BookSearchResults> search(String q) async =>
      BookSearchResults.fromJson(await _get('/search', {'q': q}));

  @override
  Future<List<MyBook>> mine() async =>
      rowsOf((await _get('/mine'))['items'])
          .map(MyBook.fromJson)
          .toList(growable: false);

  @override
  Future<BookDetail> book(String idOrSlug) async =>
      BookDetail.fromJson(await _get('/${_seg(idOrSlug)}'));

  @override
  Future<BookToc> toc(String bookId) async =>
      BookToc.fromJson(await _get('/${_seg(bookId)}/toc'));

  @override
  Future<List<BookReview>> reviews(String bookId) async =>
      rowsOf((await _get('/${_seg(bookId)}/reviews'))['items'])
          .map(BookReview.fromJson)
          .toList(growable: false);

  @override
  Future<void> writeReview(
    String bookId, {
    required int stars,
    List<String> tags = const [],
    String? text,
  }) async {
    await _post('/${_seg(bookId)}/reviews', {
      'stars': stars,
      'tags': tags,
      'text': ?text,
    });
  }

  @override
  Future<Uint8List> sample(String bookId) =>
      auth.booksBytes('/${_seg(bookId)}/sample');

  @override
  Future<bool> claim(String bookId) async =>
      boolOf((await _post('/${_seg(bookId)}/claim'))['created']);

  @override
  Future<BookLicence> licence(String bookId, String installationId) async =>
      BookLicence.fromJson(
        await _post('/${_seg(bookId)}/licence', {
          'installationId': installationId,
        }),
      );

  @override
  Future<String?> pageText(String bookId, int pdfPage) async =>
      strOrNull((await _get('/${_seg(bookId)}/page/$pdfPage/text'))['text']);

  @override
  Future<BookPrice> price(String bookId) async =>
      BookPrice.fromJson(await _get('/${_seg(bookId)}/price'));

  @override
  Future<PlacedBookOrder> order(
    String bookId, {
    required String method,
    required String idempotencyKey,
  }) async => PlacedBookOrder.fromJson(
    await _post('/orders', {
      'bookId': bookId,
      'method': method,
      'idempotencyKey': idempotencyKey,
    }),
  );

  @override
  Future<String> verifyOrder(
    String orderId,
    String merchantTransactionId,
  ) async => strOf(
    (await _post('/orders/${_seg(orderId)}/verify', {
      'merchantTransactionId': merchantTransactionId,
    }))['paymentStatus'],
  );

  @override
  Future<void> favorite(String bookId, bool on) async {
    await _post('/${_seg(bookId)}/favorite', {'on': on});
  }

  @override
  Future<void> follow(String authorId, bool on) async {
    await _post('/authors/${_seg(authorId)}/follow', {'on': on});
  }

  @override
  Future<AuthorPage> author(String authorId) async =>
      AuthorPage.fromJson(await _get('/authors/${_seg(authorId)}'));

  @override
  Future<BookSyncState> sync(
    String bookId, {
    List<Json> progress = const [],
    List<Json> bookmarks = const [],
    List<Json> notes = const [],
  }) async => BookSyncState.fromJson(
    await _post('/sync', {
      'bookId': bookId,
      if (progress.isNotEmpty) 'progress': progress,
      if (bookmarks.isNotEmpty) 'bookmarks': bookmarks,
      if (notes.isNotEmpty) 'notes': notes,
    }),
  );

  @override
  Future<void> forgetDevices() async {
    await _post('/devices/forget');
  }

  @override
  Future<int> download(
    String route,
    IOSink sink, {
    String? range,
    void Function(int received)? onReceived,
    bool Function()? stopped,
  }) => auth.booksDownload(
    route,
    sink,
    range: range,
    onReceived: onReceived,
    stopped: stopped,
  );

  @override
  String mediaUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = auth.baseUrl;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  static String _seg(String value) => Uri.encodeComponent(value);
}
