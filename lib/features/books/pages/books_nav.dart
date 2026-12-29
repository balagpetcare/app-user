/// All library navigation in one place (C1, D1). The library is pushed as its own route with its
/// own bottom bar and four tab navigators, so Android back walks back through library pages and
/// then to the app. The reader opens over everything, without bars.
library;

import 'package:material_ui/material_ui.dart';

import '../books_words.dart';
import '../models/books_models.dart';
import '../state/books_store.dart';
import '../widgets/books_ui.dart';
import 'books_pages_book.dart';
import 'books_pages_find.dart';
import 'books_pages_mine.dart';
import 'books_reader.dart';

class BooksNav {
  BooksNav({
    required this.store,
    required this.bengali,
    this.onSignIn,
    this.onSeeDoctor,
  });

  final BooksStore store;
  final bool bengali;
  final VoidCallback? onSignIn;
  final VoidCallback? onSeeDoctor;

  final tab = ValueNotifier<int>(0);
  final navigators = List.generate(4, (_) => GlobalKey<NavigatorState>());

  NavigatorState? get _current => navigators[tab.value].currentState;

  Future<T?> push<T>(Widget page) async =>
      _current?.push<T>(MaterialPageRoute<T>(builder: (_) => page));

  String w(String key) => bookWord(key, bengali);

  bool get signedIn => store.userId != null;

  /// D2: an action that needs an account asks for sign-in first, and the customer comes back to
  /// the same place afterwards.
  Future<bool> ensureSignedIn(BuildContext context) async {
    if (signedIn) return true;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(w('signInToContinue')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(w('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(w('signInNeeded')),
          ),
        ],
      ),
    );
    if (go == true) onSignIn?.call();
    return false;
  }

  Future<void> openBook(String idOrSlug) =>
      push(BookPage(nav: this, idOrSlug: idOrSlug));

  Future<void> openAuthor(String authorId) =>
      push(AuthorPageView(nav: this, authorId: authorId));

  Future<void> openList({
    String? subjectSlug,
    String? subjectName,
    String? query,
    String? access,
    String title = '',
  }) => push(
    BookListPage(
      nav: this,
      subjectSlug: subjectSlug,
      subjectName: subjectName,
      query: query,
      access: access,
      title: title,
    ),
  );

  Future<void> openSearch() => push(BookSearchPage(nav: this));

  Future<void> openReview(BookDetail detail) =>
      push(BookReviewPage(nav: this, detail: detail));

  Future<void> openCheckout(BookDetail detail) =>
      push(BookCheckoutPage(nav: this, detail: detail));

  Future<void> openPaid(BookDetail detail) =>
      push(BookPaidPage(nav: this, detail: detail));

  /// The reader hides the library bars, so it opens on the app's navigator.
  Future<void> openReader(
    BuildContext context,
    BookDetail detail, {
    int? pdfPage,
    int? printedPage,
    bool sample = false,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => BooksReaderPage(
        nav: this,
        detail: detail,
        startPage: pdfPage,
        startPrintedPage: printedPage,
        sample: sample,
      ),
    ),
  );

  /// Q2: a downloaded book opens straight from the phone. `BookPage` needs the server, so a download
  /// builds a small detail from the stored copy and opens the reader on it directly.
  Future<void> openLocalBook(BuildContext context, OfflineBook book) {
    final detail = BookDetail(
      card: BookCard(
        id: book.bookId,
        slug: book.bookId,
        title: book.title.isEmpty ? book.bookId : book.title,
        pageCount: null,
      ),
      owned: true,
    );
    return openReader(context, detail);
  }

  Future<void> openEmergency(
    BuildContext context,
    BookDetail detail,
    BookToc? toc,
  ) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => BookEmergencyPage(nav: this, detail: detail, toc: toc),
    ),
  );
}

/// Counts the pages a tab's own navigator holds, so the library's bar can step aside when a page
/// with a bar of its own (a book, a list, the contents) is on top. Without it the customer saw two
/// bars and two back arrows stacked on one screen.
class _TabDepth extends NavigatorObserver {
  _TabDepth(this.onChanged);

  final void Function() onChanged;
  int depth = 0;

  void _set(int value) {
    if (depth == value) return;
    depth = value;
    // A push or pop can happen while a frame is being built, and the library shell rebuilds on this
    // change, so the rebuild waits for the end of the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => onChanged());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _set(depth + 1);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(depth > 0 ? depth - 1 : 0);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(depth > 0 ? depth - 1 : 0);
}

/// The pushed library: four tabs, one bottom bar, nothing else changed in the app.
class BooksRootPage extends StatefulWidget {
  const BooksRootPage({
    required this.store,
    required this.bengali,
    this.onSignIn,
    this.onSeeDoctor,
    this.initialTab = 0,
    super.key,
  });

  final BooksStore store;
  final bool bengali;
  final VoidCallback? onSignIn;
  final VoidCallback? onSeeDoctor;
  final int initialTab;

  @override
  State<BooksRootPage> createState() => _BooksRootPageState();
}

class _BooksRootPageState extends State<BooksRootPage> {
  late final BooksNav _nav = BooksNav(
    store: widget.store,
    bengali: widget.bengali,
    onSignIn: widget.onSignIn,
    onSeeDoctor: widget.onSeeDoctor,
  )..tab.value = widget.initialTab;

  late final List<_TabDepth> _depth = List.generate(
    4,
    (_) => _TabDepth(() {
      if (mounted) setState(() {});
    }),
  );

  /// True while the tab on screen shows one of its own pushed pages, each of which carries its own
  /// app bar.
  bool get _innerPage => _depth[_nav.tab.value].depth > 0;

  @override
  void dispose() {
    _nav.tab.dispose();
    super.dispose();
  }

  bool _popTab() {
    final navigator = _nav.navigators[_nav.tab.value].currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return true;
    }
    return false;
  }

  void _selectTab(int index) {
    if (_nav.tab.value == index) {
      _nav.navigators[index].currentState?.popUntil((route) => route.isFirst);
      return;
    }
    _nav.tab.value = index;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      BooksHomePage(nav: _nav),
      BooksSubjectsPage(nav: _nav),
      BooksMyBooksPage(nav: _nav),
      BooksDownloadsPage(nav: _nav),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Q1: inside a tab, back one page; on another tab, go to the first tab; at the root of the
        // first tab, close the library. `pop()` closes the library route (a second maybePop would only
        // meet this same PopScope again).
        if (_popTab()) return;
        if (_nav.tab.value != 0) {
          _selectTab(0);
          return;
        }
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: _innerPage
            ? null
            : AppBar(
                title: Text(_nav.w('title')),
                actions: [
                  booksIconButton(
                    icon: Icons.search,
                    label: _nav.w('searchHint'),
                    onPressed: () => _nav.openSearch(),
                  ),
                ],
              ),
        body: ValueListenableBuilder<int>(
          valueListenable: _nav.tab,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: [
              for (var i = 0; i < 4; i++)
                Navigator(
                  key: _nav.navigators[i],
                  observers: [_depth[i]],
                  onGenerateRoute: (settings) => MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => pages[i],
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: ValueListenableBuilder<int>(
          valueListenable: _nav.tab,
          builder: (context, index, _) => BooksBottomBar(
            index: index,
            onSelect: _selectTab,
            bengali: widget.bengali,
          ),
        ),
      ),
    );
  }
}

/// The one entry the app needs: push the library and make sure the shared store knows who is
/// signed in.
Future<void> openBooksLibrary(
  BuildContext context, {
  required BooksStore store,
  required bool bengali,
  VoidCallback? onSignIn,
  VoidCallback? onSeeDoctor,
  int initialTab = 0,
}) {
  if (onSeeDoctor != null) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BooksRootPage(
          store: store,
          bengali: bengali,
          onSignIn: onSignIn,
          onSeeDoctor: onSeeDoctor,
          initialTab: initialTab,
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BooksRootPage(
        store: store,
        bengali: bengali,
        onSignIn: onSignIn,
        initialTab: initialTab,
      ),
    ),
  );
}
