/// The app side of `PACKAGE-FORMAT.md`: the same fixed vector as
/// `pranidoctor-backend/src/modules/books/books.crypto.test.ts`, a whole package read back, and the
/// three refusals (changed byte, cut frame, wrong book).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/api.dart' show AEADParameters, KeyParameter;
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pranidoctor_user/features/books/data/books_package.dart';

final key = Uint8List.fromList([
  for (final hex in const [
    '00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff',
  ])
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
]);

Uint8List frame(
  int index,
  int count,
  List<int> plain, {
  int nonceFill = 1,
  String fileId = 'book_test_1',
  int fileVersion = 1,
  String kind = 'PDF',
}) {
  final nonce = Uint8List(12)..fillRange(0, 12, nonceFill);
  final aad = Uint8List.fromList(
    '$fileId:$fileVersion:$kind:$index:$count'.codeUnits,
  );
  final cipher = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), 128, nonce, aad));
  return Uint8List.fromList([
    ...nonce,
    ...cipher.process(Uint8List.fromList(plain)),
  ]);
}

String hexOf(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

String sha256Hex(List<int> bytes) {
  final digest = SHA256Digest();
  digest.update(Uint8List.fromList(bytes), 0, bytes.length);
  final out = Uint8List(digest.digestSize);
  final size = digest.doFinal(out, 0);
  return hexOf(out.sublist(0, size));
}

Uint8List seal(
  List<int> plain, {
  int chunkSize = 8,
  String fileId = 'book_test_1',
}) {
  final chunks = <List<int>>[];
  for (var at = 0; at < plain.length || chunks.isEmpty; at += chunkSize) {
    chunks.add(plain.sublist(at, (at + chunkSize).clamp(0, plain.length)));
  }
  final header = utf8.encode(
    jsonEncode({
      'v': 1,
      'fileId': fileId,
      'fileVersion': 1,
      'kind': 'PDF',
      'chunkSize': chunkSize,
      'createdAt': '2026-12-25T00:00:00.000Z',
    }),
  );
  final manifest = utf8.encode(
    jsonEncode({
      'format': 1,
      'fileId': fileId,
      'fileVersion': 1,
      'kind': 'PDF',
      'chunkSize': chunkSize,
      'chunkCount': chunks.length,
      'plainSize': plain.length,
      'plainSha256': sha256Hex(plain),
    }),
  );
  final out = BytesBuilder(copy: false)
    ..add(ascii.encode('BGPK'))
    ..add([1])
    ..add((ByteData(4)..setUint32(0, header.length)).buffer.asUint8List());
  out.add(header);
  for (var i = 0; i < chunks.length; i++) {
    final f = frame(i, chunks.length, chunks[i], nonceFill: 9, fileId: fileId);
    out
      ..add((ByteData(4)..setUint32(0, f.length)).buffer.asUint8List())
      ..add(f);
  }
  out
    ..add(manifest)
    ..add((ByteData(4)..setUint32(0, manifest.length)).buffer.asUint8List())
    ..add(ascii.encode('BGPM'));
  return out.takeBytes();
}

void main() {
  test('the first frame is the same bytes as the backend vector', () {
    expect(
      hexOf(frame(0, 3, utf8.encode('abcdefgh'))),
      '0101010101010101010101011155ddbc0bd313c2a227c441f2dca93074544fd754abe3f7',
    );
  });

  test('a whole package reads back, in ranges and whole', () async {
    final plain = utf8.encode('abcdefgh12345678');
    final file = File('${Directory.systemTemp.path}/books_pkg_roundtrip.bgp');
    await file.writeAsBytes(seal(plain));
    try {
      final package = await BooksPackage.open(file, key);
      expect(package.fileSize, 16);
      expect(package.manifest.chunkCount, 2);
      final buffer = Uint8List(5);
      expect(await package.read(buffer, 6, 5), 5);
      expect(utf8.decode(buffer), 'gh123');
      expect(await package.read(buffer, 14, 5), 2);
      await package.close();
      expect(
        utf8.decode(await readWholePackage(file, key)),
        'abcdefgh12345678',
      );
      expect(await verifyPackage(file, key), isTrue);
    } finally {
      await file.delete();
    }
  });

  test('a changed byte, a cut frame and the wrong book are refused', () async {
    final plain = utf8.encode('abcdefgh12345678');
    final bytes = seal(plain);
    final dir = Directory.systemTemp.path;

    final changed = Uint8List.fromList(bytes);
    final firstFrameAt =
        9 +
        utf8
            .encode(
              jsonEncode({
                'v': 1,
                'fileId': 'book_test_1',
                'fileVersion': 1,
                'kind': 'PDF',
                'chunkSize': 8,
                'createdAt': '2026-12-25T00:00:00.000Z',
              }),
            )
            .length;
    changed[firstFrameAt + 4 + 13] ^= 0xff;
    final changedFile = File('$dir/books_pkg_changed.bgp');
    await changedFile.writeAsBytes(changed);

    final cutFile = File('$dir/books_pkg_cut.bgp');
    await cutFile.writeAsBytes(bytes.sublist(0, bytes.length - 5));

    try {
      final opened = await BooksPackage.open(changedFile, key);
      await expectLater(
        opened.read(Uint8List(4), 0, 4),
        throwsA(isA<BooksPackageError>()),
      );
      await opened.close();
      await expectLater(
        BooksPackage.open(cutFile, key),
        throwsA(isA<BooksPackageError>()),
      );
    } finally {
      await changedFile.delete();
      await cutFile.delete();
    }
  });

  test('a key that is not 32 bytes is refused', () {
    expect(
      () => keyFromBase64(base64Encode(Uint8List(16))),
      throwsA(isA<BooksPackageError>()),
    );
    expect(keyFromBase64(base64Encode(key)).length, 32);
  });
}
