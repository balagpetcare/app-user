/// The shapes the books API answers with. Every field is read defensively: a missing value becomes
/// null, and the screens leave a missing fact out rather than printing a zero or a bracket (D, S08).
library;

typedef Json = Map<String, dynamic>;

Json? jsonOf(Object? value) => value is Map<String, dynamic> ? value : null;

List<Json> rowsOf(Object? value) => value is List
    ? value.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];

String strOf(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value is num) return '$value';
  return fallback;
}

String? strOrNull(Object? value) {
  if (value == null) return null;
  final text = strOf(value);
  return text.isEmpty ? null : text;
}

double? numOrNull(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

bool boolOf(Object? value, [bool fallback = false]) =>
    value is bool ? value : fallback;

DateTime? dateOrNull(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

class BookAuthorRef {
  const BookAuthorRef({
    required this.id,
    required this.name,
    this.nameEn,
    this.title,
    this.degree,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String? nameEn;
  final String? title;
  final String? degree;
  final String? photoUrl;

  factory BookAuthorRef.fromJson(Json json) => BookAuthorRef(
    id: strOf(json['id']),
    name: strOf(json['name']),
    nameEn: strOrNull(json['nameEn']),
    title: strOrNull(json['title']),
    degree: strOrNull(json['degree']),
    photoUrl: strOrNull(json['photoUrl']),
  );

  String displayName(bool bengali) =>
      bengali ? name : (nameEn == null || nameEn!.isEmpty ? name : nameEn!);

  /// "ডিভিএম (পবিপ্রবি)" — the degree line under the name, when the server has one.
  String? get credentials => degree ?? title;
}

class BookSubjectRef {
  const BookSubjectRef({
    required this.id,
    required this.slug,
    required this.name,
    this.kind,
  });

  final String id;
  final String slug;
  final String name;
  final String? kind;

  factory BookSubjectRef.fromJson(Json json) => BookSubjectRef(
    id: strOf(json['id']),
    slug: strOf(json['slug']),
    name: strOf(json['name']),
    kind: strOrNull(json['kind']),
  );
}

class BookSubject {
  const BookSubject({
    required this.id,
    required this.slug,
    required this.name,
    this.nameEn,
    this.kind,
    this.pictureUrl,
    this.bookCount = 0,
  });

  final String id;
  final String slug;
  final String name;
  final String? nameEn;
  final String? kind;
  final String? pictureUrl;
  final int bookCount;

  factory BookSubject.fromJson(Json json) => BookSubject(
    id: strOf(json['id']),
    slug: strOf(json['slug']),
    name: strOf(json['name']),
    nameEn: strOrNull(json['nameEn']),
    kind: strOrNull(json['kind']),
    pictureUrl: strOrNull(json['pictureUrl']),
    bookCount: intOrNull(json['bookCount']) ?? 0,
  );

  String displayName(bool bengali) =>
      bengali ? name : (nameEn == null || nameEn!.isEmpty ? name : nameEn!);
}

class ReadingProgress {
  const ReadingProgress({this.pdfPage, this.printedPage, this.percent});

  final int? pdfPage;
  final int? printedPage;
  final double? percent;

  factory ReadingProgress.fromJson(Json json) => ReadingProgress(
    pdfPage: intOrNull(json['pdfPage']),
    printedPage: intOrNull(json['printedPage']),
    percent: numOrNull(json['percent']),
  );
}

class BookCard {
  const BookCard({
    required this.id,
    required this.slug,
    required this.title,
    this.titleEn,
    this.subtitle,
    this.coverUrl,
    this.access = 'FREE',
    this.priceBdt,
    this.isNew = false,
    this.pageCount,
    this.downloadAllowed = false,
    this.authors = const [],
    this.subjects = const [],
  });

  final String id;
  final String slug;
  final String title;
  final String? titleEn;
  final String? subtitle;
  final String? coverUrl;
  final String access;
  final double? priceBdt;
  final bool isNew;
  final int? pageCount;
  final bool downloadAllowed;
  final List<BookAuthorRef> authors;
  final List<BookSubjectRef> subjects;

  bool get isFree => access == 'FREE';

  factory BookCard.fromJson(Json json) => BookCard(
    id: strOf(json['id']),
    slug: strOf(json['slug']),
    title: strOf(json['title']),
    titleEn: strOrNull(json['titleEn']),
    subtitle: strOrNull(json['subtitle']),
    coverUrl: strOrNull(json['coverUrl']),
    access: strOf(json['access'], 'FREE'),
    priceBdt: numOrNull(json['priceBdt']),
    isNew: boolOf(json['isNew']),
    pageCount: intOrNull(json['pageCount']),
    downloadAllowed: boolOf(json['downloadAllowed']),
    authors: rowsOf(json['authors'])
        .map(BookAuthorRef.fromJson)
        .toList(growable: false),
    subjects: rowsOf(json['subjects'])
        .map(BookSubjectRef.fromJson)
        .toList(growable: false),
  );

  String displayTitle(bool bengali) => bengali
      ? title
      : (titleEn == null || titleEn!.isEmpty ? title : titleEn!);

  String? get authorLine => authors.isEmpty ? null : authors.first.name;
}

class BookDetail {
  const BookDetail({
    required this.card,
    this.description,
    this.language,
    this.publishedAt,
    this.ratingAverage,
    this.ratingCount = 0,
    this.sizeMb,
    this.hasText = false,
    this.owned = false,
    this.favorite = false,
    this.progress,
    this.authorFollowed,
    this.doctorAvailable = false,
    this.saleOpen = false,
  });

  final BookCard card;
  final String? description;
  final String? language;
  final DateTime? publishedAt;
  final double? ratingAverage;
  final int ratingCount;
  final double? sizeMb;
  final bool hasText;
  final bool owned;
  final bool favorite;
  final ReadingProgress? progress;
  final String? authorFollowed;
  final bool doctorAvailable;
  final bool saleOpen;

  String get id => card.id;

  factory BookDetail.fromJson(Json json) {
    final rating = jsonOf(json['rating']);
    return BookDetail(
      card: BookCard.fromJson(json),
      description: strOrNull(json['description']),
      language: strOrNull(json['language']),
      publishedAt: dateOrNull(json['publishedAt']),
      ratingAverage: numOrNull(rating?['average']),
      ratingCount: intOrNull(rating?['count']) ?? 0,
      sizeMb: numOrNull(json['sizeMb']),
      hasText: boolOf(json['hasText']),
      owned: boolOf(json['owned']),
      favorite: boolOf(json['favorite']),
      progress: jsonOf(json['progress']) == null
          ? null
          : ReadingProgress.fromJson(jsonOf(json['progress'])!),
      authorFollowed: strOrNull(json['authorFollowed']),
      doctorAvailable: boolOf(json['doctorAvailable']),
      saleOpen: boolOf(json['saleOpen']),
    );
  }

  BookDetail copyWith({
    bool? favorite,
    bool? owned,
    ReadingProgress? progress,
  }) => BookDetail(
    card: card,
    description: description,
    language: language,
    publishedAt: publishedAt,
    ratingAverage: ratingAverage,
    ratingCount: ratingCount,
    sizeMb: sizeMb,
    hasText: hasText,
    owned: owned ?? this.owned,
    favorite: favorite ?? this.favorite,
    progress: progress ?? this.progress,
    authorFollowed: authorFollowed,
    doctorAvailable: doctorAvailable,
    saleOpen: saleOpen,
  );
}

class BookShelf {
  const BookShelf({required this.id, required this.title, required this.books});

  final String id;
  final String title;
  final List<BookCard> books;

  factory BookShelf.fromJson(Json json) => BookShelf(
    id: strOf(json['id']),
    title: strOf(json['title']),
    books: rowsOf(json['books']).map(BookCard.fromJson).toList(growable: false),
  );
}

class BooksHome {
  const BooksHome({
    required this.continueReading,
    required this.shelves,
    required this.subjects,
    required this.salesOpen,
  });

  final List<MyBook> continueReading;
  final List<BookShelf> shelves;
  final List<BookSubject> subjects;
  final bool salesOpen;

  factory BooksHome.fromJson(Json json) => BooksHome(
    continueReading: rowsOf(json['continueReading'])
        .map(MyBook.fromJson)
        .toList(growable: false),
    shelves: rowsOf(json['shelves'])
        .map(BookShelf.fromJson)
        .toList(growable: false),
    subjects: rowsOf(json['subjects'])
        .map(BookSubject.fromJson)
        .toList(growable: false),
    salesOpen: boolOf(json['salesOpen']),
  );
}

class BookListResult {
  const BookListResult({required this.items, this.next});

  final List<BookCard> items;
  final String? next;

  factory BookListResult.fromJson(Json json) => BookListResult(
    items: rowsOf(json['items']).map(BookCard.fromJson).toList(growable: false),
    next: strOrNull(json['next']),
  );
}

class TocEntry {
  const TocEntry({
    required this.id,
    this.parentId,
    this.chapterLabel,
    required this.title,
    this.printedPage,
    this.pdfPage,
    this.printedPageBn,
    this.isSample = false,
    this.isEmergency = false,
    this.openable = false,
    this.locked = false,
    this.sortOrder = 0,
  });

  final String id;
  final String? parentId;
  final String? chapterLabel;
  final String title;
  final int? printedPage;
  final int? pdfPage;
  final String? printedPageBn;
  final bool isSample;
  final bool isEmergency;
  final bool openable;
  final bool locked;
  final int sortOrder;

  bool get isChapter => parentId == null;

  factory TocEntry.fromJson(Json json) => TocEntry(
    id: strOf(json['id']),
    parentId: strOrNull(json['parentId']),
    chapterLabel: strOrNull(json['chapterLabel']),
    title: strOf(json['title']),
    printedPage: intOrNull(json['printedPage']),
    pdfPage: intOrNull(json['pdfPage']),
    printedPageBn: strOrNull(json['printedPageBn']),
    isSample: boolOf(json['isSample']),
    isEmergency: boolOf(json['isEmergency']),
    openable: boolOf(json['openable']),
    locked: boolOf(json['locked']),
    sortOrder: intOrNull(json['sortOrder']) ?? 0,
  );
}

class BookToc {
  const BookToc({
    required this.bookId,
    required this.entries,
    this.owned = false,
    this.hasEmergency = false,
  });

  final String bookId;
  final List<TocEntry> entries;
  final bool owned;
  final bool hasEmergency;

  factory BookToc.fromJson(Json json) => BookToc(
    bookId: strOf(json['bookId']),
    entries: rowsOf(json['entries'])
        .map(TocEntry.fromJson)
        .toList(growable: false),
    owned: boolOf(json['owned']),
    hasEmergency: boolOf(json['hasEmergency']),
  );

  List<TocEntry> childrenOf(String parentId) =>
      entries.where((e) => e.parentId == parentId).toList(growable: false);

  TocEntry? get firstEmergency =>
      entries.where((e) => e.isEmergency).firstOrNull;
}

class BookSearchHit {
  const BookSearchHit({
    required this.bookId,
    required this.title,
    required this.pdfPage,
    required this.snippet,
  });

  final String bookId;
  final String title;
  final int? pdfPage;
  final String snippet;

  factory BookSearchHit.fromJson(Json json) => BookSearchHit(
    bookId: strOf(json['bookId']),
    title: strOf(json['title']),
    pdfPage: intOrNull(json['pdfPage']),
    snippet: strOf(json['snippet']),
  );
}

class BookSearchResults {
  const BookSearchResults({
    required this.books,
    required this.authors,
    required this.inside,
  });

  final List<BookCard> books;
  final List<BookAuthorRef> authors;
  final List<BookSearchHit> inside;

  static const empty = BookSearchResults(books: [], authors: [], inside: []);

  bool get isEmpty => books.isEmpty && authors.isEmpty && inside.isEmpty;

  factory BookSearchResults.fromJson(Json json) => BookSearchResults(
    books: rowsOf(json['books']).map(BookCard.fromJson).toList(growable: false),
    authors: rowsOf(json['authors'])
        .map((a) => BookAuthorRef.fromJson(a))
        .toList(growable: false),
    inside: rowsOf(json['inside'])
        .map(BookSearchHit.fromJson)
        .toList(growable: false),
  );
}

class AuthorPage {
  const AuthorPage({
    required this.id,
    required this.name,
    this.nameEn,
    this.title,
    this.degree,
    this.photoUrl,
    this.bio,
    this.following = false,
    this.doctorAvailable = false,
    required this.books,
  });

  final String id;
  final String name;
  final String? nameEn;
  final String? title;
  final String? degree;
  final String? photoUrl;
  final String? bio;
  final bool following;
  final bool doctorAvailable;
  final List<BookCard> books;

  factory AuthorPage.fromJson(Json json) => AuthorPage(
    id: strOf(json['id']),
    name: strOf(json['name']),
    nameEn: strOrNull(json['nameEn']),
    title: strOrNull(json['title']),
    degree: strOrNull(json['degree']),
    photoUrl: strOrNull(json['photoUrl']),
    bio: strOrNull(json['bio']),
    following: boolOf(json['following']),
    doctorAvailable: boolOf(json['doctorAvailable']),
    books: rowsOf(json['books']).map(BookCard.fromJson).toList(growable: false),
  );

  AuthorPage copyWith({bool? following}) => AuthorPage(
    id: id,
    name: name,
    nameEn: nameEn,
    title: title,
    degree: degree,
    photoUrl: photoUrl,
    bio: bio,
    following: following ?? this.following,
    doctorAvailable: doctorAvailable,
    books: books,
  );

  String displayName(bool bengali) =>
      bengali ? name : (nameEn == null || nameEn!.isEmpty ? name : nameEn!);
}

class MyBook {
  const MyBook({
    required this.id,
    required this.title,
    this.titleEn,
    this.coverUrl,
    this.access = 'FREE',
    this.priceBdt,
    this.pageCount,
    this.author,
    this.source,
    this.favorite = false,
    this.stillReadable = true,
    this.progress,
  });

  final String id;
  final String title;
  final String? titleEn;
  final String? coverUrl;
  final String access;
  final double? priceBdt;
  final int? pageCount;
  final String? author;
  final String? source;
  final bool favorite;
  final bool stillReadable;
  final ReadingProgress? progress;

  factory MyBook.fromJson(Json json) => MyBook(
    id: strOf(json['id']),
    title: strOf(json['title']),
    titleEn: strOrNull(json['titleEn']),
    coverUrl: strOrNull(json['coverUrl']),
    access: strOf(json['access'], 'FREE'),
    priceBdt: numOrNull(json['priceBdt']),
    pageCount: intOrNull(json['pageCount']),
    author: strOrNull(json['author']),
    source: strOrNull(json['source']),
    favorite: boolOf(json['favorite']),
    stillReadable: boolOf(json['stillReadable'], true),
    progress: jsonOf(json['progress']) == null
        ? null
        : ReadingProgress.fromJson(jsonOf(json['progress'])!),
  );

  String displayTitle(bool bengali) => bengali
      ? title
      : (titleEn == null || titleEn!.isEmpty ? title : titleEn!);
}

class BookReview {
  const BookReview({
    required this.id,
    required this.stars,
    this.tags = const [],
    this.text,
    this.createdAt,
  });

  final String id;
  final int stars;
  final List<String> tags;
  final String? text;
  final DateTime? createdAt;

  factory BookReview.fromJson(Json json) => BookReview(
    id: strOf(json['id']),
    stars: intOrNull(json['stars']) ?? 0,
    tags: (json['tags'] is List)
        ? (json['tags'] as List)
              .map(strOf)
              .where((t) => t.isNotEmpty)
              .toList(growable: false)
        : const [],
    text: strOrNull(json['text']),
    createdAt: dateOrNull(json['createdAt']),
  );
}

/// The review tags S11 offers; the server stores whatever words arrive.
const bookReviewTags = <(String, String)>[
  ('easy', 'সহজ ভাষা'),
  ('useful', 'কাজে লেগেছে'),
  ('needPictures', 'ছবি দরকার'),
  ('smallText', 'লেখা ছোট'),
];

class PackageManifest {
  const PackageManifest({
    required this.format,
    required this.fileId,
    required this.fileVersion,
    required this.kind,
    required this.chunkSize,
    required this.chunkCount,
    required this.plainSize,
    required this.plainSha256,
  });

  final int format;
  final String fileId;
  final int fileVersion;
  final String kind;
  final int chunkSize;
  final int chunkCount;
  final int plainSize;
  final String plainSha256;

  factory PackageManifest.fromJson(Json json) => PackageManifest(
    format: intOrNull(json['format']) ?? 1,
    fileId: strOf(json['fileId']),
    fileVersion: intOrNull(json['fileVersion']) ?? 1,
    kind: strOf(json['kind'], 'PDF'),
    chunkSize: intOrNull(json['chunkSize']) ?? 1048576,
    chunkCount: intOrNull(json['chunkCount']) ?? 0,
    plainSize: intOrNull(json['plainSize']) ?? 0,
    plainSha256: strOf(json['plainSha256']),
  );
}

class BookLicence {
  const BookLicence({
    required this.bookId,
    required this.fileId,
    required this.version,
    required this.contentKey,
    this.manifestPdf,
    this.manifestText,
    required this.packagePath,
    this.textPackagePath,
    this.packageSize,
    this.downloadAllowed = false,
    this.screenshotBlock = false,
    this.buyerMark = false,
    this.buyerMarkText,
    this.doctorButton = false,
  });
  final String bookId;
  final String fileId;
  final int version;
  final String contentKey;
  final PackageManifest? manifestPdf;
  final PackageManifest? manifestText;
  final String packagePath;
  final String? textPackagePath;
  final int? packageSize;
  final bool downloadAllowed;
  final bool screenshotBlock;
  final bool buyerMark;
  final String? buyerMarkText;
  final bool doctorButton;

  factory BookLicence.fromJson(Json json) {
    final manifest = jsonOf(json['manifest']);
    return BookLicence(
      bookId: strOf(json['bookId']),
      fileId: strOf(json['fileId']),
      version: intOrNull(json['version']) ?? 1,
      contentKey: strOf(json['contentKey']),
      manifestPdf: jsonOf(manifest?['pdf']) == null
          ? null
          : PackageManifest.fromJson(jsonOf(manifest!['pdf'])!),
      manifestText: jsonOf(manifest?['text']) == null
          ? null
          : PackageManifest.fromJson(jsonOf(manifest!['text'])!),
      packagePath: strOf(json['packagePath']),
      textPackagePath: strOrNull(json['textPackagePath']),
      packageSize: intOrNull(json['packageSize']),
      downloadAllowed: boolOf(json['downloadAllowed']),
      screenshotBlock: boolOf(json['screenshotBlock']),
      buyerMark: boolOf(json['buyerMark']),
      buyerMarkText: strOrNull(json['buyerMarkText']),
      doctorButton: boolOf(json['doctorButton']),
    );
  }
}

class BookPrice {
  const BookPrice({required this.priceBdt, required this.methods});

  final double priceBdt;
  final List<String> methods;

  factory BookPrice.fromJson(Json json) => BookPrice(
    priceBdt: numOrNull(json['priceBdt']) ?? 0,
    methods: (json['method'] is List)
        ? (json['method'] as List)
              .map(strOf)
              .where((m) => m.isNotEmpty)
              .toList(growable: false)
        : const [],
  );
}

class PlacedBookOrder {
  const PlacedBookOrder({
    required this.orderId,
    required this.orderNo,
    required this.status,
    required this.amountBdt,
    required this.paymentMethod,
    this.redirectUrl,
    this.merchantTransactionId,
  });

  final String orderId;
  final String orderNo;
  final String status;
  final double amountBdt;
  final String paymentMethod;
  final String? redirectUrl;
  final String? merchantTransactionId;

  factory PlacedBookOrder.fromJson(Json json) => PlacedBookOrder(
    orderId: strOf(json['orderId']),
    orderNo: strOf(json['orderNo']),
    status: strOf(json['status']),
    amountBdt: numOrNull(json['amountBdt']) ?? 0,
    paymentMethod: strOf(json['paymentMethod']),
    redirectUrl: strOrNull(json['redirectUrl']),
    merchantTransactionId: strOrNull(json['merchantTransactionId']),
  );
}

class BookSyncState {
  const BookSyncState({
    required this.bookId,
    this.pageCount,
    this.pageCountChanged = false,
    this.progress = const [],
    this.bookmarks = const [],
    this.notes = const [],
  });

  final String bookId;
  final int? pageCount;
  final bool pageCountChanged;
  final List<Json> progress;
  final List<Json> bookmarks;
  final List<Json> notes;

  factory BookSyncState.fromJson(Json json) => BookSyncState(
    bookId: strOf(json['bookId']),
    pageCount: intOrNull(json['pageCount']),
    pageCountChanged: boolOf(json['pageCountChanged']),
    progress: rowsOf(json['progress']),
    bookmarks: rowsOf(json['bookmarks']),
    notes: rowsOf(json['notes']),
  );
}
