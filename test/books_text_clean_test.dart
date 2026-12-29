import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Q3: catches text that was imported as raw bytes (a UTF-8 string read as Latin-1), which shows on a
/// phone as `à¦ªà¦¾à¦¤à¦¾` instead of `পাতা`. The patterns are built from code points so this file can never
/// match itself.
void main() {
  test('lib and test hold no wrongly encoded Bengali or punctuation', () {
    final patterns = <String>[
      String.fromCharCodes([
        0x00E0,
        0x00A6,
      ]), // à¦ — a Bengali letter read as Latin-1
      String.fromCharCodes([0x00C3]), // Ã — another Latin-1 misread
      String.fromCharCodes([0x00C2, 0x00B7]), // Â· — a middle dot misread
      String.fromCharCodes([0x00E2, 0x20AC]), // â€ — an en dash / quote misread
      String.fromCharCodes([
        0x00EF,
        0x00BF,
        0x00BD,
      ]), // ï¿½ — the replacement character
    ];
    final offenders = <String>[];
    for (final dir in ['lib', 'test']) {
      final root = Directory(dir);
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        for (final pattern in patterns) {
          if (text.contains(pattern))
            offenders.add(
              '${entity.path}: ${pattern.codeUnits.length} bad run',
            );
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Wrongly encoded text: ${offenders.join(' | ')}',
    );
  });
}
