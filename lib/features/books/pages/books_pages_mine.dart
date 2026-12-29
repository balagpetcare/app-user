/// My books (S21) and downloads (S22). Empty (S24) and offline (S23) are drawn here too.
library;

import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart';
import '../books_words.dart';
import '../models/books_models.dart';
import '../state/books_store.dart';
import '../widgets/books_ui.dart';
import 'books_nav.dart';

class BooksMyBooksPage extends StatefulWidget {
  const BooksMyBooksPage({required this.nav, super.key});

  final BooksNav nav;

  @override
  State<BooksMyBooksPage> createState() => _BooksMyBooksPageState();
}

class _BooksMyBooksPageState extends State<BooksMyBooksPage> {
  List<MyBook>? _books;
  bool _error = false;
  bool _signedOut = false;
  int _filter = 0;

  BooksStore get _store => widget.nav.store;

  @override
  void initState() {
    super.initState();
    _load();
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (_store.userId == null) {
      setState(() {
        _signedOut = true;
        _books = const [];
      });
      return;
    }
    setState(() => _error = false);
    try {
      final rows = await _store.loadMine(force: true);
      if (!mounted) return;
      setState(() {
        _books = rows.where((b) => b.stillReadable).toList(growable: false);
        _signedOut = false;
      });
    } on ApiException {
      if (!mounted) return;
      // Q2: with no network, "My books" still lists everything saved on the phone.
      final offline = _store.offlineBooks
          .map(
            (b) => MyBook(
              id: b.bookId,
              title: b.title.isEmpty ? b.bookId : b.title,
              stillReadable: true,
              progress: _store.progressOf(b.bookId),
            ),
          )
          .toList(growable: false);
      setState(() {
        _books = offline;
        _error = offline.isEmpty;
        _signedOut = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final books = _books;
    if (_error) {
      return BooksMessageView(
        icon: Icons.cloud_off_outlined,
        title: nav.w('loadError'),
        actionLabel: nav.w('tryAgain'),
        onAction: _load,
      );
    }
    if (books == null) return const BooksLoading();
    if (_signedOut) {
      return BooksMessageView(
        icon: Icons.lock_outline,
        title: nav.w('signInNeeded'),
        body: nav.w('emptyMineBody'),
        actionLabel: nav.w('signInNeeded'),
        onAction: nav.onSignIn,
      );
    }
    final visible = switch (_filter) {
      1 => books.where((b) => b.progress != null).toList(growable: false),
      2 => books.where((b) => b.favorite).toList(growable: false),
      _ => books,
    };
    if (books.isEmpty) {
      return BooksMessageView(
        icon: Icons.collections_bookmark_outlined,
        title: nav.w('emptyMine'),
        body: nav.w('emptyMineBody'),
        actionLabel: nav.w('seeFreeBooks'),
        onAction: () async {
          await nav.openList(access: 'FREE', title: nav.w('freeBooks'));
        },
      );
    }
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
            child: Text(
              nav.w('myBooks'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
            child: Wrap(
              spacing: BooksSpace.sm,
              children: [
                for (final option in [
                  (0, nav.w('allBooksTab')),
                  (1, nav.w('reading')),
                  (2, nav.w('favourite')),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: _filter == option.$1,
                    onSelected: (_) => setState(() => _filter = option.$1),
                  ),
              ],
            ),
          ),
          for (final book in visible) _row(context, book),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, MyBook book) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final downloaded = _store.isDownloaded(book.id);
    final percent = bookPercent(book.progress, book.pageCount);
    final label = book.progress == null
        ? nav.w('started')
        : (percent >= 0.45 && percent < 0.95
              ? nav.w('halfRead')
              : bookPageOf(
                  book.progress!.printedPage,
                  book.pageCount,
                  bengali,
                ));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
      child: BookListTile(
        title: book.displayTitle(bengali),
        author: book.author,
        coverUrl: book.coverUrl,
        access: book.access,
        priceBdt: book.priceBdt,
        progress: book.progress == null ? null : percent,
        progressLabel: label,
        badge: downloaded ? nav.w('onPhone') : null,
        mediaUrl: _store.source.mediaUrl,
        bengali: bengali,
        onTap: () => nav.openBook(book.id),
        trailing: downloaded
            ? Icon(
                Icons.download_done,
                color: Theme.of(context).colorScheme.primary,
              )
            : booksIconButton(
                icon: Icons.download_outlined,
                label: nav.w('download'),
                onPressed: () => _download(book),
              ),
      ),
    );
  }

  Future<void> _download(MyBook book) async {
    final nav = widget.nav;
    try {
      final licence = await _store.source.licence(
        book.id,
        await booksInstallationId(),
      );
      if (!licence.downloadAllowed) {
        _say(nav.w('comingSoon'));
        return;
      }
      // F5: a newer version is offered, not swapped in silently; the old copy keeps working.
      final existing = _store.offlineBook(book.id);
      if (existing != null &&
          existing.pdfBytes > 0 &&
          existing.version != licence.version) {
        if (!mounted) return;
        final go = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(nav.w('newVersion')),
            content: Text(nav.w('newVersionBody')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(nav.w('stayHere')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(nav.w('update')),
              ),
            ],
          ),
        );
        if (go != true) return;
      }
      await _store.download(
        book.id,
        licence,
        title: book.displayTitle(nav.bengali),
      );
      await _store.rememberTitle(book.id, book.displayTitle(nav.bengali));
      nav.tab.value = 3;
    } on ApiException catch (error) {
      _say(error.message);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class BooksDownloadsPage extends StatefulWidget {
  const BooksDownloadsPage({required this.nav, super.key});

  final BooksNav nav;

  @override
  State<BooksDownloadsPage> createState() => _BooksDownloadsPageState();
}

class _BooksDownloadsPageState extends State<BooksDownloadsPage> {
  BooksStore get _store => widget.nav.store;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final jobs = _store.jobs.values.toList(growable: false);
    final books = _store.offlineBooks;
    return ListView(
      padding: const EdgeInsets.only(bottom: BooksSpace.xl),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            BooksSpace.gutter,
            BooksSpace.md,
            BooksSpace.gutter,
            BooksSpace.sm,
          ),
          child: Text(
            nav.w('downloads'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: BooksSpace.gutter),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.sd_storage_outlined),
                title: Text(nav.w('spaceOnPhone')),
                subtitle: Text(
                  '${bookSize(_store.usedBytes / (1024 * 1024), bengali)} ${nav.w('spaceUsed')}',
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.wifi),
                title: Text(nav.w('wifiOnly')),
                subtitle: Text(nav.w('wifiOnlyBody')),
                value: _store.wifiOnly,
                onChanged: (value) => _store.setWifiOnly(value),
              ),
            ],
          ),
        ),
        if (jobs.isNotEmpty) BooksSectionHeader(title: nav.w('downloading')),
        for (final job in jobs) _job(context, job),
        if (books.isNotEmpty) BooksSectionHeader(title: nav.w('onPhone')),
        for (final book in books)
          ListTile(
            leading: const Icon(Icons.download_done_outlined),
            title: Text(book.title.isEmpty ? book.bookId : book.title),
            subtitle: Text(bookSize(book.bytes / (1024 * 1024), bengali)),
            trailing: booksIconButton(
              icon: Icons.delete_outline,
              label: nav.w('delete'),
              onPressed: () => _store.removeDownload(book.bookId),
            ),
            onTap: () => nav.openLocalBook(context, book),
          ),
        if (jobs.isEmpty && books.isEmpty)
          BooksMessageView(
            icon: Icons.download_outlined,
            title: nav.w('download'),
            body: nav.w('offlineBody'),
          ),
      ],
    );
  }

  Widget _job(BuildContext context, DownloadJob job) {
    final nav = widget.nav;
    final bengali = nav.bengali;
    final status = switch (job.status) {
      DownloadStatus.ready => nav.w('downloadDone'),
      DownloadStatus.failed => job.error ?? nav.w('downloadFailed'),
      DownloadStatus.paused => job.error ?? nav.w('downloadPaused'),
      _ =>
        bengali
            ? '${bnDigits((job.progress * 100).round())}% ${nav.w('downloading')}'
            : '${(job.progress * 100).round()}% ${nav.w('downloading')}',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: BooksSpace.gutter,
        vertical: BooksSpace.xs,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(BooksSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job.title.isEmpty ? job.bookId : job.title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: BooksSpace.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: job.status == DownloadStatus.ready ? 1 : job.progress,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: BooksSpace.xs),
              Text(status, style: Theme.of(context).textTheme.bodySmall),
              if (job.status == DownloadStatus.failed ||
                  job.status == DownloadStatus.paused)
                Row(
                  children: [
                    TextButton(
                      onPressed: () => _retry(job),
                      child: Text(nav.w('resume')),
                    ),
                    TextButton(
                      onPressed: () => nav.store.removeDownload(job.bookId),
                      child: Text(nav.w('cancel')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _retry(DownloadJob job) async {
    try {
      final licence = await _store.source.licence(
        job.bookId,
        await booksInstallationId(),
      );
      await _store.download(
        job.bookId,
        licence,
        part: job.part,
        title: job.title,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}
