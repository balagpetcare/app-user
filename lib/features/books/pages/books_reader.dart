/// The reader (S14, S15, S16): real pages from the encrypted package, easy reading from the
/// approved text, contents, bookmarks, notes, search, night, and the place that follows the reader
/// to the next phone. Nothing is shared, printed or exported (E8).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../auth/auth_api.dart';
import '../books_words.dart';
import '../data/books_api.dart';
import '../data/books_package.dart';
import '../models/books_models.dart';
import '../state/books_store.dart';
import '../widgets/books_download.dart';
import '../widgets/books_ui.dart';
import 'books_nav.dart';

/// The window flags the reader needs (E2 keep awake, E8 no screenshots). Missing on tests and on
/// any platform without the channel, where the call is simply dropped.
const _screenChannel = MethodChannel('pranidoctor/books_screen');

Future<void> _screenFlag(String method, bool on) async {
  try {
    await _screenChannel.invokeMethod<void>(method, on);
  } on MissingPluginException {
    // Nothing to protect on this platform.
  } on PlatformException {
    // The window went away; the reader is closing anyway.
  }
}

/// One page of the approved text, as the text package stores it.
class BookTextPage {
  const BookTextPage({required this.page, required this.text});

  final int page;
  final String text;
}

List<BookTextPage> _parseTextPackage(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes));
  final pages = decoded is Map<String, dynamic> ? decoded['pages'] : null;
  if (pages is! List) return const [];
  return [
    for (final row in pages.whereType<Map<String, dynamic>>())
      if (intOrNull(row['page']) != null)
        BookTextPage(page: intOrNull(row['page'])!, text: strOf(row['text'])),
  ];
}

class BooksReaderPage extends StatefulWidget {
  const BooksReaderPage({
    required this.nav,
    required this.detail,
    this.startPage,
    this.startPrintedPage,
    this.sample = false,
    super.key,
  });

  final BooksNav nav;
  final BookDetail detail;
  final int? startPage;
  final int? startPrintedPage;
  final bool sample;

  @override
  State<BooksReaderPage> createState() => _BooksReaderPageState();
}

class _BooksReaderPageState extends State<BooksReaderPage>
    with WidgetsBindingObserver {
  final _controller = PdfViewerController();

  BooksStore get _store => widget.nav.store;
  BooksSource get _source => widget.nav.store.source;
  bool get _bengali => widget.nav.bengali;
  String _w(String key) => bookWord(key, _bengali);

  PdfDocumentRef? _docRef;
  String? _buyerMarkText;
  BooksPackage? _package;
  BookToc? _toc;
  List<BookTextPage>? _textPages;

  bool _loading = true;
  String? _error;
  bool _openedOffline = false;

  int _page = 1;
  int? _pageCount;
  bool _bars = true;
  late bool _night;
  bool _easy = false;
  bool _sampleEndShown = false;
  Timer? _saveTimer;

  bool get _paid => widget.detail.card.access == 'PAID';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _night = _store.readerNight;
    _store.addListener(_onStoreChanged);
    _page = widget.startPage ?? widget.detail.progress?.pdfPage ?? 1;
    if (!widget.sample) unawaited(_screenFlag('keepAwake', true));
    _open();
  }

  // Q10: the easy-reading size and background sheets write to the store; the page redraws at once.
  void _onStoreChanged() {
    if (mounted && _easy) setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _saveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_saveNow());
    unawaited(_screenFlag('keepAwake', false));
    unawaited(_screenFlag('secure', false));
    unawaited(_package?.close() ?? Future<void>.value());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_saveNow());
    } else if (state == AppLifecycleState.resumed) {
      // Q5: the Wi-Fi-only switch is re-checked when the app comes back.
      unawaited(_store.onResume());
      // Q2: a book opened from the phone is re-checked with the server; if the right was taken back
      // the book closes, quietly, and the store forgets the key.
      unawaited(_revalidate());
    }
  }

  Future<void> _revalidate() async {
    if (!_openedOffline || widget.sample) return;
    try {
      await _source.licence(widget.detail.id, await booksInstallationId());
    } on ApiException catch (error) {
      if ((error.statusCode == 403 || error.statusCode == 404) && mounted) {
        await _store.forgetBookKey(widget.detail.id);
        if (mounted) Navigator.of(context).maybePop();
      }
    }
  }

  Future<void> _open() async {
    final detail = widget.detail;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.sample) {
        final bytes = await _source.sample(detail.id);
        _docRef = PdfDocumentRefData(bytes, sourceName: 'sample-${detail.id}');
      } else {
        // Q2: a downloaded book opens from the file and key already on the phone, with no network call.
        final openedOffline = await _openOffline(detail.id);
        if (!openedOffline) {
          if (!detail.owned)
            throw const ApiException('This book is not in your account.');
          final licence = await _source.licence(
            detail.id,
            await booksInstallationId(),
          );
          _buyerMarkText = licence.buyerMarkText;
          final file = await _store.ensurePackage(detail.id, licence);
          final key = await _store.packageKey(detail.id);
          if (key == null)
            throw const BooksPackageError('The book key is missing.');
          final package = await BooksPackage.open(file, key);
          _package = package;
          _docRef = PdfDocumentRefCustom(
            fileSize: package.fileSize,
            read: package.read,
            sourceName: 'book-${detail.id}',
            onDispose: () => unawaited(package.close()),
          );
          if (licence.screenshotBlock || _paid) {
            await _screenFlag('secure', true);
          }
          if (licence.textPackagePath != null || licence.manifestText != null) {
            unawaited(_loadText(detail.id, licence));
          }
        }
      }
      try {
        _toc = await _source.toc(detail.id);
      } on ApiException {
        _toc = null;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on BooksPackageError catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  /// Q2: open the copy on the phone (PDF and, if present, the approved text) without asking the server.
  Future<bool> _openOffline(String bookId) async {
    if (!await _store.canOpenOffline(bookId)) return false;
    final version = _store.offlineVersion(bookId)!;
    final key = await _store.packageKey(bookId);
    if (key == null) return false;
    final pdfFile = await _store.packageFile(bookId, version, 'pdf');
    BooksPackage? opened;
    try {
      opened = await BooksPackage.open(pdfFile, key);
    } catch (_) {
      // The copy on the phone is damaged or was written by an older, broken download. Throw it
      // away and let the book open from the server instead, so it is never stuck shut.
      await _store.removeDownload(bookId);
      return false;
    }
    final package = opened!;
    _package = package;
    _docRef = PdfDocumentRefCustom(
      fileSize: package.fileSize,
      read: package.read,
      sourceName: 'book-$bookId',
      onDispose: () => unawaited(package.close()),
    );
    if (_paid) await _screenFlag('secure', true);
    _buyerMarkText = await _store.buyerMarkOf(bookId);
    final textFile = await _store.packageFile(bookId, version, 'text');
    if (await textFile.exists()) {
      try {
        final textPath = textFile.path;
        final pages = _parseTextPackage(
          await Isolate.run(() => readWholePackage(File(textPath), key)),
        );
        if (pages.isNotEmpty) _textPages = pages;
      } catch (_) {
        // A damaged text copy never stops the real pages from opening.
      }
    }
    _openedOffline = true;
    return true;
  }

  /// E3 and E5 both stand on the approved text, which arrives as its own package.
  Future<void> _loadText(String bookId, BookLicence licence) async {
    try {
      final file = await _store.ensurePackage(bookId, licence, part: 'text');
      final key = await _store.packageKey(bookId);
      if (key == null) return;
      final textPath = file.path;
      final bytes = await Isolate.run(
        () => readWholePackage(File(textPath), key),
      );
      final pages = _parseTextPackage(bytes);
      if (!mounted || pages.isEmpty) return;
      setState(() => _textPages = pages);
    } catch (_) {
      // No approved text on this phone: the reader still shows the real pages.
    }
  }

  int? _printedOf(int pdfPage) {
    final toc = _toc;
    if (toc == null) return null;
    TocEntry? best;
    for (final entry in toc.entries) {
      final page = entry.pdfPage;
      final printed = entry.printedPage;
      if (page == null || printed == null || page > pdfPage) continue;
      if (best == null || (best.pdfPage ?? 0) <= page) best = entry;
    }
    if (best == null) return null;
    // Q8: the printed number advances one per PDF page from the chapter start, so it is worked out
    // for every page, not just the first page of the last chapter.
    return (best.printedPage ?? 0) + (pdfPage - (best.pdfPage ?? pdfPage));
  }

  int get _totalPages => _pageCount ?? widget.detail.card.pageCount ?? 0;

  // Q9: the S19 note colours, matched to what the notes list draws.
  Color _noteColour(String? name) => switch (name) {
    'green' => const Color(0xFF9BD89B),
    'blue' => const Color(0xFF9CC6F0),
    'pink' => const Color(0xFFF0A8C0),
    _ => const Color(0xFFF2DE7A),
  };

  String _pageLabel(int page) {
    final printed = _printedOf(page);
    final total = _totalPages;
    final printedTotal = _printedOf(total > 0 ? total : page);
    if (printed == null || printedTotal == null) {
      // Q8: no printed number is known, so say plainly that this is the PDF page.
      return '${_w('pdfPage')} ${_bengali ? bnDigits(page) : page}';
    }
    return bookPageOf(printed, printedTotal, _bengali);
  }

  void _onPageChanged(int? page) {
    if (page == null || page == _page) return;
    setState(() => _page = page);
    _maybeSampleEnd();
    _scheduleSave();
  }

  void _scheduleSave() {
    if (widget.sample) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 700),
      () => unawaited(_saveNow()),
    );
  }

  Future<void> _saveNow() async {
    if (widget.sample || !mounted) return;
    final page = _page;
    final total = _totalPages;
    if (page <= 0) return;
    try {
      await _store.saveProgress(
        widget.detail.id,
        pdfPage: page,
        printedPage: _printedOf(page),
        percent: total > 0 ? (page / total) * 100 : null,
      );
    } on ApiException {
      // The store keeps the place on the phone; the queue sends it later.
    }
  }

  /// E7: the second phone asks, it does not move the place silently.
  Future<void> _askOtherPhone(int serverPage) async {
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_w('otherPhoneFurther')),
        content: Text('${_w('useOtherPlace')}\n${_pageLabel(serverPage)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_w('stayHere')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_w('goToOther')),
          ),
        ],
      ),
    );
    if (go == true && _controller.isReady) {
      await _controller.goToPage(pageNumber: serverPage);
    }
  }

  Future<void> _pullSync() async {
    if (widget.sample || !widget.detail.owned) return;
    final before = _store.progressOf(widget.detail.id)?.pdfPage;
    final state = await _store.pullSync(widget.detail.id);
    final server = state == null
        ? null
        : intOrNull(state.progress.firstOrNull?['pdfPage']);
    if (server == null) return;
    final local = before ?? _page;
    if (server > local + 1) {
      unawaited(_askOtherPhone(server));
    } else if (state != null && state.pageCountChanged && mounted) {
      setState(() {});
    }
  }

  void _toggleBars() => setState(() => _bars = !_bars);

  /// Day or night, kept for every book the customer opens after this one.
  void _toggleNight() {
    setState(() => _night = !_night);
    unawaited(_store.setReaderNight(_night));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = _night ? Colors.black : scheme.surfaceContainerHighest;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _body(context)),
            if (_bars) _topBar(context),
            if (_bars) _bottomBar(context),
            if (_sampleEndShown) _sampleEnd(context),
            if (_buyerMarkText != null)
              Positioned(
                right: 12,
                bottom: 72,
                child: IgnorePointer(
                  child: Text(
                    _buyerMarkText!,
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: 0.18),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) {
      return BooksMessageView(
        icon: Icons.lock_outline,
        title: _w('loadError'),
        body: _error,
        actionLabel: _w('tryAgain'),
        onAction: _open,
      );
    }
    if (_loading || _docRef == null) {
      // Opening a book the phone does not hold yet fetches the package first. That can take a
      // while on a slow line, so the wait shows how far it has come instead of a bare spinner.
      return ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final phase = bookDownloadPhase(_store, widget.detail.id);
          final percent = bookDownloadPercent(_store, widget.detail.id);
          final job = _store.jobOf(widget.detail.id);
          final fetching =
              phase == BookDownloadPhase.running ||
              phase == BookDownloadPhase.paused;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (fetching)
                  BookDownloadRing(
                    phase: phase,
                    percent: percent,
                    bengali: _bengali,
                    onTap: () {},
                    size: 64,
                  )
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: BooksSpace.md),
                Text(fetching ? _w('downloading') : _w('pleaseWait')),
                if (fetching && job != null) ...[
                  const SizedBox(height: BooksSpace.xs),
                  Text(
                    bookDownloadSizes(job, _bengali),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          );
        },
      );
    }
    if (_easy && _textPages != null) return _easyBody(context);
    return GestureDetector(
      onTap: _toggleBars,
      child: PdfViewer(
        _docRef!,
        controller: _controller,
        initialPageNumber: _page,
        params: PdfViewerParams(
          backgroundColor: _night
              ? Colors.black
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          darkMode: _night
              ? const PdfDarkModeSettings(excludeImages: false)
              : null,
          panEnabled: true,
          scaleEnabled: true,
          // Q6: one page per screen, each page fitted to the screen, turned by a left or right swipe,
          // and still free to pinch-zoom and pan while reading.
          layoutStrategy: const SequentialPagesLayout(
            scrollDirection: Axis.horizontal,
            fitMode: PdfFitMode.fit,
          ),
          paging: const PdfPaging(),
          textSelectionParams: PdfTextSelectionParams(
            enabled: !_paid && !_night,
          ),
          onPageChanged: _onPageChanged,
          onDocumentLoadFinished: (documentRef, loaded) {
            if (!loaded || !_controller.isReady) return;
            setState(() {
              _pageCount = _controller.pageCount;
              _page = _controller.pageNumber ?? _page;
            });
            unawaited(_pullSync());
            _maybeSampleEnd();
          },
        ),
      ),
    );
  }

  void _maybeSampleEnd() {
    if (!widget.sample) return;
    final total = _totalPages;
    if (total > 0 && _page >= total && !_sampleEndShown) {
      setState(() => _sampleEndShown = true);
    }
  }

  Widget _topBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Material(
        color: scheme.surface.withValues(alpha: 0.94),
        child: Row(
          children: [
            booksIconButton(
              icon: Icons.arrow_back,
              label: _w('home'),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(
                widget.detail.card.displayTitle(_bengali),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            booksIconButton(
              icon: _night
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              label: _w(_night ? 'day' : 'night'),
              onPressed: _toggleNight,
            ),
            booksIconButton(
              icon: Icons.search,
              label: _w('searchInBook'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BookSearchInPage(
                    details: BookSearchInput(
                      words: _textPages,
                      toc: _toc,
                      bengali: _bengali,
                      onOpen: _goTo,
                    ),
                  ),
                ),
              ),
            ),
            booksIconButton(
              icon: Icons.menu,
              label: _w('contents'),
              onPressed: _openSheet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = _totalPages;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Material(
        color: scheme.surface.withValues(alpha: 0.94),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BooksSpace.md,
            vertical: BooksSpace.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Slider(
                  value: total <= 0
                      ? 0
                      : _page.toDouble().clamp(1, total.toDouble()),
                  min: 1,
                  max: total <= 1 ? 2 : total.toDouble(),
                  divisions: total <= 1 ? null : total - 1,
                  label: _pageLabel(_page),
                  onChanged: total <= 0
                      ? null
                      : (value) => setState(() => _page = value.round()),
                  onChangeEnd: (value) {
                    if (_controller.isReady) {
                      unawaited(
                        _controller.goToPage(pageNumber: value.round()),
                      );
                    }
                    _scheduleSave();
                  },
                ),
              ),
              const SizedBox(width: BooksSpace.sm),
              Text(
                _pageLabel(_page),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sampleEnd(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: Card(
            margin: const EdgeInsets.all(BooksSpace.xl),
            child: Padding(
              padding: const EdgeInsets.all(BooksSpace.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_stories_outlined,
                    size: 40,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: BooksSpace.md),
                  Text(
                    _w('sampleEnd'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: BooksSpace.xs),
                  Text(_w('sampleEndBody'), textAlign: TextAlign.center),
                  const SizedBox(height: BooksSpace.lg),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).maybePop();
                      widget.nav.openBook(widget.detail.id);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(BooksSpace.mainButton),
                    ),
                    child: Text(
                      widget.detail.card.isFree
                          ? _w('takeBook')
                          : _w('readNow'),
                    ),
                  ),
                  const SizedBox(height: BooksSpace.sm),
                  TextButton(
                    onPressed: () => setState(() => _sampleEndShown = false),
                    child: Text(_w('stayHere')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _goTo(int pdfPage) async {
    if (_controller.isReady) {
      await _controller.goToPage(pageNumber: pdfPage);
      setState(() => _page = pdfPage);
      _scheduleSave();
    }
    if (_easy) {
      final index = _textIndexFor(pdfPage);
      if (index != null) setState(() => _textIndex = index);
    }
    _maybeSampleEnd();
  }

  int? _textIndexFor(int pdfPage) {
    final pages = _textPages;
    if (pages == null) return null;
    for (var i = 0; i < pages.length; i++) {
      if (pages[i].page >= pdfPage) return i;
    }
    return pages.isEmpty ? null : pages.length - 1;
  }

  int _textIndex = 0;
  final _easyScroll = ScrollController();

  Widget _easyBody(BuildContext context) {
    final pages = _textPages!;
    final store = _store;
    final background = switch (store.readerBackground) {
      'sepia' => const Color(0xFFF6EFE3),
      'dark' => const Color(0xFF141414),
      _ => Colors.white,
    };
    final dark = store.readerBackground == 'dark';
    final colour = dark ? const Color(0xFFEDE7DD) : const Color(0xFF1C1B18);
    final size = store.readerSize;
    final page = pages[_textIndex.clamp(0, pages.length - 1)];
    return ColoredBox(
      color: background,
      child: GestureDetector(
        onTap: _toggleBars,
        child: ListView(
          controller: _easyScroll,
          padding: const EdgeInsets.fromLTRB(
            BooksSpace.lg,
            72,
            BooksSpace.lg,
            96,
          ),
          children: [
            Text(
              page.text,
              style: TextStyle(
                fontSize: size,
                height: 1.7,
                color: colour,
                fontFamily: 'NotoSansBengali',
              ),
            ),
            const SizedBox(height: BooksSpace.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _textIndex == 0
                      ? null
                      : () => setState(() => _textIndex -= 1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chevron_left),
                      Text(_w('previousPage')),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _textIndex >= pages.length - 1
                      ? null
                      : () => setState(() => _textIndex += 1),
                  child: Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEasySettings() async {
    final store = _store;
    var size = store.readerSize;
    var background = store.readerBackground;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              BooksSpace.gutter,
              0,
              BooksSpace.gutter,
              BooksSpace.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _w('easyReading'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: BooksSpace.sm),
                Text('${_w('textSize')} ${bookNumber(size.round(), _bengali)}'),
                Slider(
                  value: size,
                  min: 15,
                  max: 28,
                  divisions: 13,
                  label: bookNumber(size.round(), _bengali),
                  onChanged: (value) {
                    setSheet(() => size = value);
                    // Q10: the page changes size as the slider moves, not when it is released.
                    unawaited(store.setReaderSize(value));
                  },
                  onChangeEnd: (value) => unawaited(store.setReaderSize(value)),
                ),
                const SizedBox(height: BooksSpace.sm),
                Text(_w('noteColour')),
                const SizedBox(height: BooksSpace.xs),
                Wrap(
                  spacing: BooksSpace.sm,
                  children: [
                    for (final option in const ['white', 'sepia', 'dark'])
                      ChoiceChip(
                        label: Text(_w(option)),
                        selected: background == option,
                        onSelected: (_) {
                          setSheet(() => background = option);
                          unawaited(store.setReaderBackground(option));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: BooksSpace.md),
                // E3: a Bengali serif with an open licence is not on this phone, so the letter
                // style choice is limited to the one font that ships with the app.
                Text(_w('plainFont')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scroll) => DefaultTabController(
          length: 3,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(text: _w('contents')),
                  Tab(text: _w('bookmark')),
                  Tab(text: _w('note')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _contentsTab(context, scroll),
                    _bookmarksTab(context, scroll),
                    _notesTab(context, scroll),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contentsTab(BuildContext context, ScrollController scroll) {
    final store = _store;
    final entries = _toc?.entries ?? const <TocEntry>[];
    return ListView(
      controller: scroll,
      children: [
        if (_textPages != null)
          ListTile(
            leading: const Icon(Icons.text_fields),
            title: Text(_w('easyReading')),
            trailing: Switch(
              value: _easy,
              onChanged: (on) {
                Navigator.pop(context);
                setState(() {
                  _easy = on;
                  _textIndex = _textIndexFor(_page) ?? 0;
                });
              },
            ),
          ),
        if (_textPages != null)
          ListTile(
            leading: const Icon(Icons.format_size),
            title: Text(_w('textSize')),
            onTap: () {
              Navigator.pop(context);
              unawaited(_openEasySettings());
            },
          ),
        ListTile(
          leading: const Icon(Icons.search),
          title: Text(_w('goToPage')),
          onTap: () {
            Navigator.pop(context);
            unawaited(_askPage());
          },
        ),
        const Divider(height: 1),
        if (entries.isEmpty)
          ListTile(title: Text(_w('noContents')))
        else
          for (final entry in entries)
            ListTile(
              dense: entry.parentId != null,
              contentPadding: EdgeInsets.only(
                left: entry.parentId == null
                    ? BooksSpace.gutter
                    : BooksSpace.gutter + 24,
                right: BooksSpace.gutter,
              ),
              title: Text(entry.title),
              trailing: entry.printedPage == null
                  ? (entry.locked
                        ? const Icon(Icons.lock_outline, size: 18)
                        : null)
                  : Text(
                      _bengali
                          ? (entry.printedPageBn ??
                                bnDigits(entry.printedPage!))
                          : '${entry.printedPage}',
                    ),
              onTap: entry.pdfPage == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      unawaited(_goTo(entry.pdfPage!));
                    },
            ),
        if (store.pageChanged(widget.detail.id))
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(_w('pageChanged')),
          ),
      ],
    );
  }

  Widget _bookmarksTab(BuildContext context, ScrollController scroll) {
    final rows = _store.bookmarksOf(widget.detail.id);
    final here = rows.any((row) => intOrNull(row['pdfPage']) == _page);
    return ListView(
      controller: scroll,
      children: [
        ListTile(
          leading: Icon(here ? Icons.bookmark : Icons.bookmark_border),
          title: Text(_w(here ? 'removeBookmark' : 'addBookmark')),
          onTap: () async {
            Navigator.pop(context);
            if (here) {
              await _store.removeBookmark(widget.detail.id, _page);
            } else {
              await _store.addBookmark(
                widget.detail.id,
                pdfPage: _page,
                printedPage: _printedOf(_page),
                label: _pageLabel(_page),
              );
            }
            if (mounted) setState(() {});
          },
        ),
        const Divider(height: 1),
        if (rows.isEmpty)
          ListTile(title: Text(_w('noBookmarks')))
        else
          for (final row in rows)
            ListTile(
              leading: const Icon(Icons.bookmark_outline),
              title: Text(
                strOrNull(row['label']) ??
                    _pageLabel(intOrNull(row['pdfPage']) ?? 1),
              ),
              onTap: () {
                final page = intOrNull(row['pdfPage']);
                Navigator.pop(context);
                if (page != null) unawaited(_goTo(page));
              },
            ),
      ],
    );
  }

  Widget _notesTab(BuildContext context, ScrollController scroll) {
    final rows = _store.notesOf(widget.detail.id);
    return ListView(
      controller: scroll,
      children: [
        ListTile(
          leading: const Icon(Icons.note_add_outlined),
          title: Text(_w('myNotes')),
          subtitle: Text(_w('noteHint')),
          onTap: () {
            Navigator.pop(context);
            unawaited(_addNote());
          },
        ),
        const Divider(height: 1),
        if (rows.isEmpty)
          ListTile(title: Text(_w('noNotes')))
        else
          for (final row in rows)
            ListTile(
              leading: CircleAvatar(
                radius: 8,
                backgroundColor: _noteColour(strOrNull(row['colour'])),
              ),
              title: Text(
                strOf(row['text']),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(_pageLabel(intOrNull(row['pdfPage']) ?? 1)),
              trailing: booksIconButton(
                icon: Icons.delete_outline,
                label: _w('noteDelete'),
                onPressed: () async {
                  await _store.deleteNote(widget.detail.id, row);
                  if (mounted) setState(() {});
                },
              ),
              onTap: () {
                final page = intOrNull(row['pdfPage']);
                Navigator.pop(context);
                if (page != null) unawaited(_goTo(page));
              },
            ),
      ],
    );
  }

  Future<void> _addNote() async {
    final text = TextEditingController();
    var colour = 'yellow';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text('${_w('note')} · ${_pageLabel(_page)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: text,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(hintText: _w('noteHint')),
              ),
              const SizedBox(height: BooksSpace.sm),
              // Q9: S19 colours, so a note is marked the same way on every page.
              Wrap(
                spacing: BooksSpace.sm,
                children: [
                  for (final option in noteColours)
                    ChoiceChip(
                      label: Text(_w(option)),
                      selected: colour == option,
                      onSelected: (_) => setDialog(() => colour = option),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_w('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_w('noteKeep')),
            ),
          ],
        ),
      ),
    );
    final body = text.text.trim();
    text.dispose();
    if (saved != true || body.isEmpty) return;
    await _store.addNote(
      widget.detail.id,
      pdfPage: _page,
      printedPage: _printedOf(_page),
      text: body,
      colour: colour,
    );
    if (mounted) setState(() {});
  }

  Future<void> _askPage() async {
    final controller = TextEditingController();
    final total = _totalPages;
    final page = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_w('goToPage')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: '1–$total'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_w('cancel')),
          ),
          FilledButton(
            onPressed: () {
              final printed = int.tryParse(controller.text.trim());
              Navigator.pop(context, printed);
            },
            child: Text(_w('go')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (page == null) return;
    // The number typed is the printed page, the one on the paper (S14).
    final target = _toc?.entries
        .where((e) => e.printedPage == page && e.pdfPage != null)
        .firstOrNull
        ?.pdfPage;
    final pdfPage = target ?? page.clamp(1, total <= 0 ? page : total);
    await _goTo(pdfPage);
  }
}

class BookSearchInput {
  const BookSearchInput({
    required this.words,
    required this.toc,
    required this.bengali,
    required this.onOpen,
  });

  final List<BookTextPage>? words;
  final BookToc? toc;
  final bool bengali;
  final Future<void> Function(int pdfPage) onOpen;
}

/// S18: the whole book when the text is approved, the contents alone when it is not, and it says
/// which of the two it did (E5).
class BookSearchInPage extends StatefulWidget {
  const BookSearchInPage({required this.details, super.key});

  final BookSearchInput details;

  @override
  State<BookSearchInPage> createState() => _BookSearchInPageState();
}

class _BookSearchInPageState extends State<BookSearchInPage> {
  final _controller = TextEditingController();
  List<(int, String)> _hits = const [];
  bool _searched = false;

  bool get _bengali => widget.details.bengali;
  String _w(String key) => bookWord(key, _bengali);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String raw) {
    final word = raw.trim().toLowerCase();
    if (word.isEmpty) {
      setState(() {
        _hits = const [];
        _searched = false;
      });
      return;
    }
    final words = widget.details.words;
    if (words != null) {
      final hits = <(int, String)>[];
      for (final page in words) {
        final at = page.text.toLowerCase().indexOf(word);
        if (at < 0) continue;
        final from = at < 40 ? 0 : at - 40;
        final to = (at + word.length + 60).clamp(0, page.text.length);
        hits.add((page.page, page.text.substring(from, to)));
        if (hits.length >= 60) break;
      }
      setState(() {
        _hits = hits;
        _searched = true;
      });
      return;
    }
    final toc = widget.details.toc;
    final hits = <(int, String)>[];
    for (final entry in toc?.entries ?? const <TocEntry>[]) {
      final page = entry.pdfPage;
      if (page == null) continue;
      if (entry.title.toLowerCase().contains(word))
        hits.add((page, entry.title));
    }
    setState(() {
      _hits = hits;
      _searched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: _w('searchInBookHint'),
            border: InputBorder.none,
          ),
          onChanged: _search,
          onSubmitted: _search,
        ),
      ),
      body: ListView(
        children: [
          if (widget.details.words == null)
            Padding(
              padding: const EdgeInsets.all(BooksSpace.gutter),
              child: Text(_w('tocOnly')),
            ),
          if (_searched && _hits.isEmpty)
            Padding(
              padding: const EdgeInsets.all(BooksSpace.gutter),
              child: Text(_w('searchNoResult')),
            ),
          if (_searched && _hits.isNotEmpty && widget.details.words == null)
            Padding(
              padding: const EdgeInsets.all(BooksSpace.gutter),
              child: Text(
                '${bookNumber(_hits.length, _bengali)} ${_w('foundInToc')}',
              ),
            ),
          for (final hit in _hits)
            ListTile(
              title: Text(hit.$2, maxLines: 3, overflow: TextOverflow.ellipsis),
              trailing: Text(_bengali ? bnDigits(hit.$1) : '${hit.$1}'),
              onTap: () async {
                Navigator.pop(context);
                await widget.details.onOpen(hit.$1);
              },
            ),
        ],
      ),
    );
  }
}
