/// One book: details (S08), the contents (S09), the end of the sample (S10), a review (S11), a
/// closed checkout (S12, S13) and the emergency page (S20).
library;

import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart';
import '../books_words.dart';
import '../data/books_api.dart';
import '../models/books_models.dart';
import '../state/books_store.dart';
import '../widgets/books_download.dart';
import '../widgets/books_ui.dart';
import 'books_nav.dart';

class BookPage extends StatefulWidget {
  const BookPage({
    required this.nav,
    required this.idOrSlug,
    this.startPage,
    super.key,
  });

  final BooksNav nav;
  final String idOrSlug;
  final int? startPage;

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  BookDetail? _detail;
  BookToc? _toc;
  List<BookReview> _reviews = const [];
  BookPrice? _price;
  bool _loading = true;
  bool _error = false;
  bool _aboutOpen = false;
  bool _busy = false;

  BooksSource get _source => widget.nav.store.source;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final detail = await _source.book(widget.idOrSlug);
      final toc = await _source
          .toc(detail.id)
          .catchError((_) => BookToc(bookId: detail.id, entries: const []));
      final reviews = await _source
          .reviews(detail.id)
          .catchError((_) => const <BookReview>[]);
      BookPrice? price;
      if (!detail.card.isFree) {
        try {
          price = await _source.price(detail.id);
        } on ApiException {
          price = null;
        }
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _toc = toc;
        _reviews = reviews;
        _price = price;
        _loading = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _toggleFavorite() async {
    final nav = widget.nav;
    final detail = _detail;
    if (detail == null) return;
    if (!await nav.ensureSignedIn(context)) return;
    final on = !detail.favorite;
    setState(() => _detail = detail.copyWith(favorite: on));
    try {
      await _source.favorite(detail.id, on);
    } on ApiException {
      if (!mounted) return;
      setState(() => _detail = detail);
    }
  }

  /// D3: a free book is one tap; paid books stay closed until sales open (G2).
  Future<void> _takeOrRead() async {
    final nav = widget.nav;
    final detail = _detail;
    if (detail == null) return;
    if (detail.owned) {
      await nav.openReader(
        context,
        detail,
        pdfPage: detail.progress?.pdfPage ?? widget.startPage,
        printedPage: detail.progress?.printedPage,
      );
      return;
    }
    if (!await nav.ensureSignedIn(context)) return;
    setState(() => _busy = true);
    try {
      if (detail.card.isFree) {
        await nav.store.claim(detail.id);
        if (!mounted) return;
        final fresh = await _source.book(detail.id);
        if (!mounted) return;
        setState(() {
          _detail = fresh;
          _busy = false;
        });
        await nav.openReader(context, fresh);
        return;
      }
      setState(() => _busy = false);
      if (!detail.saleOpen) {
        _say(nav.w('comingSoon'));
        return;
      }
      await nav.openCheckout(detail);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _say(error.message);
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final detail = _detail;
    if (_loading && detail == null) {
      return Scaffold(appBar: AppBar(), body: const BooksLoading());
    }
    if (_error && detail == null) {
      return Scaffold(
        appBar: AppBar(),
        body: BooksMessageView(
          icon: Icons.cloud_off_outlined,
          title: nav.w('loadError'),
          body: nav.w('loadErrorBody'),
          actionLabel: nav.w('tryAgain'),
          onAction: _load,
        ),
      );
    }
    if (detail == null) return const SizedBox.shrink();
    final card = detail.card;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final toc = _toc;
    final description = detail.description;
    final chapters =
        toc?.entries.where((e) => e.isChapter).toList(growable: false) ??
        const <TocEntry>[];
    final price = _price?.priceBdt ?? card.priceBdt;
    final buttonLabel = detail.owned
        ? nav.w('readNow')
        : card.isFree
        ? nav.w('takeFree')
        : detail.saleOpen
        ? nav.w('buyBook')
        : nav.w('comingSoon');
    return Scaffold(
      appBar: AppBar(
        // The library's own bar steps aside for this page, so the book's name belongs here.
        title: Text(
          card.displayTitle(bengali),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          booksIconButton(
            icon: detail.favorite ? Icons.favorite : Icons.favorite_border,
            label: nav.w('favourite'),
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          Padding(
            padding: const EdgeInsets.all(BooksSpace.gutter),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(
                  url: card.coverUrl,
                  title: card.displayTitle(bengali),
                  mediaUrl: _source.mediaUrl,
                  width: 128,
                  height: 176,
                ),
                const SizedBox(width: BooksSpace.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card.displayTitle(bengali), style: text.titleLarge),
                      if (card.subtitle != null &&
                          card.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: BooksSpace.xs),
                        Text(
                          card.subtitle!,
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (card.authors.isNotEmpty) ...[
                        const SizedBox(height: BooksSpace.sm),
                        InkWell(
                          onTap: () => nav.openAuthor(card.authors.first.id),
                          child: Text(
                            card.authors.first.displayName(bengali),
                            style: text.bodyMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: BooksSpace.sm),
                      // S08: facts that are missing are left out — no zero, no bracket.
                      Wrap(
                        spacing: BooksSpace.lg,
                        runSpacing: BooksSpace.xs,
                        children: [
                          if (card.pageCount != null)
                            _fact(
                              context,
                              bookNumber(card.pageCount!, bengali),
                              nav.w('pages'),
                            ),
                          if (chapters.isNotEmpty)
                            _fact(
                              context,
                              bookNumber(chapters.length, bengali),
                              nav.w('chapters'),
                            ),
                          if (detail.language != null &&
                              detail.language!.isNotEmpty)
                            _fact(
                              context,
                              bookLanguage(detail.language!, bengali),
                              nav.w('language'),
                            ),
                          if (detail.sizeMb != null)
                            _fact(
                              context,
                              bookSize(detail.sizeMb, bengali),
                              nav.w('size'),
                            ),
                        ],
                      ),
                      const SizedBox(height: BooksSpace.sm),
                      if (detail.ratingAverage != null)
                        Row(
                          children: [
                            const Icon(Icons.star, size: 18, color: booksGold),
                            const SizedBox(width: 2),
                            Text(
                              '${bengali ? bnDigits(detail.ratingAverage!.toStringAsFixed(1)) : detail.ratingAverage!.toStringAsFixed(1)}'
                              ' (${bookNumber(detail.ratingCount, bengali)})',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        nav.openReader(context, detail, sample: true),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(BooksSpace.target),
                    ),
                    child: Text(nav.w('sample')),
                  ),
                ),
                const SizedBox(width: BooksSpace.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openContents(context, detail, toc),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(BooksSpace.target),
                    ),
                    child: Text(nav.w('contents')),
                  ),
                ),
              ],
            ),
          ),
          if (description != null && description.isNotEmpty) ...[
            BooksSectionHeader(title: nav.w('aboutBook')),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BooksSpace.gutter,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    maxLines: _aboutOpen ? null : 4,
                    overflow: _aboutOpen ? null : TextOverflow.ellipsis,
                  ),
                  TextButton(
                    onPressed: () => setState(() => _aboutOpen = !_aboutOpen),
                    child: Text(nav.w(_aboutOpen ? 'readLess' : 'readMore')),
                  ),
                ],
              ),
            ),
          ],
          if (chapters.isNotEmpty) ...[
            BooksSectionHeader(
              title: nav.w('allChapters'),
              actionLabel: nav.w('contents'),
              onAction: () => _openContents(context, detail, toc),
            ),
            for (final (index, chapter) in chapters.take(6).indexed)
              ListTile(
                key: ValueKey(chapter.id),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: BooksSpace.gutter,
                ),
                leading: _ChapterBadge(
                  number: chapterNumberOf(chapter, index),
                  bengali: bengali,
                ),
                title: Text(
                  chapter.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: chapter.printedPage == null
                    ? (chapter.locked
                          ? const Icon(Icons.lock_outline, size: 18)
                          : null)
                    : Text(
                        bengali
                            ? (chapter.printedPageBn ??
                                  bnDigits(chapter.printedPage!))
                            : '${chapter.printedPage}',
                      ),
                onTap: () => _openChapter(context, detail, chapter),
              ),
            if (chapters.length > 6)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: BooksSpace.sm),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _openContents(context, detail, toc),
                    child: Text(
                      '${nav.w('viewAllChapters')} (${bookNumber(chapters.length, bengali)})',
                    ),
                  ),
                ),
              ),
          ],
          ...[
            BooksSectionHeader(
              title: nav.w('reviews'),
              actionLabel: detail.owned ? nav.w('writeReview') : null,
              onAction: detail.owned ? () => nav.openReview(detail) : null,
            ),
            if (_reviews.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BooksSpace.gutter,
                ),
                child: Text(nav.w('noReviews')),
              )
            else
              for (final review in _reviews.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BooksSpace.gutter,
                    vertical: BooksSpace.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < review.stars && i < 5; i++)
                            const Icon(Icons.star, size: 16, color: booksGold),
                          if (review.createdAt != null) ...[
                            const SizedBox(width: BooksSpace.sm),
                            Text(
                              bookDate(review.createdAt, bengali),
                              style: text.bodySmall,
                            ),
                          ],
                        ],
                      ),
                      if (review.tags.isNotEmpty)
                        Wrap(
                          spacing: BooksSpace.xs,
                          children: [
                            for (final tag in review.tags)
                              BooksBadge(text: tag),
                          ],
                        ),
                      if (review.text != null && review.text!.isNotEmpty)
                        Text(review.text!),
                    ],
                  ),
                ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: ListenableBuilder(
          listenable: nav.store,
          builder: (context, _) {
            final phase = bookDownloadPhase(nav.store, detail.id);
            final percent = bookDownloadPercent(nav.store, detail.id);
            final job = nav.store.jobOf(detail.id);
            final showRing = detail.owned || phase != BookDownloadPhase.idle;
            final scheme = Theme.of(context).colorScheme;
            final status = switch (phase) {
              BookDownloadPhase.running =>
                '${nav.w('downloading')} ${bookDigits('$percent', bengali)}%'
                    '${job == null ? '' : ' · ${bookDownloadSizes(job, bengali)}'}  ·  ${nav.w('tapToPause')}',
              BookDownloadPhase.paused =>
                '${nav.w('downloadPaused')} ${bookDigits('$percent', bengali)}%  ·  ${nav.w('tapToResume')}',
              BookDownloadPhase.failed =>
                '${job?.error ?? nav.w('downloadFailed')}  ·  ${nav.w('tapToRetry')}',
              BookDownloadPhase.ready => nav.w('savedOnPhone'),
              BookDownloadPhase.idle => '',
            };
            return Padding(
              padding: const EdgeInsets.all(BooksSpace.gutter),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showRing && status.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: BooksSpace.sm),
                      child: Text(
                        status,
                        style: text.bodySmall?.copyWith(
                          color: phase == BookDownloadPhase.failed
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  Row(
                    children: [
                      if (showRing)
                        Padding(
                          padding: const EdgeInsets.only(right: BooksSpace.md),
                          child: BookDownloadRing(
                            phase: phase,
                            percent: percent,
                            bengali: bengali,
                            onTap: () => _ringTap(detail, phase),
                          ),
                        ),
                      if (price != null && !card.isFree)
                        Padding(
                          padding: const EdgeInsets.only(right: BooksSpace.md),
                          child: Text(
                            '৳ ${bookPrice(price, bengali)}',
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      Expanded(
                        child: FilledButton(
                          onPressed:
                              _busy ||
                                  (!detail.owned &&
                                      !card.isFree &&
                                      !detail.saleOpen)
                              ? () {
                                  if (!detail.owned &&
                                      !card.isFree &&
                                      !detail.saleOpen) {
                                    _say(nav.w('comingSoon'));
                                  }
                                }
                              : _takeOrRead,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(
                              BooksSpace.mainButton,
                            ),
                            backgroundColor: scheme.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  buttonLabel,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// One tap on the ring: start, pause, resume, try again — or, when the copy is on the phone, offer
  /// to take it off.
  Future<void> _ringTap(BookDetail detail, BookDownloadPhase phase) async {
    final nav = widget.nav;
    final store = nav.store;
    switch (phase) {
      case BookDownloadPhase.running:
        store.pause(detail.id);
      case BookDownloadPhase.ready:
        final remove = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(nav.w('removeAsk')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(nav.w('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(nav.w('removeFromPhone')),
              ),
            ],
          ),
        );
        if (remove == true) await store.removeDownload(detail.id);
      case BookDownloadPhase.idle:
      case BookDownloadPhase.paused:
      case BookDownloadPhase.failed:
        if (!await nav.ensureSignedIn(context)) return;
        try {
          final licence = await store.source.licence(
            detail.id,
            await booksInstallationId(),
          );
          final title = detail.card.displayTitle(nav.bengali);
          await store.download(detail.id, licence, title: title);
          await store.rememberTitle(detail.id, title);
        } on ApiException catch (error) {
          _say(error.message);
        }
    }
  }

  Widget _fact(BuildContext context, String value, String label) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: text.titleSmall),
        Text(
          label,
          style: text.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Future<void> _openContents(
    BuildContext context,
    BookDetail detail,
    BookToc? toc,
  ) => widget.nav.push(
    BookContentsPage(nav: widget.nav, detail: detail, toc: toc),
  );

  void _openChapter(BuildContext context, BookDetail detail, TocEntry chapter) {
    final nav = widget.nav;
    if (chapter.locked && !chapter.isSample) {
      _say(nav.w('locked'));
      return;
    }
    if (chapter.pdfPage == null) {
      _openContents(context, detail, _toc);
      return;
    }
    nav.openReader(
      context,
      detail,
      pdfPage: chapter.pdfPage,
      printedPage: chapter.printedPage,
      sample: !detail.owned && chapter.isSample,
    );
  }
}

class BookContentsPage extends StatefulWidget {
  const BookContentsPage({
    required this.nav,
    required this.detail,
    this.toc,
    super.key,
  });

  final BooksNav nav;
  final BookDetail detail;
  final BookToc? toc;

  @override
  State<BookContentsPage> createState() => _BookContentsPageState();
}

class _BookContentsPageState extends State<BookContentsPage> {
  BookToc? _toc;
  bool _error = false;
  final _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _toc = widget.toc;
    if (_toc == null) _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final toc = await widget.nav.store.source.toc(widget.detail.id);
      if (!mounted) return;
      setState(() => _toc = toc);
    } on ApiException {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final toc = _toc;
    if (_error) {
      return Scaffold(
        appBar: AppBar(title: Text(nav.w('contents'))),
        body: BooksMessageView(
          icon: Icons.cloud_off_outlined,
          title: nav.w('loadError'),
          actionLabel: nav.w('tryAgain'),
          onAction: _load,
        ),
      );
    }
    if (toc == null) {
      return Scaffold(
        appBar: AppBar(title: Text(nav.w('contents'))),
        body: const BooksLoading(),
      );
    }
    final chapters = toc.entries
        .where((e) => e.isChapter)
        .toList(growable: false);
    final emergency = toc.firstEmergency;
    return Scaffold(
      appBar: AppBar(title: Text(nav.w('contents'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: BooksSpace.xl),
        children: [
          // S09: the red box exists only when the book itself has emergency entries.
          if (toc.hasEmergency && emergency != null)
            Padding(
              padding: const EdgeInsets.all(BooksSpace.gutter),
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(BooksSpace.cardRadius),
                child: InkWell(
                  borderRadius: BorderRadius.circular(BooksSpace.cardRadius),
                  onTap: () => nav.openEmergency(context, widget.detail, toc),
                  child: Padding(
                    padding: const EdgeInsets.all(BooksSpace.md),
                    child: Row(
                      children: [
                        Icon(
                          Icons.emergency_outlined,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: BooksSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nav.w('emergency'),
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                              ),
                              Text(
                                [
                                  if (emergency.chapterLabel != null)
                                    bookDigits(
                                      emergency.chapterLabel!,
                                      bengali,
                                    ),
                                  if (emergency.printedPage != null)
                                    bookPageOf(
                                      emergency.printedPage,
                                      null,
                                      bengali,
                                    ).split(' /').first,
                                ].join(', '),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          for (final chapter in chapters) ...[
            Builder(
              builder: (context) {
                final children = toc.childrenOf(chapter.id);
                final open = _expanded.contains(chapter.id);
                return Column(
                  children: [
                    ListTile(
                      leading: _ChapterBadge(
                        number: chapterNumberOf(
                          chapter,
                          chapters.indexOf(chapter),
                        ),
                        bengali: bengali,
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(chapter.title)),
                          if (chapter.locked)
                            const Icon(Icons.lock_outline, size: 18),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (chapter.printedPage != null)
                            Text(
                              bengali
                                  ? (chapter.printedPageBn ??
                                        bnDigits(chapter.printedPage!))
                                  : '${chapter.printedPage}',
                            ),
                          if (children.isNotEmpty)
                            Icon(open ? Icons.expand_less : Icons.expand_more),
                        ],
                      ),
                      onTap: () {
                        if (children.isNotEmpty) {
                          setState(() {
                            if (!_expanded.add(chapter.id))
                              _expanded.remove(chapter.id);
                          });
                          return;
                        }
                        _open(chapter);
                      },
                    ),
                    if (open)
                      for (final child in children)
                        Padding(
                          padding: const EdgeInsets.only(left: 24),
                          child: ListTile(
                            dense: true,
                            title: Text(child.title),
                            trailing: child.printedPage == null
                                ? (child.locked
                                      ? const Icon(Icons.lock_outline, size: 16)
                                      : null)
                                : Text(
                                    bengali
                                        ? (child.printedPageBn ??
                                              bnDigits(child.printedPage!))
                                        : '${child.printedPage}',
                                  ),
                            onTap: () => _open(child),
                          ),
                        ),
                  ],
                );
              },
            ),
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  void _open(TocEntry entry) {
    final nav = widget.nav;
    if (entry.locked && !entry.isSample) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(nav.w('locked'))));
      return;
    }
    if (entry.pdfPage == null) return;
    nav.openReader(
      context,
      widget.detail,
      pdfPage: entry.pdfPage,
      printedPage: entry.printedPage,
      sample: !widget.detail.owned && entry.isSample,
    );
  }
}

class BookReviewPage extends StatefulWidget {
  const BookReviewPage({required this.nav, required this.detail, super.key});

  final BooksNav nav;
  final BookDetail detail;

  @override
  State<BookReviewPage> createState() => _BookReviewPageState();
}

class _BookReviewPageState extends State<BookReviewPage> {
  int _stars = 5;
  final _tags = <String>{};
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final nav = widget.nav;
    setState(() => _busy = true);
    try {
      await nav.store.source.writeReview(
        widget.detail.id,
        stars: _stars,
        tags: _tags.toList(growable: false),
        text: _text.text.trim().isEmpty ? null : _text.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(bookWord('reviews', nav.bengali))));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    return Scaffold(
      appBar: AppBar(title: Text(nav.w('writeReview'))),
      body: ListView(
        padding: const EdgeInsets.all(BooksSpace.gutter),
        children: [
          Text(
            widget.detail.card.displayTitle(bengali),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (widget.detail.card.authors.isNotEmpty)
            Text(widget.detail.card.authors.first.displayName(bengali)),
          const SizedBox(height: BooksSpace.xl),
          Text(
            nav.w('buyBook').isEmpty
                ? ''
                : (bengali ? 'বইটি কেমন লাগল?' : 'How was the book?'),
          ),
          const SizedBox(height: BooksSpace.sm),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: bookNumber(i, bengali),
                  onPressed: () => setState(() => _stars = i),
                  constraints: const BoxConstraints(
                    minWidth: BooksSpace.target,
                    minHeight: BooksSpace.target,
                  ),
                  icon: Icon(
                    i <= _stars ? Icons.star : Icons.star_border,
                    color: booksGold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: BooksSpace.lg),
          Text(bengali ? 'কোন কথাগুলো ঠিক?' : 'What was right?'),
          const SizedBox(height: BooksSpace.sm),
          Wrap(
            spacing: BooksSpace.sm,
            runSpacing: BooksSpace.xs,
            children: [
              for (final tag in bookReviewTags)
                FilterChip(
                  label: Text(tag.$2),
                  selected: _tags.contains(tag.$1),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _tags.add(tag.$1);
                    } else {
                      _tags.remove(tag.$1);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: BooksSpace.lg),
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 8,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: nav.w('noteTab'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: BooksSpace.sm),
          FilledButton(
            onPressed: _busy ? null : _send,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: Text(bengali ? 'পাঠিয়ে দিন' : 'Send'),
          ),
        ],
      ),
    );
  }
}

class BookCheckoutPage extends StatefulWidget {
  const BookCheckoutPage({required this.nav, required this.detail, super.key});

  final BooksNav nav;
  final BookDetail detail;

  @override
  State<BookCheckoutPage> createState() => _BookCheckoutPageState();
}

class _BookCheckoutPageState extends State<BookCheckoutPage> {
  BookPrice? _price;
  String? _method;
  bool _busy = false;
  String? _error;

  BooksSource get _source => widget.nav.store.source;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final price = await _source.price(widget.detail.id);
      if (!mounted) return;
      setState(() {
        _price = price;
        _method = price.methods.contains('WALLET')
            ? 'WALLET'
            : price.methods.firstOrNull;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    }
  }

  Future<void> _pay() async {
    final nav = widget.nav;
    final method = _method;
    if (method == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final key =
        'book:${widget.detail.id}:${DateTime.now().microsecondsSinceEpoch}';
    try {
      final order = await _source.order(
        widget.detail.id,
        method: method,
        idempotencyKey: key,
      );
      if (order.status == 'PAID') {
        final fresh = await _source.book(widget.detail.id);
        if (!mounted) return;
        setState(() => _busy = false);
        await nav.push(BookPaidPage(nav: nav, detail: fresh));
        return;
      }
      final redirect = order.redirectUrl;
      final transaction = order.merchantTransactionId;
      if (redirect != null && redirect.isEmpty == false) {
        // The gateway page is opened by the app's own payment screen; here only the order matters.
      }
      if (transaction != null) {
        final status = await _source.verifyOrder(order.orderId, transaction);
        if (!mounted) return;
        if (status == 'PAID') {
          final fresh = await _source.book(widget.detail.id);
          if (!mounted) return;
          setState(() => _busy = false);
          await nav.push(BookPaidPage(nav: nav, detail: fresh));
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = nav.w('pleaseWait');
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.code == 'BOOK_SALES_CLOSED'
            ? nav.w('comingSoon')
            : error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final detail = widget.detail;
    final price = _price;
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: Text(nav.w('checkout'))),
      body: ListView(
        padding: const EdgeInsets.all(BooksSpace.gutter),
        children: [
          Row(
            children: [
              BookCover(
                url: detail.card.coverUrl,
                title: detail.card.displayTitle(bengali),
                mediaUrl: _source.mediaUrl,
                width: 72,
                height: 100,
              ),
              const SizedBox(width: BooksSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.card.displayTitle(bengali),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (detail.card.authors.isNotEmpty)
                      Text(detail.card.authors.first.displayName(bengali)),
                    if (detail.card.pageCount != null)
                      Text(
                        '${nav.w('ebookPages')}, ${bookNumber(detail.card.pageCount!, bengali)} ${nav.w('pages')}',
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: BooksSpace.xl),
          Text(
            nav.w('howToPay'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: BooksSpace.sm),
          if (price == null)
            const BooksLoading()
          else
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (value) => setState(() => _method = value),
              child: Column(
                children: [
                  for (final method in price.methods)
                    RadioListTile<String>(
                      value: method,
                      title: Text(
                        bookWord(
                          method == 'ONLINE' ? 'payOnline' : 'payWallet',
                          bengali,
                        ),
                      ),
                      subtitle: Text(
                        bookWord(
                          method == 'ONLINE'
                              ? 'payOnlineBody'
                              : 'walletBalance',
                          bengali,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: BooksSpace.lg),
          if (price != null) ...[
            _row(
              context,
              nav.w('bookPrice'),
              '৳ ${bookPrice(price.priceBdt, bengali)}',
            ),
            _row(context, nav.w('discount'), '৳ ${bengali ? '০' : '0'}'),
            const Divider(),
            _row(
              context,
              nav.w('total'),
              '৳ ${bookPrice(price.priceBdt, bengali)}',
              strong: true,
            ),
          ],
          const SizedBox(height: BooksSpace.md),
          Text(
            nav.w('payAfterOpen'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (error != null) ...[
            const SizedBox(height: BooksSpace.md),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(BooksSpace.gutter),
          child: FilledButton(
            onPressed: _busy || price == null || _method == null ? null : _pay,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    price == null
                        ? nav.w('checkout')
                        : '৳ ${bookPrice(price.priceBdt, bengali)} ${nav.w('payAmount')}',
                  ),
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool strong = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value,
          style: strong ? Theme.of(context).textTheme.titleMedium : null,
        ),
      ],
    ),
  );
}

class BookPaidPage extends StatelessWidget {
  const BookPaidPage({required this.nav, required this.detail, super.key});

  final BooksNav nav;
  final BookDetail detail;

  @override
  Widget build(BuildContext context) {
    final bengali = nav.bengali;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.all(BooksSpace.gutter),
        children: [
          const SizedBox(height: BooksSpace.xl),
          Icon(
            Icons.check_circle,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: BooksSpace.lg),
          Text(
            nav.w('paidTitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: BooksSpace.sm),
          Text(nav.w('paidBody'), textAlign: TextAlign.center),
          const SizedBox(height: BooksSpace.xl),
          FilledButton(
            onPressed: () => nav.openReader(context, detail),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: Text(nav.w('readNow')),
          ),
          const SizedBox(height: BooksSpace.sm),
          OutlinedButton(
            onPressed: () => _download(context),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: Text(nav.w('paidDownload')),
          ),
          const SizedBox(height: BooksSpace.sm),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              nav.tab.value = 2;
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(BooksSpace.mainButton),
            ),
            child: Text(nav.w('paidSeeMine')),
          ),
          if (bengali) const SizedBox(height: BooksSpace.md),
        ],
      ),
    );
  }

  Future<void> _download(BuildContext context) async {
    final store = nav.store;
    try {
      final licence = await store.source.licence(
        detail.id,
        await booksInstallationId(),
      );
      await store.download(
        detail.id,
        licence,
        title: detail.card.displayTitle(nav.bengali),
      );
      await store.rememberTitle(
        detail.id,
        detail.card.displayTitle(nav.bengali),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(bookWord('downloading', nav.bengali))),
      );
    } on ApiException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class BookEmergencyPage extends StatelessWidget {
  const BookEmergencyPage({
    required this.nav,
    required this.detail,
    this.toc,
    super.key,
  });

  final BooksNav nav;
  final BookDetail detail;
  final BookToc? toc;

  @override
  Widget build(BuildContext context) {
    final bengali = nav.bengali;
    final rows =
        toc?.entries.where((e) => e.isEmergency).toList(growable: false) ??
        const <TocEntry>[];
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(nav.w('emergency'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: BooksSpace.xl),
        children: [
          Padding(
            padding: const EdgeInsets.all(BooksSpace.gutter),
            child: Text(
              toc?.firstEmergency?.chapterLabel == null
                  ? nav.w('emergency')
                  : '${nav.w('emergencyFrom')} ${toc!.firstEmergency!.chapterLabel}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // S20: every row is one emergency entry of this book, never a list written in the app.
          for (final row in rows)
            ListTile(
              title: Text(row.title),
              trailing: row.printedPage == null
                  ? null
                  : Text(
                      bengali
                          ? (row.printedPageBn ?? bnDigits(row.printedPage!))
                          : '${row.printedPage}',
                    ),
              onTap: () => nav.openReader(
                context,
                detail,
                pdfPage: row.pdfPage,
                printedPage: row.printedPage,
                sample: !detail.owned && row.isSample,
              ),
            ),
          const SizedBox(height: BooksSpace.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
            child: Text(nav.w('emergencyTail')),
          ),
          const SizedBox(height: BooksSpace.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
            child: FilledButton.icon(
              onPressed: nav.onSeeDoctor,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(BooksSpace.mainButton),
              ),
              icon: const Icon(Icons.medical_services_outlined),
              label: Text(nav.w('emergencyCall')),
            ),
          ),
        ],
      ),
    );
  }
}

/// The number of a chapter for the badge: the "অধ্যায় 3" label's number when it has one, else its place.
int chapterNumberOf(TocEntry chapter, int index) {
  final match = RegExp(r'[0-9০-৯]+').firstMatch(chapter.chapterLabel ?? '');
  if (match != null) {
    final digits = match.group(0)!.split('').map((c) {
      final bn = '০১২৩৪৫৬৭৮৯'.indexOf(c);
      return bn >= 0 ? '$bn' : c;
    }).join();
    final value = int.tryParse(digits);
    if (value != null) return value;
  }
  return index + 1;
}

/// A round number in front of a chapter — the number stays on one line, whatever the screen width.
class _ChapterBadge extends StatelessWidget {
  const _ChapterBadge({required this.number, required this.bengali});

  final int number;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 18,
      backgroundColor: scheme.primaryContainer,
      child: Text(
        bookNumber(number, bengali),
        maxLines: 1,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
