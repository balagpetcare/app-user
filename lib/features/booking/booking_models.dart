part of '../../main.dart';

/// Labels come from the server. Nothing here is allowed to grow a row that
/// makes the layout unusable, so every parsed string is capped.
const int _bookingMaxLabel = 120;
const int _bookingMaxRows = 400;
const int _bookingMaxChildren = 60;

String _bookingText(Object? value, {int max = _bookingMaxLabel}) {
  if (value is! String) return '';
  final trimmed = value.trim();
  return trimmed.length <= max ? trimmed : trimmed.substring(0, max);
}

String? _bookingOptionalText(Object? value, {int max = _bookingMaxLabel}) {
  final text = _bookingText(value, max: max);
  return text.isEmpty ? null : text;
}

double? _bookingNumber(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value is String ? value.trim() : '');

int? _bookingInt(Object? value) {
  final number = _bookingNumber(value);
  if (number == null || !number.isFinite) return null;
  return number.round();
}

/// One bookable animal type: a row of `GET /api/telemed/instant/species`.
/// Pet birds arrive as `children` of the `PET_BIRD` row.
class BookingSpecies {
  const BookingSpecies({
    required this.code,
    required this.bookingSpecies,
    required this.group,
    required this.imageKey,
    required this.labelBn,
    required this.labelEn,
    this.children = const [],
  });

  final String code;

  /// The scope the doctor is approved for (`cow`, `hen`, `bird`, …).
  final String bookingSpecies;

  /// `FARM` or `PET`.
  final String group;
  final String imageKey;
  final String labelBn;
  final String labelEn;
  final List<BookingSpecies> children;

  bool get isPet => group == 'PET';
  bool get isBird => bookingSpecies == 'bird';
  bool get hasChildren => children.isNotEmpty;

  String label(AppLanguage language) => language == AppLanguage.english
      ? (labelEn.isEmpty ? code : labelEn)
      : (labelBn.isEmpty ? code : labelBn);

  static BookingSpecies? parse(Object? value) {
    if (value is! Map) return null;
    final code = _bookingText(value['code'], max: 60);
    if (code.isEmpty) return null;
    final group = _bookingText(value['group'], max: 12).toUpperCase();
    final children = <BookingSpecies>[];
    final rawChildren = value['children'];
    if (rawChildren is List) {
      for (final child in rawChildren.take(_bookingMaxChildren)) {
        final parsed = parse(child);
        if (parsed != null) children.add(parsed);
      }
    }
    return BookingSpecies(
      code: code,
      bookingSpecies: _bookingText(value['bookingSpecies'], max: 40).isEmpty
          ? code.toLowerCase()
          : _bookingText(value['bookingSpecies'], max: 40),
      group: group == 'PET' ? 'PET' : 'FARM',
      imageKey: _bookingText(value['imageKey'], max: 60),
      labelBn: _bookingText(value['labelBn']),
      labelEn: _bookingText(value['labelEn']),
      children: children,
    );
  }

  static List<BookingSpecies> parseList(Object? value) {
    if (value is! List) return const [];
    return value
        .take(_bookingMaxRows)
        .map(parse)
        .whereType<BookingSpecies>()
        .toList(growable: false);
  }

  /// Flat view of every bookable type, birds included.
  List<BookingSpecies> flatten() => [this, ...children];
}

/// One registered animal, or a species chosen before registering one.
class BookingAnimal {
  const BookingAnimal({
    required this.speciesCode,
    required this.bookingSpecies,
    required this.imageKey,
    required this.speciesLabelBn,
    required this.speciesLabelEn,
    this.id,
    this.name,
    this.breedLabelBn,
    this.breedLabelEn,
    this.breedNote,
    this.sex = 'UNKNOWN',
    this.ageMonths,
    this.tagNumber,
    this.photoPath,
  });

  /// A species picked in discovery before any animal was registered.
  factory BookingAnimal.species(BookingSpecies species, AppLanguage language) =>
      BookingAnimal(
        speciesCode: species.code,
        bookingSpecies: species.bookingSpecies,
        imageKey: species.imageKey,
        speciesLabelBn: species.labelBn,
        speciesLabelEn: species.labelEn,
        name: null,
      );

  /// `id` is null until the animal is registered.
  final String? id;
  final String? name;
  final String speciesCode;
  final String bookingSpecies;
  final String imageKey;
  final String speciesLabelBn;
  final String speciesLabelEn;
  final String? breedLabelBn;
  final String? breedLabelEn;
  final String? breedNote;
  final String sex;
  final int? ageMonths;
  final String? tagNumber;

  /// Authenticated media path (`/api/mobile/uploads/<id>`), never absolute.
  final String? photoPath;

  bool get registered => id != null && id!.isNotEmpty;
  bool get hasName => (name?.trim().isNotEmpty ?? false);

  String speciesLabel(AppLanguage language) => language == AppLanguage.english
      ? (speciesLabelEn.isEmpty ? speciesCode : speciesLabelEn)
      : (speciesLabelBn.isEmpty ? speciesCode : speciesLabelBn);

  String? breedLabel(AppLanguage language) {
    final named = language == AppLanguage.english ? breedLabelEn : breedLabelBn;
    if (named != null && named.isNotEmpty) return named;
    return breedNote;
  }

  /// `গরু · হলস্টেইন ফ্রিজিয়ান ক্রস` — species first, then breed when known.
  String typeLine(AppLanguage language) {
    final breed = breedLabel(language);
    return breed == null
        ? speciesLabel(language)
        : '${speciesLabel(language)} · $breed';
  }

  /// `৩০ মাস · স্ত্রী` — what the card says under the breed.
  String ageAndSex(AppLanguage language) {
    final months = ageMonths;
    if (months == null) {
      return bookingSexLabel(sex, language == AppLanguage.english);
    }
    return '${bookingAgeLabel(months, language == AppLanguage.english)} · '
        '${bookingSexLabel(sex, language == AppLanguage.english)}';
  }

  /// `গরু · স্ত্রী · ৩০ মাস · ট্যাগ ১০২` — the picker row.
  ///
  /// The breed is left out on purpose: it is the longest part of the line and
  /// most owners keep one breed per species, so it pushed the tag onto a
  /// second line without telling the operator anything the row did not. The
  /// sheet card has less room still and drops the tag with `withTag: false`;
  /// rows that already sit under a species heading drop the species the same
  /// way with `withSpecies: false`.
  String metaLine(
    AppLanguage language, {
    bool withTag = true,
    bool withSpecies = true,
  }) {
    final english = language == AppLanguage.english;
    final parts = <String>[
      if (withSpecies) speciesLabel(language),
      bookingSexLabel(sex, english),
    ];
    if (ageMonths != null) parts.add(bookingAgeLabel(ageMonths, english));
    final tag = tagNumber;
    if (withTag && tag != null) {
      parts.add(english ? 'Tag $tag' : 'ট্যাগ ${_numLabel(tag, false)}');
    }
    return parts.join(' · ');
  }

  static BookingAnimal? parse(Object? value) {
    if (value is! Map) return null;
    final id = _bookingText(value['id'], max: 80);
    if (id.isEmpty) return null;
    final species = value['species'] is Map
        ? Map<String, dynamic>.from(value['species'] as Map)
        : const <String, dynamic>{};
    final breed = value['breed'] is Map
        ? Map<String, dynamic>.from(value['breed'] as Map)
        : const <String, dynamic>{};
    final speciesCode = _bookingText(species['code'], max: 40);
    if (speciesCode.isEmpty) return null;
    final photos = value['photos'] is List ? value['photos'] as List : const [];
    String? photoPath;
    for (final photo in photos) {
      if (photo is! Map) continue;
      final url = _bookingText(photo['url'], max: 200);
      if (url.isNotEmpty) {
        photoPath = url;
        break;
      }
    }
    photoPath ??= _bookingOptionalText(value['photoUrl'], max: 200);
    if (photoPath != null && !photoPath.startsWith('/api/mobile/uploads/')) {
      photoPath = null;
    }
    return BookingAnimal(
      id: id,
      name: _bookingOptionalText(value['name'], max: 60),
      speciesCode: speciesCode,
      bookingSpecies: speciesCode.toLowerCase(),
      imageKey: bookingImageKey(speciesCode),
      speciesLabelBn: _bookingText(species['labelBn']),
      speciesLabelEn: _bookingText(species['labelEn']),
      breedLabelBn: _bookingOptionalText(breed['labelBn']),
      breedLabelEn: _bookingOptionalText(breed['labelEn']),
      breedNote: _bookingOptionalText(value['breedNote'], max: 60),
      sex: _bookingText(value['sex'], max: 10).toUpperCase(),
      ageMonths: _bookingInt(value['ageMonths']),
      tagNumber: _bookingOptionalText(value['tagNumber'], max: 40),
      photoPath: photoPath,
    );
  }

  static List<BookingAnimal> parseList(Object? value) {
    if (value is! List) return const [];
    return value
        .take(_bookingMaxRows)
        .map(parse)
        .whereType<BookingAnimal>()
        .toList();
  }
}

/// The placeholder art key for a registry species code.
String bookingImageKey(String speciesCode) =>
    switch (speciesCode.toUpperCase()) {
      'COW' => 'cow',
      'BUFFALO' => 'buffalo',
      'GOAT' => 'goat',
      'SHEEP' => 'sheep',
      'CHICKEN' => 'chicken',
      'DUCK' => 'duck',
      'DOG' => 'dog',
      'CAT' => 'cat',
      'RABBIT' => 'rabbit',
      'PET_BIRD' => 'bird',
      'REPTILE' => 'reptile',
      'OTHER_PET' => 'other_pet',
      _ => 'other_pet',
    };

/// One breed of a catalog species.
class CatalogBreed {
  const CatalogBreed({
    required this.code,
    required this.labelBn,
    required this.labelEn,
  });
  final String code;
  final String labelBn;
  final String labelEn;

  String label(AppLanguage language) => language == AppLanguage.english
      ? (labelEn.isEmpty ? code : labelEn)
      : (labelBn.isEmpty ? code : labelBn);

  static CatalogBreed? parse(Object? value) {
    if (value is! Map) return null;
    final code = _bookingText(value['code'], max: 40);
    if (code.isEmpty) return null;
    return CatalogBreed(
      code: code,
      labelBn: _bookingText(value['labelBn']),
      labelEn: _bookingText(value['labelEn']),
    );
  }
}

/// One species of `GET /animal-catalog`: what can actually be registered, plus
/// the photo rule the registry enforces before it accepts the animal.
class CatalogSpecies {
  const CatalogSpecies({
    required this.code,
    required this.kind,
    required this.labelBn,
    required this.labelEn,
    required this.minPhotos,
    required this.requiredAngles,
    this.breeds = const [],
  });

  final String code;

  /// `LARGE` or `PET`.
  final String kind;
  final String labelBn;
  final String labelEn;
  final int minPhotos;
  final List<String> requiredAngles;
  final List<CatalogBreed> breeds;

  bool get isPet => kind == 'PET';

  String label(AppLanguage language) => language == AppLanguage.english
      ? (labelEn.isEmpty ? code : labelEn)
      : (labelBn.isEmpty ? code : labelBn);

  /// The angles the registry demands, or a single unlabeled slot when the
  /// species only requires a minimum count.
  List<String> get photoAngles =>
      requiredAngles.isNotEmpty ? requiredAngles : const ['OTHER'];

  static CatalogSpecies? parse(Object? value) {
    if (value is! Map) return null;
    final code = _bookingText(value['code'], max: 40);
    if (code.isEmpty) return null;
    final angles = <String>[];
    final rawAngles = value['requiredAngles'];
    if (rawAngles is List) {
      for (final angle in rawAngles.take(8)) {
        final text = _bookingText(angle, max: 10).toUpperCase();
        if (text.isNotEmpty) angles.add(text);
      }
    }
    final breeds = <CatalogBreed>[];
    final rawBreeds = value['breeds'];
    if (rawBreeds is List) {
      for (final breed in rawBreeds.take(_bookingMaxChildren)) {
        final parsed = CatalogBreed.parse(breed);
        if (parsed != null) breeds.add(parsed);
      }
    }
    final minPhotos = _bookingInt(value['minPhotos']) ?? 0;
    return CatalogSpecies(
      code: code,
      kind: _bookingText(value['kind'], max: 10).toUpperCase() == 'PET'
          ? 'PET'
          : 'LARGE',
      labelBn: _bookingText(value['labelBn']),
      labelEn: _bookingText(value['labelEn']),
      minPhotos: minPhotos < 0 ? 0 : minPhotos,
      requiredAngles: angles,
      breeds: breeds,
    );
  }

  static List<CatalogSpecies> parseList(Object? value) {
    if (value is! List) return const [];
    return value
        .take(_bookingMaxRows)
        .map(parse)
        .whereType<CatalogSpecies>()
        .toList();
  }
}

/// `GET /api/telemed/doctors/:id/slots`.
class BookingSlotSet {
  const BookingSlotSet({
    required this.slotMinutes,
    required this.free,
    required this.taken,
  });

  static const empty = BookingSlotSet(slotMinutes: 20, free: [], taken: []);

  final int slotMinutes;

  /// UTC instants the doctor is free. The UI shifts them to Dhaka time.
  final List<DateTime> free;

  /// UTC instants already booked by someone else.
  final List<DateTime> taken;

  static BookingSlotSet parse(Map<String, dynamic> data) {
    final minutes = _bookingInt(data['slotMinutes']);
    final free = <DateTime>[];
    final rawSlots = data['slots'];
    if (rawSlots is List) {
      for (final slot in rawSlots.take(_bookingMaxRows)) {
        final at = DateTime.tryParse(_bookingText(slot, max: 40));
        if (at != null) free.add(at.toUtc());
      }
    }
    final taken = <DateTime>[];
    final rawTaken = data['takenSlots'];
    if (rawTaken is List) {
      for (final slot in rawTaken.take(_bookingMaxRows)) {
        final start = slot is Map
            ? DateTime.tryParse(_bookingText(slot['start'], max: 40))
            : null;
        if (start != null) taken.add(start.toUtc());
      }
    }
    free.sort();
    taken.sort();
    return BookingSlotSet(
      slotMinutes: minutes != null && minutes > 0 ? minutes : 20,
      free: free,
      taken: taken,
    );
  }
}

/// What the add-animal flow collected, ready for `POST /animals`.
class NewAnimalDraft {
  const NewAnimalDraft({
    required this.speciesCode,
    required this.name,
    required this.sex,
    this.breedCode,
    this.breedNote,
    this.ageMonths,
    this.tagNumber,
    this.photos = const {},
  });

  final String speciesCode;
  final String? breedCode;
  final String? breedNote;
  final String name;
  final String sex;
  final int? ageMonths;
  final String? tagNumber;

  /// Photo angle to picked bytes, uploaded on save.
  final Map<String, PickedPhoto> photos;
}

/// A photo the device picker handed back, before upload.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.mime});
  final Uint8List bytes;
  final String mime;
}

/// Search across the name, the tag and both breed labels, in both languages.
bool bookingAnimalMatches(BookingAnimal animal, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final haystack = [
    animal.name,
    animal.tagNumber,
    animal.breedNote,
    animal.breedLabelBn,
    animal.breedLabelEn,
    animal.speciesLabelBn,
    animal.speciesLabelEn,
    animal.speciesCode,
  ].whereType<String>().join(' ').toLowerCase();
  return haystack.contains(needle);
}

/// One species bucket of the full-screen picker.
class BookingAnimalGroup {
  const BookingAnimalGroup({
    required this.code,
    required this.labelBn,
    required this.labelEn,
    required this.animals,
  });
  final String code;
  final String labelBn;
  final String labelEn;
  final List<BookingAnimal> animals;

  String label(AppLanguage language) => language == AppLanguage.english
      ? (labelEn.isEmpty ? code : labelEn)
      : (labelBn.isEmpty ? code : labelBn);
}

/// Groups the owner's animals by species in catalog order, sorted by name
/// inside each group. `only` narrows the result to one species code.
List<BookingAnimalGroup> bookingAnimalGroups(
  List<BookingAnimal> animals,
  List<BookingSpecies> species, {
  String? only,
}) {
  final order = <String, int>{};
  final labels = <String, (String, String)>{};
  for (final entry in species) {
    for (final row in entry.flatten()) {
      order.putIfAbsent(row.code, () => order.length);
      labels.putIfAbsent(row.code, () => (row.labelBn, row.labelEn));
    }
  }
  final buckets = <String, List<BookingAnimal>>{};
  for (final animal in animals) {
    if (only != null && animal.speciesCode != only) continue;
    buckets.putIfAbsent(animal.speciesCode, () => []).add(animal);
  }
  final groups = buckets.entries.map((entry) {
    final rows = [...entry.value]
      ..sort(
        (a, b) => (a.name ?? a.speciesLabelBn).toLowerCase().compareTo(
          (b.name ?? b.speciesLabelBn).toLowerCase(),
        ),
      );
    final label = labels[entry.key] ?? ('', '');
    return BookingAnimalGroup(
      code: entry.key,
      labelBn: label.$1,
      labelEn: label.$2,
      animals: rows,
    );
  }).toList();
  groups.sort((a, b) {
    final left = order[a.code] ?? order.length + 1;
    final right = order[b.code] ?? order.length + 1;
    if (left != right) return left.compareTo(right);
    return a.code.compareTo(b.code);
  });
  return groups;
}

/// Species code to how many of the owner's animals carry it, in catalog order.
Map<String, int> bookingSpeciesCounts(
  List<BookingAnimal> animals,
  List<BookingSpecies> species,
) {
  final counts = <String, int>{};
  for (final group in bookingAnimalGroups(animals, species)) {
    counts[group.code] = group.animals.length;
  }
  return counts;
}
