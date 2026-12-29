/// Everything the library keeps on the phone: the catalogue it has seen, the encrypted packages it
/// downloaded, the content keys (secure storage), and the reading marks that wait for a connection.
///
/// One store is shared by every library page, so a download started on S22 is still running when
/// the customer goes back to the home screen (F1, F2).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/auth_api.dart';
import '../data/books_api.dart';
import '../data/books_package.dart';
import '../models/books_models.dart';

/// Q5: says, in the download list, why a job is waiting.
const bookWifiWaiting =
    'Waiting for Wi-Fi. The download continues when Wi-Fi is back.';

/// Q5: true only on Wi-Fi (or ethernet). Unknown platforms answer true, so the switch never blocks
/// a desktop or a test where the channel is missing.
Future<bool> booksOnWifi() async {
  try {
    final value = await const MethodChannel('pranidoctor/books_screen')
        .invokeMethod<bool>('wifiConnected');
    return value ?? true;
  } on MissingPluginException {
    return true;
  } on PlatformException {
    return true;
  }
}

enum DownloadStatus { queued, running, paused, failed, ready }

class DownloadJob {
  DownloadJob({
    required this.bookId,
    required this.title,
    required this.part,
    required this.version,
    this.totalBytes,
  });

  final String bookId;
  final String title;
  final String part;
  final int version;
  int? totalBytes;
  int received = 0;
  DownloadStatus status = DownloadStatus.queued;
  String? error;

  double get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return 0;
    return (received / total).clamp(0, 1).toDouble();
  }
}

/// Whether the bytes already on disk may be carried on instead of downloaded again.
///
/// Only a download that stopped on purpose leaves a resume mark beside its part file. Without the
/// mark the part file came from a crash or from a version that wrote an error page into it, and
/// appending to it would produce a file that can never pass the integrity check — the book would
/// then fail to download for ever. A part file that is already the full length is finished or
/// wrong; either way it is started again.
bool booksCanResume({
  required bool hasMark,
  required int partBytes,
  int? totalBytes,
}) {
  if (!hasMark || partBytes <= 0) return false;
  if (totalBytes != null && totalBytes > 0 && partBytes >= totalBytes) {
    return false;
  }
  return true;
}

/// One book that is fully on the phone.
class OfflineBook {
  const OfflineBook({
    required this.bookId,
    required this.title,
    required this.version,
    this.pdfBytes = 0,
    this.textBytes = 0,
    this.at,
  });

  final String bookId;
  final String title;
  final int version;
  final int pdfBytes;
  final int textBytes;
  final DateTime? at;

  int get bytes => pdfBytes + textBytes;

  Json toJson() => {
    'bookId': bookId,
    'title': title,
    'version': version,
    'pdfBytes': pdfBytes,
    'textBytes': textBytes,
    'at': at?.toIso8601String(),
  };

  factory OfflineBook.fromJson(Json json) => OfflineBook(
    bookId: strOf(json['bookId']),
    title: strOf(json['title']),
    version: intOrNull(json['version']) ?? 1,
    pdfBytes: intOrNull(json['pdfBytes']) ?? 0,
    textBytes: intOrNull(json['textBytes']) ?? 0,
    at: dateOrNull(json['at']),
  );
}

class BooksStore extends ChangeNotifier {
  BooksStore({
    required this.source,
    required this.prefs,
    FlutterSecureStorage? secure,
  }) : _secure = secure ?? const FlutterSecureStorage();

  static BooksStore? _instance;

  /// The one store. [userId] scopes the content keys, so a second account on the same phone never
  /// opens the first account's books (F4).
  static BooksStore ensure(
    BooksSource source,
    SharedPreferences prefs, {
    String? userId,
  }) {
    final store = _instance ??= BooksStore(source: source, prefs: prefs);
    final changed = store.userId != userId;
    store.userId = userId;
    // Q4: a different account on the same phone starts clean; the previous account's cached
    // catalogue is not shown (its notes, keys and downloads are scoped by user id in storage).
    if (changed) {
      store.mine = null;
      store.home = null;
      store.subjects = null;
    }
    return store;
  }

  static BooksStore? get existing => _instance;

  final BooksSource source;
  final SharedPreferences prefs;
  final FlutterSecureStorage _secure;
  String? userId;

  // --- catalogue ---------------------------------------------------------------------------
  BooksHome? home;
  List<BookSubject>? subjects;
  List<MyBook>? mine;

  Future<void> refreshHome() async {
    home = await source.home();
    subjects = home!.subjects;
    notifyListeners();
  }

  Future<List<BookSubject>> loadSubjects() async {
    final cached = subjects;
    if (cached != null && cached.isNotEmpty) return cached;
    final rows = await source.subjects();
    subjects = rows;
    notifyListeners();
    return rows;
  }

  Future<List<MyBook>> loadMine({bool force = false}) async {
    if (!force) {
      final cached = mine;
      if (cached != null) return cached;
    }
    final rows = await source.mine();
    mine = rows;
    // F4: the server says a book is no longer readable here (refund, revoked access); the key and
    // the copy go with it.
    for (final row in rows.where((b) => !b.stillReadable)) {
      if (isDownloaded(row.id)) {
        await forgetBookKey(row.id);
        await removeDownload(row.id);
      }
    }
    notifyListeners();
    return rows;
  }

  /// Taking a free book: the server decides, then the store forgets its caches so "My books" is
  /// true on the next look (D3).
  Future<void> claim(String bookId) async {
    await source.claim(bookId);
    await loadMine(force: true);
    try {
      await refreshHome();
    } on ApiException {
      // The claim itself is done; the home shelf will refresh on the next open.
    }
  }

  Future<void> setFavorite(String bookId, bool on) async {
    await source.favorite(bookId, on);
    final rows = mine;
    if (rows != null) {
      mine = [
        for (final row in rows)
          row.id == bookId
              ? MyBook(
                  id: row.id,
                  title: row.title,
                  titleEn: row.titleEn,
                  coverUrl: row.coverUrl,
                  access: row.access,
                  priceBdt: row.priceBdt,
                  pageCount: row.pageCount,
                  author: row.author,
                  source: row.source,
                  favorite: on,
                  stillReadable: row.stillReadable,
                  progress: row.progress,
                )
              : row,
      ];
      notifyListeners();
    }
  }

  // --- recent searches ---------------------------------------------------------------------
  static const _recentKey = 'books.recent.v1';

  List<String> get recentSearches =>
      prefs.getStringList(_recentKey) ?? const [];

  Future<void> addRecent(String term) async {
    final word = term.trim();
    if (word.isEmpty) return;
    final list = [...recentSearches.where((t) => t != word)];
    list.insert(0, word);
    await prefs.setStringList(_recentKey, list.take(8).toList(growable: false));
    notifyListeners();
  }

  Future<void> clearRecent() async {
    await prefs.remove(_recentKey);
    notifyListeners();
  }

  // --- easy reading settings (one choice for every book, E3) -------------------------------
  static const _sizeKey = 'books.reader.size';
  static const _bgKey = 'books.reader.background';
  static const _fontKey = 'books.reader.font';
  static const _nightKey = 'books.reader.night';

  double get readerSize => prefs.getDouble(_sizeKey) ?? 18;
  String get readerBackground => prefs.getString(_bgKey) ?? 'white';
  String get readerFont => prefs.getString(_fontKey) ?? 'plain';

  /// Night reading is one choice for the whole library: whatever the customer picks in one book is
  /// how the next book opens.
  bool get readerNight => prefs.getBool(_nightKey) ?? false;

  Future<void> setReaderNight(bool value) async {
    await prefs.setBool(_nightKey, value);
    notifyListeners();
  }

  Future<void> setReaderSize(double value) async {
    await prefs.setDouble(_sizeKey, value.clamp(15, 28).toDouble());
    notifyListeners();
  }

  Future<void> setReaderBackground(String value) async {
    await prefs.setString(_bgKey, value);
    notifyListeners();
  }

  Future<void> setReaderFont(String value) async {
    await prefs.setString(_fontKey, value);
    notifyListeners();
  }

  // --- downloads ---------------------------------------------------------------------------
  // Q4: the offline list is per account. The wifi-only switch is a device setting, so it stays global.
  String get _offlineKey => 'books.offline.v2.${userId ?? ''}';
  static const _wifiOnlyKey = 'books.wifiOnly.v1';

  final Map<String, DownloadJob> _jobs = {};
  final Map<String, BookLicence> _licences = {};
  final List<String> _queue = [];
  bool _running = false;
  Future<Directory>? _dir;

  Map<String, DownloadJob> get jobs => Map.unmodifiable(_jobs);
  bool get wifiOnly => prefs.getBool(_wifiOnlyKey) ?? false;
  Future<bool> Function() wifiProbe = booksOnWifi;

  Future<void> setWifiOnly(bool value) async {
    await prefs.setBool(_wifiOnlyKey, value);
    // Turning the switch on with the phone on mobile data pauses what is waiting, and says why.
    if (value) unawaited(_pump());
    notifyListeners();
  }

  /// Q5: called when the app comes back to the foreground, to re-check the Wi-Fi-only switch.
  Future<void> onResume() async {
    if (wifiOnly && !await wifiProbe()) {
      for (final job in _jobs.values) {
        if (job.status == DownloadStatus.running)
          job.status = DownloadStatus.paused;
      }
    }
    unawaited(_pump());
  }

  List<OfflineBook> get offlineBooks {
    final raw = prefs.getString(_offlineKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      final rows = decoded is Map<String, dynamic> ? decoded['items'] : null;
      return rowsOf(rows).map(OfflineBook.fromJson).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  OfflineBook? offlineBook(String bookId) =>
      offlineBooks.where((b) => b.bookId == bookId).firstOrNull;

  bool isDownloaded(String bookId) =>
      offlineBooks.any((b) => b.bookId == bookId && b.pdfBytes > 0);

  /// Q2: a downloaded book can be opened with no network call: its file and key are both on the phone.
  Future<bool> canOpenOffline(String bookId) async {
    final book = offlineBook(bookId);
    if (book == null || book.pdfBytes <= 0) return false;
    final file = await packageFile(bookId, book.version, 'pdf');
    if (!await file.exists()) return false;
    return (await packageKey(bookId)) != null;
  }

  /// Q2: the version stored for a downloaded book, so the reader can open the exact file on disk.
  int? offlineVersion(String bookId) => offlineBook(bookId)?.version;

  int get usedBytes => offlineBooks.fold(0, (sum, b) => sum + b.bytes);

  /// The running or finished job of a book's PDF package. (Jobs are keyed `<book>.<part>`; reading the
  /// bare book id found nothing, so no page could ever show a progress.)
  DownloadJob? jobOf(String bookId, {String part = 'pdf'}) =>
      _jobs['$bookId.$part'];

  Future<Directory> _booksDir() => _dir ??= () async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/books');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }();

  Future<File> packageFile(String bookId, int version, String part) async {
    final dir = Directory('${(await _booksDir()).path}/$bookId');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/v$version.$part.bgp');
  }

  Future<String?> contentKey(String bookId) async {
    final user = userId;
    if (user == null) return null;
    try {
      return await _secure.read(key: 'books.key.$user.$bookId');
    } on MissingPluginException {
      return null;
    }
  }

  Future<Uint8List?> packageKey(String bookId) async {
    final raw = await contentKey(bookId);
    if (raw == null || raw.isEmpty) return null;
    try {
      return keyFromBase64(raw);
    } on BooksPackageError {
      return null;
    }
  }

  /// Q11: the buyer mark saved with a downloaded book, so it shows with no network call.
  Future<String?> buyerMarkOf(String bookId) async {
    final user = userId;
    if (user == null) return null;
    try {
      return await _secure.read(key: 'books.mark.$user.$bookId');
    } on MissingPluginException {
      return null;
    }
  }

  /// Starts (or resumes) one part of a book. The job stays in [jobs] until it is deleted, so S22
  /// can draw it after the page is gone.
  Future<void> download(
    String bookId,
    BookLicence licence, {
    String part = 'pdf',
    String? title,
  }) async {
    if (!licence.downloadAllowed) {
      throw const ApiException('Downloading is closed for this book.');
    }
    final user = userId;
    if (user == null)
      throw const ApiException('Sign in first.', statusCode: 401);
    await _secure.write(
      key: 'books.key.$user.$bookId',
      value: licence.contentKey,
    );
    final key = '$bookId.$part';
    final previous = _jobs[key];
    if (previous != null && previous.status == DownloadStatus.running) return;
    final job = DownloadJob(
      bookId: bookId,
      title: title ?? previous?.title ?? '',
      part: part,
      version: licence.version,
      totalBytes: licence.packageSize,
    );
    _jobs[key] = job;
    _licences[key] = licence;
    if (!_queue.contains(key)) _queue.add(key);
    notifyListeners();
    unawaited(_pump());
  }

  /// The reader's package: the one already on the phone for this version, or a fresh download.
  /// Reading is not the same as "download for later", so the setting that closes offline copies
  /// does not close the book itself.
  Future<File> ensurePackage(
    String bookId,
    BookLicence licence, {
    String part = 'pdf',
  }) async {
    final user = userId;
    if (user == null)
      throw const ApiException('Sign in first.', statusCode: 401);
    await _secure.write(
      key: 'books.key.$user.$bookId',
      value: licence.contentKey,
    );
    // Q11: keep the buyer mark so a downloaded book still shows it with no network call.
    if (licence.buyerMarkText != null) {
      await _secure.write(
        key: 'books.mark.$user.$bookId',
        value: licence.buyerMarkText,
      );
    }
    final target = await packageFile(bookId, licence.version, part);
    if (await target.exists()) return target;
    final key = '$bookId.$part';
    final job = DownloadJob(
      bookId: bookId,
      title: _jobs[key]?.title ?? '',
      part: part,
      version: licence.version,
      totalBytes: licence.packageSize,
    );
    _jobs[key] = job;
    _licences[key] = licence;
    _queue.remove(key);
    notifyListeners();
    await _runJob(licence, job);
    if (job.status == DownloadStatus.ready && await target.exists())
      return target;
    throw ApiException(job.error ?? 'The book did not open.');
  }

  Future<void> _pump() async {
    if (_running) return;
    _running = true;
    try {
      while (_queue.isNotEmpty) {
        final key = _queue.removeAt(0);
        final job = _jobs[key];
        final licence = _licences[key];
        if (job == null ||
            licence == null ||
            job.status == DownloadStatus.paused) {
          continue;
        }
        // Q5: the Wi-Fi-only switch is checked before each job. On mobile data the job waits, says
        // why, and goes back to the front of the queue for when Wi-Fi returns.
        if (wifiOnly && !await wifiProbe()) {
          job.status = DownloadStatus.paused;
          job.error = bookWifiWaiting;
          _queue.insert(0, key);
          notifyListeners();
          break;
        }
        await _runJob(licence, job);
      }
    } finally {
      _running = false;
      notifyListeners();
    }
  }

  /// One attempt at a package. A half-finished file is kept as `<name>.part` so a paused or dropped
  /// download carries on where it stopped; every other ending throws that file away, because an
  /// error page or a server that ignored the range would otherwise sit at the front of it and break
  /// every later attempt.
  Future<void> _runJob(
    BookLicence licence,
    DownloadJob job, {
    bool fromStart = false,
  }) async {
    final part = job.part;
    job.status = DownloadStatus.running;
    job.error = null;
    notifyListeners();
    final target = await packageFile(job.bookId, job.version, part);
    final temporary = File('${target.path}.part');
    // Only a download that stopped on purpose (paused, or the phone ran out of space) may be
    // carried on. Without that mark the part file is from a crash or an older, broken attempt, and
    // appending to it would quietly produce a file that can never pass the check.
    final mark = File('${target.path}.part.resume');
    final onDisk = await temporary.exists() ? await temporary.length() : 0;
    final resume =
        !fromStart &&
        booksCanResume(
          hasMark: await mark.exists(),
          partBytes: onDisk,
          totalBytes: job.totalBytes,
        );
    if (!resume) {
      await _discard(temporary);
      await _discard(mark);
    }
    final offset = resume ? onDisk : 0;
    job.received = offset;
    IOSink? sink;
    try {
      sink = temporary.openWrite(mode: FileMode.append);
      final route = part == 'text'
          ? (licence.textPackagePath ?? licence.packagePath)
          : licence.packagePath;
      await source.download(
        _stripApiPrefix(route),
        sink,
        range: offset > 0 ? 'bytes=$offset-' : null,
        onReceived: (received) {
          job.received = offset + received;
          notifyListeners();
        },
        stopped: () => job.status == DownloadStatus.paused,
      );
      await sink.flush();
      await sink.close();
      sink = null;
      if (job.status == DownloadStatus.paused) {
        await mark.writeAsString('paused').catchError((_) => mark);
        notifyListeners();
        return;
      }
      await _discard(mark);
      // The write itself is the free-space check: a full phone refuses the write and the job ends
      // with the phone-space message. ponytail: no pre-flight quota; add one if the OS error is
      // ever swallowed by a platform.
      final key = await packageKey(job.bookId);
      if (key == null) throw const ApiException('The book key is missing.');
      // Q13: the whole-file hash check runs on a worker isolate.
      final tempPath = temporary.path;
      final intact = await Isolate.run(
        () => verifyPackage(File(tempPath), key),
      );
      if (!intact) {
        throw const ApiException('The download was not complete. Try again.');
      }
      if (await target.exists()) await target.delete();
      await temporary.rename(target.path);
      await _noteOffline(job.bookId, job.version, part, await target.length());
      job.status = DownloadStatus.ready;
      job.received = job.totalBytes ?? job.received;
      notifyListeners();
    } on BooksRangeIgnored {
      // The server sent the whole book although only the rest was asked for. Start again from zero,
      // once: a second ignored range would mean the two sides cannot agree, and the message says so.
      await sink?.close();
      sink = null;
      await _discard(temporary);
      await _discard(mark);
      if (fromStart) {
        job.status = DownloadStatus.failed;
        job.error = 'The download could not be continued. Try again.';
        notifyListeners();
        return;
      }
      job.received = 0;
      await _runJob(licence, job, fromStart: true);
      return;
    } on ApiException catch (error) {
      await _discard(temporary);
      await _discard(mark);
      job.status = DownloadStatus.failed;
      job.error = error.message;
      job.received = 0;
      notifyListeners();
    } on BooksPackageError catch (error) {
      await _discard(temporary);
      await _discard(mark);
      job.status = DownloadStatus.failed;
      job.error = error.message;
      job.received = 0;
      notifyListeners();
    } catch (error) {
      final noSpace = error is FileSystemException;
      // A part file is kept only when the phone is full: the bytes already written are good, and
      // the customer can carry on after clearing space.
      if (noSpace) {
        await mark.writeAsString('no-space').catchError((_) => mark);
      } else {
        await _discard(temporary);
        await _discard(mark);
      }
      job.status = DownloadStatus.failed;
      job.error = noSpace ? 'The phone has no space left.' : '$error';
      if (!noSpace) job.received = 0;
      notifyListeners();
    } finally {
      await sink?.close().catchError((_) {});
    }
  }

  Future<void> _discard(File temporary) async {
    try {
      if (await temporary.exists()) await temporary.delete();
    } catch (_) {
      // nothing to do: the next attempt starts from whatever is there
    }
  }

  /// `/api/mobile/books/<id>/package/pdf` → `/<id>/package/pdf`, the route `booksRequest` takes.
  static String _stripApiPrefix(String path) {
    const prefix = '/api/mobile/books';
    return path.startsWith(prefix) ? path.substring(prefix.length) : path;
  }

  Future<void> _noteOffline(
    String bookId,
    int version,
    String part,
    int bytes,
  ) async {
    final rows = [...offlineBooks.where((b) => b.bookId != bookId)];
    final previous = offlineBook(bookId);
    rows.add(
      OfflineBook(
        bookId: bookId,
        title: previous?.title ?? '',
        version: version,
        pdfBytes: part == 'pdf' ? bytes : previous?.pdfBytes ?? 0,
        textBytes: part == 'text' ? bytes : previous?.textBytes ?? 0,
        at: DateTime.now(),
      ),
    );
    await prefs.setString(
      _offlineKey,
      jsonEncode({
        'items': rows.map((b) => b.toJson()).toList(growable: false),
      }),
    );
    // F5: the old version stays until the new one is complete; only then is it removed.
    await _pruneOldVersions(bookId, version);
    notifyListeners();
  }

  Future<void> _pruneOldVersions(String bookId, int version) async {
    final dir = Directory('${(await _booksDir()).path}/$bookId');
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.path.split(RegExp(r'[\\/]')).last;
      if (name.endsWith('.bgp') && !name.startsWith('v$version.')) {
        await entity.delete().catchError((_) => entity);
      }
    }
  }

  /// The stored title is filled in by the pages that know it, so S22 can name a book after an
  /// app restart without a call.
  Future<void> rememberTitle(String bookId, String title) async {
    final book = offlineBook(bookId);
    if (book == null || (book.title.isNotEmpty && book.title == title)) return;
    final rows = [
      for (final b in offlineBooks)
        if (b.bookId == bookId)
          OfflineBook(
            bookId: b.bookId,
            title: title,
            version: b.version,
            pdfBytes: b.pdfBytes,
            textBytes: b.textBytes,
            at: b.at,
          )
        else
          b,
    ];
    await prefs.setString(
      _offlineKey,
      jsonEncode({
        'items': rows.map((b) => b.toJson()).toList(growable: false),
      }),
    );
  }

  void pause(String bookId, {String part = 'pdf'}) {
    final job = _jobs['$bookId.$part'];
    if (job == null) return;
    job.status = DownloadStatus.paused;
    notifyListeners();
  }

  Future<void> resume(
    String bookId,
    BookLicence licence, {
    String part = 'pdf',
  }) => download(bookId, licence, part: part);

  Future<void> removeDownload(String bookId) async {
    final book = offlineBook(bookId);
    if (book != null) {
      final dir = Directory('${(await _booksDir()).path}/$bookId');
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    final rows = offlineBooks.where((b) => b.bookId != bookId);
    await prefs.setString(
      _offlineKey,
      jsonEncode({
        'items': rows.map((b) => b.toJson()).toList(growable: false),
      }),
    );
    _jobs.removeWhere((key, _) => key.startsWith('$bookId.'));
    _licences.removeWhere((key, _) => key.startsWith('$bookId.'));
    notifyListeners();
  }

  /// F4: signing out removes the key and hides the books of that account. The packages are left
  /// on the phone only until the next sign-in of the same account, then removed by [purgeForUser].
  Future<void> signOutCleanup() async {
    final user = userId;
    if (user == null) return;
    try {
      final all = await _secure.readAll();
      for (final key in all.keys.where(
        (k) =>
            k.startsWith('books.key.$user.') ||
            k.startsWith('books.mark.$user.'),
      )) {
        await _secure.delete(key: key);
      }
    } on MissingPluginException {
      // No secure storage in a test: nothing to remove.
    }
    await prefs.remove(_offlineKey);
    await prefs.remove(_marksKey);
    await prefs.remove(_pendingKey);
    _pageChanged.clear();
    _jobs.clear();
    mine = null;
    home = null;
    subjects = null;
    notifyListeners();
  }

  /// F4: the server says an entitlement was revoked; the key goes at the next connection.
  Future<void> forgetBookKey(String bookId) async {
    final user = userId;
    if (user == null) return;
    try {
      await _secure.delete(key: 'books.key.$user.$bookId');
      await _secure.delete(key: 'books.mark.$user.$bookId');
    } on MissingPluginException {
      return;
    }
  }

  // --- reading marks (progress, bookmarks, notes) ------------------------------------------
  // Q4: marks and pending changes belong to one account; a different account sees none of them.
  String get _marksKey => 'books.marks.v2.${userId ?? ''}';
  String get _pendingKey => 'books.pending.v2.${userId ?? ''}';

  Json _allMarks() {
    final raw = prefs.getString(_marksKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  Json _marksOf(String bookId) {
    final all = _allMarks();
    final entry = all[bookId];
    return entry is Map<String, dynamic>
        ? entry
        : {'progress': null, 'bookmarks': <dynamic>[], 'notes': <dynamic>[]};
  }

  Future<void> _saveMarks(String bookId, Json marks) async {
    final all = _allMarks();
    all[bookId] = marks;
    await prefs.setString(_marksKey, jsonEncode(all));
    notifyListeners();
  }

  ReadingProgress? progressOf(String bookId) {
    final raw = _marksOf(bookId)['progress'];
    final json = jsonOf(raw);
    if (json == null) return null;
    return ReadingProgress.fromJson(json);
  }

  List<Json> bookmarksOf(String bookId) =>
      (rowsOf(_marksOf(bookId)['bookmarks']))
          .where((m) => m['deleted'] != true)
          .toList(growable: false);

  List<Json> notesOf(String bookId) =>
      (rowsOf(_marksOf(bookId)['notes']))
          .where((m) => m['deleted'] != true)
          .toList(growable: false);

  /// Saves the reading place locally at once, then sends it when the network allows (E7, F3).
  Future<void> saveProgress(
    String bookId, {
    required int pdfPage,
    int? printedPage,
    double? percent,
  }) async {
    final marks = _marksOf(bookId);
    final item = <String, dynamic>{
      'clientId': 'place',
      'pdfPage': pdfPage,
      'printedPage': ?printedPage,
      'percent': ?percent,
      'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    marks['progress'] = item;
    await _saveMarks(bookId, marks);
    await _queueChange(bookId, 'progress', item);
  }

  Future<void> addBookmark(
    String bookId, {
    required int pdfPage,
    int? printedPage,
    String? label,
  }) async {
    final marks = _marksOf(bookId);
    final list = [...rowsOf(marks['bookmarks'])];
    final item = <String, dynamic>{
      'clientId': 'page:$pdfPage',
      'pdfPage': pdfPage,
      'printedPage': ?printedPage,
      'label': ?label,
      'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    list.removeWhere((m) => m['clientId'] == item['clientId']);
    list.add(item);
    marks['bookmarks'] = list;
    await _saveMarks(bookId, marks);
    await _queueChange(bookId, 'bookmarks', item);
  }

  Future<void> removeBookmark(String bookId, int pdfPage) async {
    final marks = _marksOf(bookId);
    final list = [...rowsOf(marks['bookmarks'])];
    final item = <String, dynamic>{
      'clientId': 'page:$pdfPage',
      'pdfPage': pdfPage,
      'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
      'deleted': true,
    };
    list.removeWhere((m) => m['clientId'] == item['clientId']);
    list.add(item);
    marks['bookmarks'] = list;
    await _saveMarks(bookId, marks);
    await _queueChange(bookId, 'bookmarks', item);
  }

  Future<void> addNote(
    String bookId, {
    required int pdfPage,
    required String text,
    int? printedPage,
    String? colour,
    Json? range,
  }) async {
    final marks = _marksOf(bookId);
    final list = [...rowsOf(marks['notes'])];
    final item = <String, dynamic>{
      'clientId': 'note:${DateTime.now().microsecondsSinceEpoch}',
      'pdfPage': pdfPage,
      'printedPage': ?printedPage,
      'text': text,
      'colour': ?colour,
      'textRange': ?range,
      'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    list.add(item);
    marks['notes'] = list;
    await _saveMarks(bookId, marks);
    await _queueChange(bookId, 'notes', item);
  }

  Future<void> deleteNote(String bookId, Json note) async {
    final marks = _marksOf(bookId);
    final list = [...rowsOf(marks['notes'])];
    final item = <String, dynamic>{
      'clientId': strOf(note['clientId']),
      'pdfPage': intOrNull(note['pdfPage']) ?? 1,
      'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
      'deleted': true,
    };
    list.removeWhere((m) => m['clientId'] == item['clientId']);
    list.add(item);
    marks['notes'] = list;
    await _saveMarks(bookId, marks);
    await _queueChange(bookId, 'notes', item);
  }

  Json _allPending() {
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _queueChange(String bookId, String kind, Json item) async {
    final all = _allPending();
    final entry = jsonOf(all[bookId]) ?? <String, dynamic>{};
    final list = [...rowsOf(entry[kind])];
    list.removeWhere((m) => m['clientId'] == item['clientId']);
    list.add(item);
    entry[kind] = list;
    all[bookId] = entry;
    await prefs.setString(_pendingKey, jsonEncode(all));
  }

  bool get hasPending => _allPending().isNotEmpty;

  /// Sends what waited while offline. Failures stay queued; the next look retries (F3).
  Future<void> flushPending() async {
    final all = _allPending();
    if (all.isEmpty) return;
    for (final bookId in all.keys.toList(growable: false)) {
      final entry = jsonOf(all[bookId]) ?? const <String, dynamic>{};
      try {
        final state = await source.sync(
          bookId,
          progress: rowsOf(entry['progress']),
          bookmarks: rowsOf(entry['bookmarks']),
          notes: rowsOf(entry['notes']),
        );
        // The server's own copy is only trusted for the same client ids; local marks stay.
        if (state.pageCountChanged) {
          // Nothing is moved silently; the reader says the page may have changed (E7).
          _pageChanged.add(bookId);
        }
        all.remove(bookId);
        await prefs.setString(_pendingKey, jsonEncode(all));
      } on ApiException {
        continue;
      }
    }
    notifyListeners();
  }

  final Set<String> _pageChanged = {};

  bool pageChanged(String bookId) => _pageChanged.contains(bookId);

  /// Pulls the server's marks for one book into the phone when it is opened on a second device.
  Future<BookSyncState?> pullSync(String bookId) async {
    try {
      final state = await source.sync(bookId);
      final marks = _marksOf(bookId);
      final localProgress = jsonOf(marks['progress']);
      final serverProgress = rowsOf(state.progress).firstOrNull;
      if (localProgress == null && serverProgress != null) {
        marks['progress'] = serverProgress;
      }
      if (rowsOf(marks['bookmarks']).isEmpty && state.bookmarks.isNotEmpty) {
        marks['bookmarks'] = state.bookmarks;
      }
      if (rowsOf(marks['notes']).isEmpty && state.notes.isNotEmpty) {
        marks['notes'] = state.notes;
      }
      await _saveMarks(bookId, marks);
      if (state.pageCountChanged) _pageChanged.add(bookId);
      return state;
    } on ApiException {
      return null;
    }
  }
}

const _installationSecure = FlutterSecureStorage();
String? _installation;

/// One id per app install, kept in secure storage. The server counts devices by it (A9), so it
/// must survive restarts and never be shared between accounts.
Future<String> booksInstallationId() async {
  final cached = _installation;
  if (cached != null) return cached;
  const key = 'books.installation';
  try {
    final existing = await _installationSecure.read(key: key);
    if (existing != null && existing.isNotEmpty)
      return _installation = existing;
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _installationSecure.write(key: key, value: id);
    return _installation = id;
  } on MissingPluginException {
    return _installation = 'no-secure-storage';
  }
}
