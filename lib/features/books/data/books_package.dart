/// The phone's side of `PACKAGE-FORMAT.md`: one encrypted package file, read chunk by chunk.
///
/// The reader asks pdfrx for a few hundred bytes at a time; only the chunks that cover that range
/// are decrypted, and at most [cacheChunks] stay in memory. The plain PDF is never written to disk
/// (E1).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/api.dart' show AEADParameters, KeyParameter;

import '../models/books_models.dart';

/// A wrong key, a changed byte or a cut file all end here.
class BooksPackageError implements Exception {
  const BooksPackageError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Q13: decrypts one frame (12-byte nonce + sealed body). Top-level so the worker isolate can run it.
Uint8List decryptChunk(Uint8List frame, Uint8List key, Uint8List aad) {
  final nonce = frame.sublist(0, 12);
  final sealed = frame.sublist(12);
  final cipher = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), 128, nonce, aad));
  try {
    return cipher.process(sealed);
  } catch (_) {
    throw const BooksPackageError('Package chunk could not be opened.');
  }
}

class BooksPackage {
  BooksPackage._(
    this._file,
    this.header,
    this.manifest,
    this._frameOffsets,
    this._key,
  );

  final RandomAccessFile _file;
  final PackageHeader header;
  final PackageManifest manifest;
  final List<int> _frameOffsets;
  final Uint8List _key;
  final Map<int, Uint8List> _cache = {};
  static const cacheChunks = 4;

  /// Plaintext size the reader may ask for.
  int get fileSize => manifest.plainSize;

  static Future<BooksPackage> open(File path, Uint8List key) async {
    final file = await path.open();
    try {
      final head = await _readAt(file, 0, 9);
      if (String.fromCharCodes(head.sublist(0, 4)) != 'BGPK') {
        throw const BooksPackageError('Not a book package.');
      }
      final version = head[4];
      if (version != 1)
        throw const BooksPackageError('Unknown package version.');
      final headerLen = ByteData.sublistView(head, 5, 9).getUint32(0);
      final headerJson = await _readAt(file, 9, headerLen);
      final header = PackageHeader.fromJson(_decode(headerJson));

      final total = await file.length();
      final tail = await _readAt(file, total - 8, 8);
      if (String.fromCharCodes(tail.sublist(4)) != 'BGPM') {
        throw const BooksPackageError('Package trailer is missing.');
      }
      final manifestLen = ByteData.sublistView(tail, 0, 4).getUint32(0);
      final manifestJson = await _readAt(
        file,
        total - 8 - manifestLen,
        manifestLen,
      );
      final manifest = PackageManifest.fromJson(_decode(manifestJson));

      // Walk the frame length prefixes once and remember where each frame starts. Only their
      // 4-byte lengths are read here; the frame bodies stay on disk until asked for.
      final framesEnd = total - 8 - manifestLen;
      final offsets = <int>[];
      var at = 9 + headerLen;
      for (var i = 0; i < manifest.chunkCount; i++) {
        if (at + 4 > framesEnd)
          throw const BooksPackageError('Package is cut short.');
        final prefix = await _readAt(file, at, 4);
        final length = ByteData.sublistView(prefix).getUint32(0);
        offsets.add(at + 4);
        at += 4 + length;
      }
      if (at != framesEnd)
        throw const BooksPackageError('Package frames do not line up.');
      return BooksPackage._(file, header, manifest, offsets, key);
    } catch (_) {
      await file.close();
      rethrow;
    }
  }

  /// pdfrx's custom-source read: fills exactly [size] bytes of the plain PDF at [position], or
  /// fewer only when the request runs past the end.
  Future<int> read(Uint8List buffer, int position, int size) async {
    if (position >= fileSize) return 0;
    final end = (position + size).clamp(0, fileSize);
    var written = 0;
    var at = position;
    while (at < end) {
      final index = at ~/ manifest.chunkSize;
      final chunkStart = index * manifest.chunkSize;
      final chunk = await _chunk(index);
      final from = at - chunkStart;
      final take = (chunk.length - from).clamp(0, end - at);
      if (take <= 0) break;
      buffer.setRange(written, written + take, chunk, from);
      written += take;
      at += take;
    }
    return written;
  }

  Future<Uint8List> _chunk(int index) async {
    final cached = _cache[index];
    if (cached != null) return cached;
    if (index < 0 || index >= _frameOffsets.length) {
      throw const BooksPackageError('Package chunk is missing.');
    }
    final prefix = await _readAt(_file, _frameOffsets[index] - 4, 4);
    final length = ByteData.sublistView(prefix).getUint32(0);
    final frame = await _readAt(_file, _frameOffsets[index], length);
    if (frame.length < 28)
      throw const BooksPackageError('Package chunk is broken.');
    final aad = Uint8List.fromList(
      '${header.fileId}:${header.fileVersion}:${header.kind}:$index:${manifest.chunkCount}'
          .codeUnits,
    );
    // Q13: AES-GCM decryption runs on a worker isolate so a slow phone never freezes the page.
    // Only plain bytes cross the isolate boundary; the open file stays on this isolate.
    final key = _key;
    final plain = await Isolate.run(() => decryptChunk(frame, key, aad));
    _cache[index] = plain;
    if (_cache.length > cacheChunks) _cache.remove(_cache.keys.first);
    return plain;
  }

  Future<void> close() async {
    _cache.clear();
    await _file.close();
  }

  static Future<Uint8List> _readAt(
    RandomAccessFile file,
    int at,
    int size,
  ) async {
    await file.setPosition(at);
    return file.read(size);
  }
}

/// Header JSON, public on purpose.
class PackageHeader {
  const PackageHeader({
    required this.version,
    required this.fileId,
    required this.fileVersion,
    required this.kind,
    required this.chunkSize,
  });

  final int version;
  final String fileId;
  final int fileVersion;
  final String kind;
  final int chunkSize;

  factory PackageHeader.fromJson(Json json) => PackageHeader(
    version: intOrNull(json['v']) ?? 1,
    fileId: strOf(json['fileId']),
    fileVersion: intOrNull(json['fileVersion']) ?? 1,
    kind: strOf(json['kind'], 'PDF'),
    chunkSize: intOrNull(json['chunkSize']) ?? 1048576,
  );
}

/// Reads a package once, start to finish, and answers whether the plain bytes hash to the
/// manifest's `plainSha256` (F2). Nothing is kept.
Future<bool> verifyPackage(File path, Uint8List key) async {
  final package = await BooksPackage.open(path, key);
  try {
    final digest = SHA256Digest();
    final buffer = Uint8List(256 * 1024);
    var at = 0;
    while (at < package.fileSize) {
      final read = await package.read(buffer, at, buffer.length);
      if (read <= 0) return false;
      digest.update(buffer, 0, read);
      at += read;
    }
    final hash = Uint8List(digest.digestSize);
    final size = digest.doFinal(hash, 0);
    final hex = hash
        .sublist(0, size)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return hex == package.manifest.plainSha256;
  } finally {
    await package.close();
  }
}

/// Assembled plain bytes, used only where a whole document is needed in memory (the reader when
/// it cannot stream, and text search). The caller checks the size limit first.
Future<Uint8List> readWholePackage(File path, Uint8List key) async {
  final package = await BooksPackage.open(path, key);
  try {
    final out = Uint8List(package.fileSize);
    var at = 0;
    while (at < out.length) {
      final read = await package.read(out, at, out.length - at);
      if (read <= 0) throw const BooksPackageError('Package is cut short.');
      at += read;
    }
    return out;
  } finally {
    await package.close();
  }
}

Uint8List keyFromBase64(String base64Key) {
  final key = base64Decode(base64Key);
  if (key.length != 32)
    throw const BooksPackageError('Package key is not 32 bytes.');
  return key;
}

Json _decode(Uint8List bytes) =>
    jsonOf(jsonDecode(utf8.decode(bytes))) ?? const {};
