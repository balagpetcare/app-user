import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/main.dart';

/// Cow and buffalo, goat and sheep each need their own picture: T7 was a farmer recognising the wrong
/// animal on a booking card.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every registry species has its own bundled picture', () async {
    const species = [
      'COW',
      'BUFFALO',
      'GOAT',
      'SHEEP',
      'CHICKEN',
      'DUCK',
      'DOG',
      'CAT',
      'RABBIT',
      'PET_BIRD',
      'REPTILE',
      'OTHER_PET',
    ];
    final paths = <String>{};
    for (final code in species) {
      final path = _artworkPath(bookingImageKey(code));
      expect(
        (await rootBundle.load(path)).lengthInBytes,
        greaterThan(0),
        reason: code,
      );
      paths.add(path);
    }
    expect(paths, hasLength(species.length));
  });

  test('buffalo and sheep do not fall back to the cow and goat pictures', () {
    expect(bookingImageKey('BUFFALO'), isNot(bookingImageKey('COW')));
    expect(bookingImageKey('SHEEP'), isNot(bookingImageKey('GOAT')));
    expect(bookingImageKey('buffalo'), 'buffalo');
    expect(bookingImageKey('SHEEP'), 'sheep');
  });
}

/// The asset path the discovery and booking screens build for an artwork key, mirroring
/// `_animalArtworkPath` in doctor_discovery.dart (which is library-private and so not importable here).
const _categoryKeys = {
  'dog',
  'cat',
  'rabbit',
  'bird',
  'reptile',
  'other_pet',
  'cow',
  'buffalo',
  'goat',
  'sheep',
  'chicken',
  'duck',
};
String _artworkPath(String key) {
  if (_categoryKeys.contains(key))
    return 'assets/images/animals/category_${key}_photo.webp';
  if (key.startsWith('bird_')) return 'assets/images/animals/${key}_photo.webp';
  return 'assets/images/animals/$key.png';
}
