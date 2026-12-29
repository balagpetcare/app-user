/// Finding and looking: home (S02), subjects (S03), search (S04), list with filter (S05, S06) and
/// the author page (S07).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart';
import '../books_words.dart';
import '../data/books_api.dart';
import '../models/books_models.dart';
import '../state/books_store.dart';
import '../widgets/books_ui.dart';
import 'books_nav.dart';
import 'books_pages_book.dart';

BooksSource get _source => BooksStore.existing!.source;

class BooksHomePage extends StatefulWidget {
  const BooksHomePage({required this.nav, super.key});

  final BooksNav nav;

  @override
  State<BooksHomePage> createState() => _BooksHomePageState();
}

class _BooksHomePageState extends State<BooksHomePage> {
  BooksHome? _home;
  bool _loading = true;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _offline = false;
    });
    try {
      await widget.nav.store.refreshHome();
      if (!mounted) return;
      setState(() {
        _home = widget.nav.store.home;
        _loading = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _offline = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final store = nav.store;
    final bengali = nav.bengali;
    final home = _home;
    if (_loading && home == null) return const BooksLoading();
    if (home == null) {
      if (_offline) return _offlineView(context);
      return BooksMessageView(
        icon: Icons.cloud_off_outlined,
        title: nav.w('loadError'),
        body: nav.w('loadErrorBody'),
        actionLabel: nav.w('tryAgain'),
        onAction: _load,
      );
    }
    final continues = home.continueReading
        .where((b) => b.stillReadable)
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: BooksSpace.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              BooksSpace.gutter,
              BooksSpace.md,
              BooksSpace.gutter,
              BooksSpace.sm,
            ),
            child: InkWell(
              onTap: nav.openSearch,
              borderRadius: BorderRadius.circular(BooksSpace.controlRadius),
              child: Container(
                height: BooksSpace.target,
                padding: const EdgeInsets.symmetric(horizontal: BooksSpace.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(BooksSpace.controlRadius),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search),
                    const SizedBox(width: BooksSpace.sm),
                    Expanded(
                      child: Text(
                        nav.w('searchHint'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // S02: "where you stopped" exists only when there is something to continue.
          if (continues.isNotEmpty) ...[
            BooksSectionHeader(title: nav.w('whereStopped')),
            for (final book in continues.take(3)) _continueCard(context, book),
          ],
          if (home.subjects.isNotEmpty) ...[
            BooksSectionHeader(
              title: nav.w('animalBooks'),
              actionLabel: nav.w('seeAll'),
              onAction: () => nav.tab.value = 1,
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: BooksSpace.gutter,
                ),
                itemCount: home.subjects.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: BooksSpace.sm),
                itemBuilder: (context, index) {
                  final subject = home.subjects[index];
                  return ActionChip(
                    label: Text(subject.displayName(bengali)),
                    onPressed: () => nav.openList(
                      subjectSlug: subject.slug,
                      subjectName: subject.displayName(bengali),
                      title: subject.displayName(bengali),
                    ),
                  );
                },
              ),
            ),
          ],
          for (final shelf in home.shelves)
            if (shelf.books.isNotEmpty) ...[
              BooksSectionHeader(
                title: shelf.title,
                actionLabel: nav.w('seeAll'),
                onAction: () => nav.openList(
                  title: shelf.title,
                  access: shelf.id == 'free' ? 'FREE' : null,
                ),
              ),
              booksShelfRail([
                for (final book in shelf.books)
                  BookShelfCard(
                    title: book.displayTitle(bengali),
                    author: book.authorLine,
                    coverUrl: book.coverUrl,
                    access: book.access,
                    priceBdt: book.priceBdt,
                    isNew: book.isNew,
                    mediaUrl: store.source.mediaUrl,
                    bengali: bengali,
                    onTap: () =>
                        nav.openBook(book.slug.isEmpty ? book.id : book.slug),
                  ),
              ]),
            ],
          if (_offline) ...[
            const SizedBox(height: BooksSpace.lg),
            BooksMessageView(
              icon: Icons.wifi_off_outlined,
              title: nav.w('offlineTitle'),
              body: nav.w('offlineBody'),
              actionLabel: nav.w('tryAgain'),
              onAction: _load,
            ),
          ],
        ],
      ),
    );
  }

  Widget _offlineView(BuildContext context) {
    final nav = widget.nav;
    final store = nav.store;
    final books = store.offlineBooks;
    if (books.isEmpty) {
      return BooksMessageView(
        icon: Icons.wifi_off_outlined,
        title: nav.w('offlineTitle'),
        body: nav.w('offlineBody'),
        actionLabel: nav.w('tryAgain'),
        onAction: _load,
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: BooksSpace.xl),
      children: [
        BooksSectionHeader(title: nav.w('offlineTitle')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
          child: Text(nav.w('offlineBody')),
        ),
        BooksSectionHeader(title: nav.w('offlineCanRead')),
        for (final book in books)
          ListTile(
            leading: const Icon(Icons.download_done_outlined),
            title: Text(book.title.isEmpty ? book.bookId : book.title),
            onTap: () => nav.openBook(book.bookId),
          ),
        Padding(
          padding: const EdgeInsets.all(BooksSpace.gutter),
          child: FilledButton(
            onPressed: _load,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: Text(nav.w('tryAgain')),
          ),
        ),
      ],
    );
  }

  Widget _continueCard(BuildContext context, MyBook book) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final percent = bookPercent(book.progress, book.pageCount);
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: BooksSpace.gutter,
        vertical: BooksSpace.xs,
      ),
      child: Padding(
        padding: const EdgeInsets.all(BooksSpace.md),
        child: Row(
          children: [
            BookCover(
              url: book.coverUrl,
              title: book.displayTitle(bengali),
              mediaUrl: _source.mediaUrl,
              width: 64,
              height: 88,
            ),
            const SizedBox(width: BooksSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.displayTitle(bengali),
                    style: Theme.of(context).textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bookPageOf(
                      book.progress?.printedPage,
                      book.pageCount,
                      bengali,
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: BooksSpace.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: percent,
                      minHeight: 4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: BooksSpace.sm),
            FilledButton(
              onPressed: () => _continue(context, book),
              child: Text(nav.w('continueReading')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _continue(BuildContext context, MyBook book) async {
    final nav = widget.nav;
    try {
      final detail = await _source.book(book.id);
      if (!context.mounted) return;
      await nav.openReader(
        context,
        detail,
        pdfPage: book.progress?.pdfPage,
        printedPage: book.progress?.printedPage,
      );
    } on ApiException {
      if (!mounted) return;
      await nav.openBook(book.id);
    }
  }
}

class BooksSubjectsPage extends StatefulWidget {
  const BooksSubjectsPage({required this.nav, super.key});

  final BooksNav nav;

  @override
  State<BooksSubjectsPage> createState() => _BooksSubjectsPageState();
}

class _BooksSubjectsPageState extends State<BooksSubjectsPage> {
  List<BookSubject>? _subjects;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final rows = await widget.nav.store.loadSubjects();
      if (!mounted) return;
      setState(() => _subjects = rows);
    } on ApiException {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final subjects = _subjects;
    if (_error) {
      return BooksMessageView(
        icon: Icons.cloud_off_outlined,
        title: nav.w('loadError'),
        actionLabel: nav.w('tryAgain'),
        onAction: _load,
      );
    }
    if (subjects == null) return const BooksLoading();
    final animals = subjects
        .where((s) => s.kind == 'ANIMAL')
        .toList(growable: false);
    final topics = subjects
        .where((s) => s.kind != 'ANIMAL')
        .toList(growable: false);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            BooksSpace.gutter,
            BooksSpace.lg,
            BooksSpace.gutter,
            0,
          ),
          child: Text(
            nav.w('allSubjects'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        if (animals.isNotEmpty) ...[
          BooksSectionHeader(title: bookSubjectKind('ANIMAL', bengali)),
          _grid(animals),
        ],
        if (topics.isNotEmpty) ...[
          BooksSectionHeader(title: bookSubjectKind('TOPIC', bengali)),
          _grid(topics),
        ],
        const SizedBox(height: BooksSpace.xl),
      ],
    );
  }

  Widget _grid(List<BookSubject> rows) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
      child: Wrap(
        spacing: BooksSpace.sm,
        runSpacing: BooksSpace.sm,
        children: [
          for (final subject in rows)
            ActionChip(
              avatar: const Icon(Icons.menu_book_outlined, size: 18),
              label: Text(subject.displayName(bengali)),
              onPressed: () => nav.openList(
                subjectSlug: subject.slug,
                subjectName: subject.displayName(bengali),
                title: subject.displayName(bengali),
              ),
            ),
        ],
      ),
    );
  }
}

class BookSearchPage extends StatefulWidget {
  const BookSearchPage({required this.nav, super.key});

  final BooksNav nav;

  @override
  State<BookSearchPage> createState() => _BookSearchPageState();
}

class _BookSearchPageState extends State<BookSearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _request = 0;
  BookSearchResults? _results;
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final word = value.trim();
    if (word.isEmpty) {
      setState(() {
        _results = null;
        _loading = false;
      });
      return;
    }
    // S04: wait until typing stops; a late answer for an older word is thrown away.
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(word));
  }

  Future<void> _search(String word) async {
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final results = await _source.search(word);
      if (!mounted || request != _request) return;
      setState(() {
        _results = results;
        _loading = false;
      });
      await widget.nav.store.addRecent(word);
    } on ApiException {
      if (!mounted || request != _request) return;
      setState(() {
        _results = BookSearchResults.empty;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final results = _results;
    final recent = nav.store.recentSearches;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: nav.w('searchHint'),
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
          onSubmitted: (value) {
            final word = value.trim();
            if (word.isNotEmpty) _search(word);
          },
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            booksIconButton(
              icon: Icons.clear,
              label: nav.w('clearRecent'),
              onPressed: () {
                _controller.clear();
                _onChanged('');
              },
            ),
        ],
      ),
      body: _loading && results == null
          ? const BooksLoading()
          : ListView(
              children: [
                if (results == null) ...[
                  if (recent.isNotEmpty) ...[
                    BooksSectionHeader(
                      title: nav.w('recent'),
                      actionLabel: nav.w('clearRecent'),
                      onAction: () async {
                        await nav.store.clearRecent();
                        setState(() {});
                      },
                    ),
                    for (final word in recent)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(word),
                        onTap: () {
                          _controller.text = word;
                          _search(word);
                        },
                      ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.all(BooksSpace.xl),
                      child: Text(
                        nav.w('searchEmpty'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ] else if (results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(BooksSpace.xl),
                    child: Text(
                      nav.w('searchNoResult'),
                      textAlign: TextAlign.center,
                    ),
                  )
                else ...[
                  if (results.books.isNotEmpty) ...[
                    BooksSectionHeader(title: nav.w('books')),
                    for (final book in results.books)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: BooksSpace.gutter,
                        ),
                        child: BookListTile(
                          title: book.displayTitle(bengali),
                          author: book.authorLine,
                          coverUrl: book.coverUrl,
                          access: book.access,
                          priceBdt: book.priceBdt,
                          mediaUrl: _source.mediaUrl,
                          bengali: bengali,
                          onTap: () => nav.openBook(
                            book.slug.isEmpty ? book.id : book.slug,
                          ),
                        ),
                      ),
                  ],
                  if (results.authors.isNotEmpty) ...[
                    BooksSectionHeader(title: nav.w('authors')),
                    for (final author in results.authors)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage: author.photoUrl == null
                              ? null
                              : NetworkImage(
                                  _source.mediaUrl(author.photoUrl!),
                                ),
                          child: author.photoUrl == null
                              ? const Icon(Icons.person_outline)
                              : null,
                        ),
                        title: Text(author.displayName(bengali)),
                        subtitle: author.credentials == null
                            ? null
                            : Text(author.credentials!),
                        onTap: () => nav.openAuthor(author.id),
                      ),
                  ],
                  if (results.inside.isNotEmpty) ...[
                    BooksSectionHeader(title: nav.w('insideFound')),
                    for (final hit in results.inside)
                      ListTile(
                        title: Text(hit.title),
                        subtitle: Text(
                          hit.snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: hit.pdfPage == null
                            ? null
                            : Text(bookPageOf(hit.pdfPage, null, bengali)),
                        onTap: () => nav.push(
                          BookPage(
                            nav: nav,
                            idOrSlug: hit.bookId,
                            startPage: hit.pdfPage,
                          ),
                        ),
                      ),
                  ],
                ],
                const SizedBox(height: BooksSpace.xl),
              ],
            ),
    );
  }
}

class BookListPage extends StatefulWidget {
  const BookListPage({
    required this.nav,
    this.subjectSlug,
    this.subjectName,
    this.query,
    this.access,
    this.title = '',
    super.key,
  });

  final BooksNav nav;
  final String? subjectSlug;
  final String? subjectName;
  final String? query;
  final String? access;
  final String title;

  @override
  State<BookListPage> createState() => _BookListPageState();
}

class _BookListPageState extends State<BookListPage> {
  final _items = <BookCard>[];
  final _scroll = ScrollController();
  String? _cursor;
  String? _access;
  String _sort = 'new';
  bool _loading = true;
  bool _more = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _access = widget.access;
    _scroll.addListener(_maybeMore);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_cursor == null || _more)) return;
    setState(() {
      if (more) {
        _more = true;
      } else {
        _loading = true;
        _error = false;
      }
    });
    try {
      final page = await _source.list(
        subject: widget.subjectSlug,
        q: widget.query,
        access: _access,
        sort: _sort,
        cursor: more ? _cursor : null,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _cursor = page.next;
        _loading = false;
        _more = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _more = false;
        if (!more) _error = true;
      });
    }
  }

  void _maybeMore() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      _load(more: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final heading = widget.title.isNotEmpty
        ? widget.title
        : widget.subjectName ?? nav.w('books');
    return Scaffold(
      appBar: AppBar(
        title: Text(heading),
        actions: [
          booksIconButton(
            icon: Icons.tune,
            label: nav.w('filter'),
            onPressed: _openFilter,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BooksSpace.gutter,
              vertical: BooksSpace.sm,
            ),
            child: Row(
              children: [
                for (final option in <(String?, String)>[
                  (null, nav.w('all')),
                  ('FREE', nav.w('free')),
                  ('PAID', nav.w('toBuy')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: BooksSpace.sm),
                    child: ChoiceChip(
                      label: Text(option.$2),
                      selected: _access == option.$1,
                      onSelected: (_) {
                        setState(() => _access = option.$1);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _error
                ? BooksMessageView(
                    icon: Icons.cloud_off_outlined,
                    title: nav.w('loadError'),
                    actionLabel: nav.w('tryAgain'),
                    onAction: _load,
                  )
                : _loading && _items.isEmpty
                ? const BooksLoading()
                : _items.isEmpty
                ? BooksMessageView(
                    icon: Icons.menu_book_outlined,
                    title: nav.w('emptySubject'),
                    body: nav.w('emptySubjectBody'),
                    actionLabel: nav.w('seeBooks'),
                    onAction: () {
                      setState(() {
                        _access = null;
                        _sort = 'new';
                      });
                      _load();
                    },
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(
                      horizontal: BooksSpace.gutter,
                    ),
                    itemCount: _items.length + (_more ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _items.length) return const BooksLoading();
                      final book = _items[index];
                      return BookListTile(
                        title: book.displayTitle(bengali),
                        author: book.authorLine,
                        coverUrl: book.coverUrl,
                        access: book.access,
                        priceBdt: book.priceBdt,
                        badge: book.isNew ? nav.w('tagNew') : null,
                        mediaUrl: _source.mediaUrl,
                        bengali: bengali,
                        onTap: () => nav.openBook(
                          book.slug.isEmpty ? book.id : book.slug,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilter() async {
    final nav = widget.nav;
    final bengali = nav.bengali;
    var sort = _sort;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nav.w('filterTitle'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: BooksSpace.sm),
                Text(nav.w('sortBy')),
                RadioGroup<String>(
                  groupValue: sort,
                  onChanged: (value) => setSheet(() => sort = value ?? sort),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final option in booksSortOrder)
                        RadioListTile<String>(
                          value: option.$1,
                          title: Text(bookWord(option.$2, bengali)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: BooksSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setSheet(() => sort = 'new');
                        },
                        child: Text(nav.w('reset')),
                      ),
                    ),
                    const SizedBox(width: BooksSpace.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          setState(() => _sort = sort);
                          Navigator.pop(context);
                          _load();
                        },
                        child: Text(nav.w('seeBooks')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: BooksSpace.md),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AuthorPageView extends StatefulWidget {
  const AuthorPageView({required this.nav, required this.authorId, super.key});

  final BooksNav nav;
  final String authorId;

  @override
  State<AuthorPageView> createState() => _AuthorPageViewState();
}

class _AuthorPageViewState extends State<AuthorPageView> {
  AuthorPage? _author;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final author = await _source.author(widget.authorId);
      if (!mounted) return;
      setState(() => _author = author);
    } on ApiException {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  Future<void> _toggleFollow() async {
    final nav = widget.nav;
    final author = _author;
    if (author == null) return;
    if (!await nav.ensureSignedIn(context)) return;
    final on = !author.following;
    setState(() => _author = author.copyWith(following: on));
    try {
      await _source.follow(author.id, on);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _author = author);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final author = _author;
    if (_error) {
      return Scaffold(
        appBar: AppBar(title: Text(nav.w('author'))),
        body: BooksMessageView(
          icon: Icons.person_off_outlined,
          title: nav.w('loadError'),
          actionLabel: nav.w('tryAgain'),
          onAction: _load,
        ),
      );
    }
    if (author == null) {
      return Scaffold(
        appBar: AppBar(title: Text(nav.w('author'))),
        body: const BooksLoading(),
      );
    }
    final credentials = author.degree ?? author.title;
    final bio = author.bio;
    return Scaffold(
      appBar: AppBar(title: Text(nav.w('author'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: BooksSpace.xl),
        children: [
          Padding(
            padding: const EdgeInsets.all(BooksSpace.gutter),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundImage: author.photoUrl == null
                      ? null
                      : NetworkImage(_source.mediaUrl(author.photoUrl!)),
                  child: author.photoUrl == null
                      ? const Icon(Icons.person_outline, size: 36)
                      : null,
                ),
                const SizedBox(width: BooksSpace.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author.displayName(bengali),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (credentials != null)
                        Text(
                          credentials,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      const SizedBox(height: BooksSpace.sm),
                      Wrap(
                        spacing: BooksSpace.sm,
                        runSpacing: BooksSpace.xs,
                        children: [
                          author.following
                              ? OutlinedButton(
                                  onPressed: _toggleFollow,
                                  child: Text(nav.w('following')),
                                )
                              : FilledButton.tonal(
                                  onPressed: _toggleFollow,
                                  child: Text(nav.w('follow')),
                                ),
                          // S07: the doctor button only when an active doctor backs the name.
                          if (author.doctorAvailable && nav.onSeeDoctor != null)
                            FilledButton(
                              onPressed: nav.onSeeDoctor,
                              child: Text(nav.w('seeDoctor')),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (bio != null && bio.isNotEmpty) ...[
            BooksSectionHeader(title: nav.w('bio')),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BooksSpace.gutter,
              ),
              child: Text(bio),
            ),
          ],
          BooksSectionHeader(title: nav.w('authorBooks')),
          for (final book in author.books)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BooksSpace.gutter,
              ),
              child: BookListTile(
                title: book.displayTitle(bengali),
                coverUrl: book.coverUrl,
                access: book.access,
                priceBdt: book.priceBdt,
                mediaUrl: _source.mediaUrl,
                bengali: bengali,
                onTap: () =>
                    nav.openBook(book.slug.isEmpty ? book.id : book.slug),
              ),
            ),
        ],
      ),
    );
  }
}
