/// The round download control of the book page: a ring that fills as the book comes down, with the
/// percent in the middle. One tap pauses, one tap resumes, a failed download is tried again, and a
/// finished one shows a tick (a tap offers to remove the copy from the phone).
library;

import 'package:material_ui/material_ui.dart';

import '../books_words.dart';
import '../state/books_store.dart';

/// What the control shows, worked out from the store alone so it can be tested without a screen.
enum BookDownloadPhase { idle, running, paused, failed, ready }

BookDownloadPhase bookDownloadPhase(BooksStore store, String bookId) {
  final job = store.jobOf(bookId);
  if (job != null) {
    switch (job.status) {
      case DownloadStatus.running:
      case DownloadStatus.queued:
        return BookDownloadPhase.running;
      case DownloadStatus.paused:
        return BookDownloadPhase.paused;
      case DownloadStatus.failed:
        return BookDownloadPhase.failed;
      case DownloadStatus.ready:
        return BookDownloadPhase.ready;
    }
  }
  return store.isDownloaded(bookId)
      ? BookDownloadPhase.ready
      : BookDownloadPhase.idle;
}

/// 0–100, whole numbers.
int bookDownloadPercent(BooksStore store, String bookId) {
  final phase = bookDownloadPhase(store, bookId);
  if (phase == BookDownloadPhase.ready) return 100;
  final job = store.jobOf(bookId);
  if (job == null) return 0;
  return (job.progress * 100).floor().clamp(0, 100);
}

/// "৭.২ MB / ১৫.৮ MB" while it comes down.
String bookDownloadSizes(DownloadJob job, bool bengali) {
  String mb(num bytes) {
    final text = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return '${bookDigits(text, bengali)} MB';
  }

  final total = job.totalBytes;
  if (total == null || total <= 0) return mb(job.received);
  return '${mb(job.received)} / ${mb(total)}';
}

class BookDownloadRing extends StatelessWidget {
  const BookDownloadRing({
    required this.phase,
    required this.percent,
    required this.bengali,
    required this.onTap,
    this.size = 56,
    super.key,
  });

  final BookDownloadPhase phase;
  final int percent;
  final bool bengali;
  final VoidCallback onTap;
  final double size;

  String get _label => switch (phase) {
    BookDownloadPhase.idle => bookWord('saveOffline', bengali),
    BookDownloadPhase.running =>
      '${bookWord('downloading', bengali)} ${bookDigits('$percent', bengali)}%',
    BookDownloadPhase.paused =>
      '${bookWord('downloadPaused', bengali)} ${bookDigits('$percent', bengali)}%',
    BookDownloadPhase.failed => bookWord('downloadFailed', bengali),
    BookDownloadPhase.ready => bookWord('downloadDone', bengali),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fraction = phase == BookDownloadPhase.ready ? 1.0 : percent / 100;
    final color = switch (phase) {
      BookDownloadPhase.failed => scheme.error,
      BookDownloadPhase.paused => scheme.outline,
      _ => scheme.primary,
    };
    final Widget centre = switch (phase) {
      BookDownloadPhase.idle => Icon(
        Icons.download_outlined,
        color: scheme.primary,
      ),
      BookDownloadPhase.ready => Icon(Icons.check, color: scheme.primary),
      BookDownloadPhase.failed => Icon(Icons.refresh, color: scheme.error),
      _ => Text(
        '${bookDigits('$percent', bengali)}%',
        style: text.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
    };
    return Semantics(
      button: true,
      label: _label,
      child: InkResponse(
        onTap: onTap,
        radius: size / 2 + 6,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: phase == BookDownloadPhase.idle ? 0 : fraction,
                  strokeWidth: 5,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: color,
                ),
              ),
              centre,
            ],
          ),
        ),
      ),
    );
  }
}
