part of '../../main.dart';

/// Every request the booking flow makes, over the API clients that already
/// exist. Nothing here invents an endpoint or a payload shape.
class BookingData {
  const BookingData(this.api);
  final AuthApi api;

  /// `GET /api/telemed/instant/species` — the bookable types, pet birds nested.
  Future<List<BookingSpecies>> loadSpecies() async {
    final data = await api.telemedRequest(
      'GET',
      '/api/telemed/instant/species',
    );
    return BookingSpecies.parseList(data['species']);
  }

  /// `GET /animals` — the owner's registered animals.
  Future<List<BookingAnimal>> loadAnimals() async {
    final data = await api.registryGet('/animals');
    return BookingAnimal.parseList(data['animals']);
  }

  /// `GET /api/telemed/instant/wallet`
  Future<num?> loadWalletBalance() async {
    final data = await api.telemedRequest('GET', '/api/telemed/instant/wallet');
    return data['balanceBdt'] as num?;
  }

  /// `GET /animal-catalog` — registerable species with their photo rule.
  Future<List<CatalogSpecies>> loadCatalog() async {
    final data = await api.registryGet('/animal-catalog');
    return CatalogSpecies.parseList(data['species']);
  }

  /// `GET /api/telemed/doctors/:id/slots`
  Future<BookingSlotSet> loadSlots(String doctorId) async {
    final data = await api.publicDoctorProfile(doctorId, slots: true);
    return BookingSlotSet.parse(data);
  }

  /// The animals this owner booked with most recently, newest first.
  Future<List<String>> loadRecentAnimalIds() async {
    final data = await api.telemedRequest('GET', '/api/telemed/instant/mine');
    final rows = data['consultations'] is List
        ? data['consultations'] as List
        : const [];
    final ids = <String>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final id = _bookingText(row['intakeAnimalId'], max: 80);
      if (id.isEmpty || ids.contains(id)) continue;
      ids.add(id);
      if (ids.length == 3) break;
    }
    return ids;
  }

  /// Uploads the picked photos, then registers the animal. Returns the new
  /// animal as the server stored it, so the picker shows server truth.
  Future<BookingAnimal> createAnimal(NewAnimalDraft draft) async {
    final photos = <Map<String, dynamic>>[];
    for (final entry in draft.photos.entries) {
      final mediaId = await api.uploadAnimalPhoto(
        entry.value.bytes,
        entry.value.mime,
      );
      photos.add({'angle': entry.key, 'mediaAssetId': mediaId});
    }
    final data = await api.createRegistryRecord('animals', {
      'speciesCode': draft.speciesCode,
      'name': draft.name,
      'sex': draft.sex,
      'photos': photos,
      if (draft.breedCode != null) 'breedCode': draft.breedCode,
      if (draft.breedNote != null) 'breedNote': draft.breedNote,
      if (draft.ageMonths != null) 'ageMonths': draft.ageMonths,
      if (draft.tagNumber != null) 'tagNumber': draft.tagNumber,
    });
    final animal = BookingAnimal.parse(data['animal']);
    if (animal == null) throw const FormatException('Invalid animal response.');
    return animal;
  }
}

/// The device photo picker is the same channel the registry screens use.
Future<PickedPhoto?> bookingPickPhoto() async {
  final result = await const MethodChannel('pranidoctor/photo')
      .invokeMapMethod<String, dynamic>('pick');
  if (result == null) return null;
  final bytes = result['bytes'];
  final mime = result['mime'];
  if (bytes is! Uint8List || mime is! String || bytes.isEmpty) {
    throw const FormatException('Unexpected photo payload.');
  }
  return PickedPhoto(bytes: bytes, mime: mime);
}
