import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import '../../pd_ui/pd_ui.dart';
import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../state/shop_state.dart';
import '../widgets/shop_format.dart';
import '../widgets/shop_ui.dart';
import 'shop_nav.dart';

/// S14 — the delivery addresses: list, add, edit, delete, and choose one. In pick mode the page
/// returns the chosen id to the screen that asked for it, and a new address comes back with it.
class ShopAddressesPage extends StatefulWidget {
  const ShopAddressesPage({this.pickOnly = false, super.key});

  final bool pickOnly;

  @override
  State<ShopAddressesPage> createState() => _ShopAddressesPageState();
}

class _ShopAddressesPageState extends State<ShopAddressesPage> {
  ShopLoad<List<ShopAddress>>? _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load ??= ShopLoad(ShopScope.of(context).source.addresses);
    _load!.run();
  }

  @override
  void dispose() {
    _load?.dispose();
    super.dispose();
  }

  Future<void> _edit([ShopAddress? existing]) async {
    final session = ShopScope.read(context);
    if (!await ShopNav.requireSignIn(context)) return;
    if (!mounted) return;
    final saved = await Navigator.of(context).push<ShopAddress>(
      MaterialPageRoute(
        builder: (_) => ShopScope(
          session: session,
          child: ShopAddressFormPage(existing: existing),
        ),
      ),
    );
    if (saved == null || !mounted) return;
    if (widget.pickOnly && existing == null) {
      // F9: an address added from the checkout comes straight back with the order.
      Navigator.of(context).pop(saved.id);
      return;
    }
    await _load!.run();
  }

  Future<void> _delete(ShopAddress address) async {
    final session = ShopScope.read(context);
    final text = session.text;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('ঠিকানাটি মুছবেন?', 'Delete this address?')),
        content: Text(address.fullLine),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text('থাক', 'Keep')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text('মুছুন', 'Delete')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final ok = await shopGuard(
      context,
      () => session.source.deleteAddress(address.id),
    );
    if (ok) await _load!.run();
  }

  Future<void> _makeDefault(ShopAddress address) async {
    final session = ShopScope.read(context);
    final ok = await shopGuard(
      context,
      () => session.source.makeAddressDefault(address.id),
    );
    if (ok) await _load!.run();
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    final theme = Theme.of(context);
    final load = _load!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickOnly
              ? text('ঠিকানা বেছে নিন', 'Choose an address')
              : text('আমার ঠিকানা', 'My addresses'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: Text(text('নতুন ঠিকানা', 'New address')),
      ),
      body: ShopLoadView<List<ShopAddress>>(
        load: load,
        text: text,
        onRefresh: load.run,
        builder: (context, rows) {
          if (rows.isEmpty) {
            return Center(
              child: ShopEmptyState(
                icon: Icons.location_off_outlined,
                title: text('এখনো কোনো ঠিকানা নেই', 'No address yet'),
                body: text(
                  'ডেলিভারির জন্য একটি ঠিকানা যোগ করুন।',
                  'Add an address for delivery.',
                ),
                actionLabel: text('ঠিকানা যোগ করুন', 'Add an address'),
                onAction: () => _edit(),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              ShopSpace.gutter,
              ShopSpace.md,
              ShopSpace.gutter,
              96,
            ),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: ShopSpace.md),
            itemBuilder: (context, index) {
              final address = rows[index];
              return Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
                  side: BorderSide(
                    color: address.isDefault
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: InkWell(
                  onTap: widget.pickOnly
                      ? () => Navigator.of(context).pop(address.id)
                      : null,
                  borderRadius: BorderRadius.circular(ShopSpace.cardRadius),
                  child: Padding(
                    padding: const EdgeInsets.all(ShopSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                address.recipientName,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            if (address.isDefault)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: ShopSpace.sm,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  text('প্রধান', 'Main'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          address.phoneMasked,
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          address.fullLine,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (!widget.pickOnly)
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => _edit(address),
                                child: Text(text('বদলান', 'Edit')),
                              ),
                              TextButton(
                                onPressed: () => _delete(address),
                                child: Text(text('মুছুন', 'Delete')),
                              ),
                              if (!address.isDefault)
                                TextButton(
                                  onPressed: () => _makeDefault(address),
                                  child: Text(text('প্রধান করুন', 'Make main')),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// The two city corporations a Dhaka address can be in, with their ward counts (F4). The same
/// figures the server checks against.
class _City {
  const _City(this.key, this.nameBn, this.nameEn, this.wards);

  final String key;
  final String nameBn;
  final String nameEn;
  final int wards;
}

const List<_City> _cities = [
  _City('dhaka-north', 'ঢাকা উত্তর সিটি', 'Dhaka North City', 54),
  _City('dhaka-south', 'ঢাকা দক্ষিণ সিটি', 'Dhaka South City', 75),
];

/// A city corporation is offered inside the upazila list under this id prefix, so the third select
/// holds both kinds of choice without a second model.
const String _cityPrefix = 'city:';

_City? _cityFor(String? key) {
  for (final city in _cities) {
    if (city.key == key) return city;
  }
  return null;
}

bool _isDhaka(ShopArea? district) =>
    district != null &&
    (district.nameBn.trim() == 'ঢাকা' ||
        district.nameEn.trim().toLowerCase() == 'dhaka');

/// Bengali digits as English, so a ward typed in either script reads the same (F4, F8).
String _englishDigits(String text) => text.replaceAllMapped(
  RegExp('[০-৯]'),
  (match) => '${match[0]!.codeUnitAt(0) - 0x09E6}',
);

/// F1/F2 — the add and edit form as its own route: title, fields in the picture's order, the save
/// button fixed at the bottom, and a question before unsaved typing is lost.
class ShopAddressFormPage extends StatefulWidget {
  const ShopAddressFormPage({this.existing, super.key});

  final ShopAddress? existing;

  @override
  State<ShopAddressFormPage> createState() => _ShopAddressFormPageState();
}

class _ShopAddressFormPageState extends State<ShopAddressFormPage> {
  static const MethodChannel _location = MethodChannel(
    'pranidoctor/service-location',
  );

  final _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.recipientName ?? '',
  );
  final _phone = TextEditingController();
  late final TextEditingController _area = TextEditingController(
    text: widget.existing?.areaText ?? '',
  );
  late final TextEditingController _line = TextEditingController(
    text: widget.existing?.addressLine ?? '',
  );
  late final TextEditingController _ward = TextEditingController(
    text: widget.existing?.wardNo ?? '',
  );

  ShopArea? _division;
  ShopArea? _district;
  ShopArea? _upazila;
  String? _city;
  String? _divisionError;
  String? _districtError;
  String? _upazilaError;

  bool _isDefault = false;
  bool _saving = false;
  bool _locating = false;
  bool _dirty = false;

  String? _locationNote;
  bool _locationOk = false;
  double? _latitude;
  double? _longitude;
  double? _accuracyM;
  DateTime? _takenAt;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _isDefault = existing?.isDefault ?? false;
    if (existing != null) {
      // The ids are kept as they were, so saving an untouched address still sends them.
      _division = _seed(existing.divisionId);
      _district = _seed(existing.districtId);
      _upazila = _seed(existing.upazilaId);
      _city = existing.cityCorporation;
      _latitude = existing.latitude;
      _longitude = existing.longitude;
      unawaited(_restoreNames(existing));
    }
    for (final controller in [_name, _phone, _area, _line, _ward]) {
      controller.addListener(_markDirty);
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _phone, _area, _line, _ward]) {
      controller
        ..removeListener(_markDirty)
        ..dispose();
    }
    super.dispose();
  }

  static ShopArea? _seed(String? id) => id == null || id.isEmpty
      ? null
      : ShopArea(id: id, nameBn: '', nameEn: '');

  void _markDirty() {
    if (_dirty) return;
    setState(() => _dirty = true);
  }

  /// The fields show names, but an address only stores ids, so an edited address asks for the three
  /// lists once to put the names back. A failure leaves the ids in place and the customer may pick.
  Future<void> _restoreNames(ShopAddress existing) async {
    final source = ShopScope.read(context).source;
    Future<ShopArea?> find(String level, String? parentId, String? id) async {
      if (id == null || id.isEmpty) return null;
      final rows = await source.areas(level, parentId: parentId);
      for (final row in rows) {
        if (row.id == id) return row;
      }
      return null;
    }

    try {
      final division = await find('division', null, existing.divisionId);
      if (!mounted) return;
      if (division != null) setState(() => _division = division);
      final district = await find(
        'district',
        existing.divisionId,
        existing.districtId,
      );
      if (!mounted) return;
      if (district != null) setState(() => _district = district);
      final upazila = await find(
        'upazila',
        existing.districtId,
        existing.upazilaId,
      );
      if (!mounted) return;
      if (upazila != null) setState(() => _upazila = upazila);
    } catch (_) {
      // Names are decoration here; the ids already on the form are what the save sends.
    }
  }

  Future<ShopArea?> _openSheet({
    required String title,
    required Future<List<ShopArea>> Function() load,
    String? selectedId,
  }) => showModalBottomSheet<ShopArea>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _AreaSheet(title: title, load: load, selectedId: selectedId),
  );

  Future<void> _pickDivision() async {
    final source = ShopScope.read(context).source;
    final picked = await _openSheet(
      title: ShopScope.read(context)
          .text('বিভাগ বেছে নিন', 'Choose the division'),
      load: () => source.areas('division'),
      selectedId: _division?.id,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _division = picked;
      _district = null;
      _upazila = null;
      _city = null;
      _ward.clear();
      _divisionError = null;
      _districtError = null;
      _upazilaError = null;
      _dirty = true;
    });
  }

  Future<void> _pickDistrict() async {
    final text = ShopScope.read(context).text;
    final division = _division;
    if (division == null) return;
    final source = ShopScope.read(context).source;
    final picked = await _openSheet(
      title: text('জেলা বেছে নিন', 'Choose the district'),
      load: () => source.areas('district', parentId: division.id),
      selectedId: _district?.id,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _district = picked;
      _upazila = null;
      _city = null;
      _ward.clear();
      _districtError = null;
      _upazilaError = null;
      _dirty = true;
    });
  }

  Future<List<ShopArea>> _upazilaChoices() async {
    final source = ShopScope.read(context).source;
    final district = _district;
    if (district == null) return const [];
    final rows = await source.areas('upazila', parentId: district.id);
    if (!_isDhaka(district)) return rows;
    return [
      for (final city in _cities)
        ShopArea(
          id: '$_cityPrefix${city.key}',
          nameBn: city.nameBn,
          nameEn: city.nameEn,
        ),
      ...rows,
    ];
  }

  Future<void> _pickUpazila() async {
    final text = ShopScope.read(context).text;
    if (_district == null) return;
    final picked = await _openSheet(
      title: text('উপজেলা বা সিটি বেছে নিন', 'Choose the upazila or city'),
      load: _upazilaChoices,
      selectedId: _city == null ? _upazila?.id : '$_cityPrefix$_city',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _upazilaError = null;
      _dirty = true;
      if (picked.id.startsWith(_cityPrefix)) {
        _city = picked.id.substring(_cityPrefix.length);
        _upazila = null;
      } else {
        _city = null;
        _upazila = picked;
        _ward.clear();
      }
    });
  }

  String? get _upazilaValue {
    final city = _cityFor(_city);
    if (city != null)
      return ShopScope.read(context).bengali ? city.nameBn : city.nameEn;
    final upazila = _upazila;
    if (upazila == null) return null;
    final name = upazila.name(ShopScope.read(context).bengali).trim();
    return name.isEmpty ? null : name;
  }

  String? get _divisionValue {
    final name = _division?.name(ShopScope.read(context).bengali).trim();
    return name == null || name.isEmpty ? null : name;
  }

  String? get _districtValue {
    final name = _district?.name(ShopScope.read(context).bengali).trim();
    return name == null || name.isEmpty ? null : name;
  }

  /// F5: the position is asked for only on this tap, and every failure has its own sentence. The
  /// form stays usable without it.
  Future<void> _takeLocation() async {
    final text = ShopScope.read(context).text;
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    try {
      final point = jsonOf(await _location.invokeMethod<dynamic>('current'));
      final lat = numOrNull(point?['lat']);
      final lng = numOrNull(point?['lng']);
      if (lat == null || lng == null) {
        throw const FormatException('No position in the reply.');
      }
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationOk = true;
        _latitude = lat;
        _longitude = lng;
        _accuracyM = numOrNull(point?['accuracyM']);
        _takenAt = DateTime.now();
        _dirty = true;
        _locationNote = text(
          'অবস্থান নেওয়া হয়েছে। নিচের এলাকা মিলিয়ে নিন।',
          'Location taken. Match the area below.',
        );
      });
      // F6: the server says whether the position can fill the area. It has no coordinates for the
      // upazilas today, so it answers nothing; the position is kept on the form regardless and the
      // customer chooses the area. No ward is ever filled in.
      try {
        await ShopScope.read(context).source.nearestAreas(lat, lng);
      } catch (_) {
        // The position is already on the form; a failed lookup changes nothing the customer sees.
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationOk = false;
        _locationNote = _locationFailure(error.code, text);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationOk = false;
        _locationNote = text(
          'অবস্থান নেওয়া গেল না। নিচের এলাকা নিজে বেছে নিন।',
          'The location could not be read. Choose the area below yourself.',
        );
      });
    }
  }

  String _locationFailure(String? code, ShopText text) => switch (code) {
    'LOCATION_DENIED' => text(
      'অবস্থানের অনুমতি দেওয়া হয়নি। অনুমতি দিয়ে আবার চেষ্টা করুন, অথবা নিচের এলাকা নিজে বেছে নিন।',
      'Location permission was refused. Allow it and try again, or choose the area below.',
    ),
    'LOCATION_DISABLED' => text(
      'ফোনের লোকেশন বন্ধ আছে। চালু করে আবার চেষ্টা করুন, অথবা নিচের এলাকা নিজে বেছে নিন।',
      'The phone’s location is off. Turn it on and try again, or choose the area below.',
    ),
    'LOCATION_TIMEOUT' => text(
      'অবস্থান পেতে দেরি হচ্ছে। খোলা জায়গায় গিয়ে আবার চেষ্টা করুন, অথবা এলাকা নিজে বেছে নিন।',
      'The position is taking too long. Try again in the open, or choose the area yourself.',
    ),
    'LOCATION_BUSY' => text(
      'অবস্থান এখন ব্যস্ত আছে। একটু পরে আবার চেষ্টা করুন।',
      'The location is busy right now. Try again in a moment.',
    ),
    'LOCATION_UNAVAILABLE' => text(
      'এই ফোনে অবস্থান পাওয়া যাচ্ছে না। নিচের এলাকা নিজে বেছে নিন।',
      'This phone cannot give a position. Choose the area below yourself.',
    ),
    _ => text(
      'অবস্থান নেওয়া গেল না। নিচের এলাকা নিজে বেছে নিন।',
      'The location could not be taken. Choose the area below yourself.',
    ),
  };

  String _wardDigits() =>
      _englishDigits(_ward.text).trim().replaceFirst(RegExp(r'^0+(?=\d)'), '');

  Future<void> _save() async {
    final session = ShopScope.read(context);
    final text = session.text;
    final formOk = _form.currentState?.validate() ?? false;
    final noDivision = _division == null;
    final noDistrict = _district == null;
    final noUpazila = _city == null && _upazila == null;
    setState(() {
      _divisionError = noDivision
          ? text('বিভাগ বেছে নিন।', 'Choose the division.')
          : null;
      _districtError = noDistrict
          ? text('জেলা বেছে নিন।', 'Choose the district.')
          : null;
      _upazilaError = noUpazila
          ? text('উপজেলা বা সিটি বেছে নিন।', 'Choose the upazila or city.')
          : null;
    });
    if (!formOk || noDivision || noDistrict || noUpazila) return;

    setState(() => _saving = true);
    try {
      final saved = await session.source.saveAddressAt(
        id: widget.existing?.id,
        recipientName: _name.text.trim(),
        phone: _englishDigits(_phone.text).replaceAll(RegExp(r'[\s-]'), ''),
        divisionId: _division!.id,
        districtId: _district!.id,
        upazilaId: _city == null ? _upazila?.id : null,
        cityCorporation: _city,
        wardNo: _city == null ? null : _wardDigits(),
        areaText: _area.text.trim(),
        addressLine: _line.text.trim(),
        isDefault: _isDefault,
        latitude: _latitude,
        longitude: _longitude,
        accuracyM: _accuracyM,
        locationTakenAt: _takenAt,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final failure = ShopFailure.from(error);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(session.bengali ? failure.bn : failure.en),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _askToLeave(bool didPop) async {
    if (didPop) return;
    final text = ShopScope.read(context).text;
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('লেখাটি মুছে যাবে', 'Your typing will be lost')),
        content: Text(
          text(
            'এখন ফিরে গেলে যা লিখেছেন তা থাকবে না।',
            'Going back now discards what you have typed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text('থাক', 'Stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text('চলে যান', 'Leave')),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  @override
  Widget build(BuildContext context) {
    final session = ShopScope.of(context);
    final text = session.text;
    final city = _cityFor(_city);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _askToLeave(didPop),
      child: PdPage(
        title: _editing
            ? text('ঠিকানা বদলান', 'Change the address')
            : text('নতুন ঠিকানা', 'New address'),
        onBack: () => _askToLeave(false),
        footer: PdStickyFooter(
          child: PdButton(
            label: text('ঠিকানা রাখুন', 'Save the address'),
            busy: _saving,
            expand: true,
            onPressed: _saving ? null : _save,
          ),
        ),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PdButton(
                  label: _locating
                      ? text('অবস্থান নেওয়া হচ্ছে…', 'Taking the position…')
                      : text(
                          'আমার এখনকার অবস্থান নিন',
                          'Use my current location',
                        ),
                  icon: Icons.my_location_rounded,
                  kind: PdButtonKind.outline,
                  expand: true,
                  busy: _locating,
                  onPressed: _locating ? null : _takeLocation,
                ),
                const SizedBox(height: 8),
                if (_locationNote == null)
                  Text(
                    text(
                      'অবস্থান দিলে ডেলিভারির লোক সহজে পৌঁছাতে পারবেন।',
                      'A position helps the delivery person find you.',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _locationOk
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: _locationOk
                            ? PdColors.primary
                            : PdColors.errorInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _locationNote!,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: _locationOk
                                ? PdColors.primary
                                : PdColors.errorInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                _field(
                  text('কে মাল বুঝে নেবেন?', 'Who receives it?'),
                  TextFormField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: _pdInput(text('নাম লিখুন', 'Type the name')),
                    validator: (value) {
                      final name = (value ?? '').trim();
                      if (name.length < 2) {
                        return text('নাম লিখুন', 'Type the name');
                      }
                      if (name.length > 120) {
                        return text('নামটি ছোট করুন', 'Shorten the name');
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _field(
                  text('মোবাইল নম্বর', 'Mobile number'),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[0-9০-৯]')),
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: _pdInput(
                      text('০১XXXXXXXXX', '01XXXXXXXXX'),
                      helper: _editing
                          ? text(
                              '${widget.existing?.phoneMasked ?? ''} — খালি রাখলে এই নম্বরটিই থাকবে।',
                              '${widget.existing?.phoneMasked ?? ''} — leave it empty to keep this number.',
                            )
                          : null,
                    ),
                    validator: (value) {
                      final phone = _englishDigits(value ?? '').trim();
                      if (phone.isEmpty) {
                        return _editing
                            ? null
                            : text('নম্বর লিখুন', 'Type the number');
                      }
                      return RegExp(r'^01[3-9]\d{8}$').hasMatch(phone)
                          ? null
                          : text(
                              '০১ দিয়ে শুরু করে ১১ সংখ্যার নম্বর দিন',
                              'Type 11 digits starting 01',
                            );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  text('এলাকা', 'Area'),
                  style: const TextStyle(
                    fontSize: 15.5,
                    height: 22 / 15.5,
                    fontWeight: FontWeight.w600,
                    color: PdColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                PdCard(
                  flush: true,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      PdLineRow(
                        label: text('বিভাগ', 'Division'),
                        value: _divisionValue ?? text('বাছুন', 'Choose'),
                        onTap: _pickDivision,
                      ),
                      if (_divisionError != null) _rowError(_divisionError!),
                      const Divider(height: 1, color: PdColors.rowLine),
                      PdLineRow(
                        label: text('জেলা', 'District'),
                        value: _districtValue ?? text('বাছুন', 'Choose'),
                        onTap: _division == null ? null : _pickDistrict,
                      ),
                      if (_districtError != null) _rowError(_districtError!),
                      const Divider(height: 1, color: PdColors.rowLine),
                      PdLineRow(
                        label: city == null
                            ? text('উপজেলা', 'Upazila')
                            : text('উপজেলা বা সিটি', 'Upazila or city'),
                        value: _upazilaValue ?? text('বাছুন', 'Choose'),
                        onTap: _district == null ? null : _pickUpazila,
                      ),
                      if (_upazilaError != null) _rowError(_upazilaError!),
                    ],
                  ),
                ),
                if (city != null) ...[
                  const SizedBox(height: 12),
                  _field(
                    text('ওয়ার্ড নম্বর', 'Ward number'),
                    TextFormField(
                      controller: _ward,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[0-9০-৯]')),
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: _pdInput(
                        text(
                          '১ থেকে ${shopNumber(city.wards)}',
                          '1 to ${shopNumber(city.wards, bengali: false)}',
                        ),
                      ),
                      validator: (value) {
                        final ward = _englishDigits(value ?? '').trim();
                        if (ward.isEmpty) {
                          return text(
                            'ওয়ার্ড নম্বর লিখুন।',
                            'Type the ward number.',
                          );
                        }
                        final number = int.tryParse(ward);
                        if (number == null ||
                            number < 1 ||
                            number > city.wards) {
                          return text(
                            'ওয়ার্ড ১ থেকে ${shopNumber(city.wards)}',
                            'Wards run 1 to ${shopNumber(city.wards, bengali: false)}',
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _field(
                  text('গ্রাম, পাড়া বা রাস্তা', 'Village, para or road'),
                  TextFormField(
                    controller: _area,
                    textInputAction: TextInputAction.next,
                    decoration: _pdInput(
                      text(
                        'যেমন: বিলবাজুনিয়া, স্কুলের পাশে',
                        'e.g. Bilbazunia, beside the school',
                      ),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? text('এলাকা লিখুন', 'Type the area')
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                _field(
                  text('সম্পূর্ণ ঠিকানা', 'Full address'),
                  TextFormField(
                    controller: _line,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 300,
                    decoration: _pdInput(
                      text(
                        'বাড়ি, রাস্তা, গ্রাম বা মহল্লা',
                        'House, road, village or mahalla',
                      ),
                    ),
                    validator: (value) {
                      final line = (value ?? '').trim();
                      if (line.length < 5) {
                        return text(
                          'অন্তত ৫ অক্ষরে ঠিকানাটি লিখুন',
                          'Type at least 5 characters',
                        );
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 12),
                PdCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              text(
                                'সব সময় এই ঠিকানা ব্যবহার করুন',
                                'Use this address every time',
                              ),
                              style: const TextStyle(
                                fontSize: 15.5,
                                height: 22 / 15.5,
                                fontWeight: FontWeight.w600,
                                color: PdColors.ink,
                              ),
                            ),
                            Text(
                              text(
                                'পরের অর্ডারে নিজে থেকেই বসবে',
                                'Fills in by itself on the next order',
                              ),
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                color: PdColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Switch(
                        value: _isDefault,
                        onChanged: (on) => setState(() {
                          _isDefault = on;
                          _dirty = true;
                        }),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _pdInput(String hint, {String? helper}) => InputDecoration(
    hintText: hint,
    helperText: helper,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PdColors.fieldBorder, width: 1.5),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PdColors.fieldBorder, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PdColors.primary, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PdColors.errorInk, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PdColors.errorInk, width: 2),
    ),
  );

  Widget _field(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 15.5,
          height: 22 / 15.5,
          fontWeight: FontWeight.w600,
          color: PdColors.ink,
        ),
      ),
      const SizedBox(height: 6),
      child,
    ],
  );

  Widget _rowError(String message) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 13,
          height: 19 / 13,
          color: PdColors.errorInk,
        ),
      ),
    ),
  );
}

/// F3/F4 — one full-height list with a search box, its own loading, error and empty states, and a
/// mark on the row that is already chosen.
class _AreaSheet extends StatefulWidget {
  const _AreaSheet({
    required this.title,
    required this.load,
    required this.selectedId,
  });

  final String title;
  final Future<List<ShopArea>> Function() load;
  final String? selectedId;

  @override
  State<_AreaSheet> createState() => _AreaSheetState();
}

class _AreaSheetState extends State<_AreaSheet> {
  final TextEditingController _query = TextEditingController();
  ShopLoad<List<ShopArea>>? _load;

  @override
  void initState() {
    super.initState();
    _load = ShopLoad(widget.load)..run();
  }

  @override
  void dispose() {
    _query.dispose();
    _load?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = ShopScope.of(context).text;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  height: 26 / 18,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: text('খুঁজুন', 'Search'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: PdColors.fieldBorder,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ShopLoadView<List<ShopArea>>(
              load: _load!,
              text: text,
              builder: (context, rows) {
                final needle = _query.text.trim().toLowerCase();
                final shown = needle.isEmpty
                    ? rows
                    : rows
                          .where(
                            (row) =>
                                row.nameBn.toLowerCase().contains(needle) ||
                                row.nameEn.toLowerCase().contains(needle),
                          )
                          .toList(growable: false);
                if (shown.isEmpty) {
                  return ShopEmptyState(
                    icon: Icons.search_off_rounded,
                    title: rows.isEmpty
                        ? text('কোনো এলাকা পাওয়া যায়নি', 'No area came back')
                        : text('কিছু পাওয়া যায়নি', 'Nothing found'),
                    body: rows.isEmpty
                        ? text('আবার চেষ্টা করুন।', 'Try again.')
                        : text(
                            'অন্য নামে খুঁজে দেখুন।',
                            'Try another spelling.',
                          ),
                    actionLabel: rows.isEmpty
                        ? text('আবার চেষ্টা করুন', 'Try again')
                        : null,
                    onAction: rows.isEmpty ? () => _load!.run() : null,
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final row = shown[index];
                    final chosen = row.id == widget.selectedId;
                    return PdLineRow(
                      label: row.name(text.bengali),
                      onTap: () => Navigator.of(context).pop(row),
                      value: chosen ? '✓' : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
