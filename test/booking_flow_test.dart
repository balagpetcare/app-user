import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

/// A transport that answers only the routes a test declares.
AuthApi _api(Map<String, dynamic>? Function(String path)? route) => AuthApi(
  baseUrl: '',
  storage: _Store(),
  transport: (method, path, body, token) async {
    final result = route?.call(path);
    if (result == null) throw StateError('Unexpected path $path');
    return result;
  },
);

const _species = [
  BookingSpecies(
    code: 'COW',
    bookingSpecies: 'cow',
    group: 'FARM',
    imageKey: 'cow',
    labelBn: 'গরু',
    labelEn: 'Cow',
  ),
  BookingSpecies(
    code: 'GOAT',
    bookingSpecies: 'goat',
    group: 'FARM',
    imageKey: 'goat',
    labelBn: 'ছাগল',
    labelEn: 'Goat',
  ),
  BookingSpecies(
    code: 'PET_BIRD',
    bookingSpecies: 'bird',
    group: 'PET',
    imageKey: 'bird',
    labelBn: 'পোষা পাখি',
    labelEn: 'Pet bird',
    children: [
      BookingSpecies(
        code: 'bird_cockatiel',
        bookingSpecies: 'cockatiel',
        group: 'PET',
        imageKey: 'bird_cockatiel',
        labelBn: 'ককাটিল',
        labelEn: 'Cockatiel',
      ),
    ],
  ),
];

BookingAnimal _animal(
  int index, {
  String? family,
  String name = 'লালি',
  String? tag,
}) => BookingAnimal(
  id: 'a$index',
  name: name,
  speciesCode: family ?? 'COW',
  bookingSpecies: (family ?? 'COW').toLowerCase(),
  imageKey: bookingImageKey(family ?? 'COW'),
  speciesLabelBn: (family ?? 'COW') == 'GOAT' ? 'ছাগল' : 'গরু',
  speciesLabelEn: (family ?? 'COW') == 'GOAT' ? 'Goat' : 'Cow',
  breedLabelBn: 'হলস্টেইন ফ্রিজিয়ান ক্রস',
  breedLabelEn: 'Holstein Friesian Cross',
  sex: 'FEMALE',
  ageMonths: 30,
  tagNumber: tag,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.light,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: PraniDoctorUserApp.themeFor(brightness),
      builder: (context, navigator) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: navigator!,
      ),
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

/// A screen with one button that opens the picker, so the decision between
/// sheet and full screen is exercised the way the booking screen makes it.
class _PickerHost extends StatelessWidget {
  const _PickerHost({
    required this.animals,
    required this.language,
    required this.onPicked,
  });
  final List<BookingAnimal> animals;
  final AppLanguage language;
  final ValueChanged<BookingAnimal?> onPicked;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: FilledButton(
        onPressed: () async {
          final picked = await showBookingAnimalPicker(
            context,
            api: _api((_) => null),
            language: language,
            animals: animals,
            species: _species,
            selected: null,
          );
          onPicked(picked);
        },
        child: const Text('open'),
      ),
    ),
  );
}

void main() {
  group('animal picker shape', () {
    testWidgets('eight animals open the sheet', (tester) async {
      final animals = [for (var i = 0; i < 8; i++) _animal(i)];
      await _pump(
        tester,
        _PickerHost(
          animals: animals,
          language: AppLanguage.bengali,
          onPicked: (_) {},
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(AnimalPickerSheet), findsOneWidget);
      expect(find.byType(AnimalPickerScreen), findsNothing);
      expect(find.text('৮টি প্রাণী নিবন্ধিত'), findsOneWidget);
    });

    testWidgets('nine animals open the full screen', (tester) async {
      final animals = [for (var i = 0; i < 9; i++) _animal(i)];
      await _pump(
        tester,
        _PickerHost(
          animals: animals,
          language: AppLanguage.bengali,
          onPicked: (_) {},
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(AnimalPickerScreen), findsOneWidget);
      expect(find.byType(AnimalPickerSheet), findsNothing);
      expect(find.text('মোট ৯টি প্রাণী'), findsOneWidget);
    });
  });

  group('picker search and filters', () {
    final animals = [
      _animal(0, name: 'লালি', tag: '১০২'),
      _animal(1, name: 'কালা', family: 'GOAT'),
      _animal(2, name: 'মিঠু'),
      _animal(3, name: 'রানি'),
      _animal(4, name: 'বকুল'),
      _animal(5, name: 'টগর'),
      _animal(6, name: 'শেরা'),
      _animal(7, name: 'পাপড়ি'),
      _animal(8, name: 'কাজল', family: 'GOAT'),
    ];

    Future<void> openScreen(WidgetTester tester) async {
      await _pump(
        tester,
        AnimalPickerScreen(
          api: _api((_) => null),
          language: AppLanguage.bengali,
          animals: animals,
          species: _species,
          selected: null,
        ),
        size: const Size(390, 1000),
      );
    }

    testWidgets('search matches a name', (tester) async {
      await openScreen(tester);
      // A partial query keeps the field's own text out of the finder below,
      // since the field renders what was typed.
      await tester.enterText(find.byType(TextField), 'মিঠ');
      await tester.pumpAndSettle();
      expect(find.text('মিঠু'), findsOneWidget);
      expect(find.text('লালি'), findsNothing);
    });

    testWidgets('search matches a tag number', (tester) async {
      await openScreen(tester);
      await tester.enterText(find.byType(TextField), '১০২');
      await tester.pumpAndSettle();
      expect(find.text('লালি'), findsOneWidget);
      expect(find.text('মিঠু'), findsNothing);
    });

    testWidgets('search matches a breed in either language', (tester) async {
      await openScreen(tester);
      await tester.enterText(find.byType(TextField), 'Friesian');
      await tester.pumpAndSettle();
      expect(find.text('লালি'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'হলস্টেইন');
      await tester.pumpAndSettle();
      expect(find.text('মিঠু'), findsOneWidget);
    });

    testWidgets('a species chip narrows the list', (tester) async {
      await openScreen(tester);
      expect(find.textContaining('ছাগল ২'), findsOneWidget);
      await tester.tap(find.text('ছাগল ২').first);
      await tester.pumpAndSettle();
      expect(find.text('কালা'), findsOneWidget);
      expect(find.text('কাজল'), findsOneWidget);
      expect(find.text('লালি'), findsNothing);
      await tester.tap(find.text('সব ৯').first);
      await tester.pumpAndSettle();
      expect(find.text('লালি'), findsOneWidget);
    });

    testWidgets('no match shows the empty state', (tester) async {
      await openScreen(tester);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.textContaining('কোনো প্রাণী পাওয়া যায়নি'), findsOneWidget);
    });
  });

  group('time selection', () {
    /// Tomorrow, 07:00 Dhaka, six consecutive 20-minute slots.
    List<DateTime> slots() {
      final now = DateTime.now().toUtc().add(const Duration(hours: 6));
      final base = DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 1, hours: 1));
      return [for (var i = 0; i < 6; i++) base.add(Duration(minutes: 20 * i))];
    }

    AuthApi apiWithTaken(Set<int> takenIndexes) {
      final all = slots();
      return _api((path) {
        if (!path.endsWith('/slots')) return null;
        return {
          'slotMinutes': 20,
          'slots': [
            for (var i = 0; i < all.length; i++)
              if (!takenIndexes.contains(i)) all[i].toIso8601String(),
          ],
          'takenSlots': [
            for (var i = 0; i < all.length; i++)
              if (takenIndexes.contains(i))
                {
                  'start': all[i].toIso8601String(),
                  'end': all[i]
                      .add(const Duration(minutes: 20))
                      .toIso8601String(),
                },
          ],
        };
      });
    }

    Future<void> open(WidgetTester tester, AuthApi api) async {
      await _pump(
        tester,
        BookingTimeScreen(
          api: api,
          language: AppLanguage.bengali,
          doctorId: 'd1',
          doctorName: 'ডা. সামিরা',
          animalLabel: 'লালি · গরু',
          serviceLabel: 'অনলাইন কনসালটেশন',
          fee: '550',
        ),
        size: const Size(390, 1000),
      );
    }

    FilledButton primary(WidgetTester tester) =>
        tester.widget<FilledButton>(find.byType(FilledButton));

    testWidgets('a taken slot is struck through and cannot be chosen', (
      tester,
    ) async {
      await open(tester, apiWithTaken({4}));
      expect(find.text('০৮:২০'), findsOneWidget);
      await tester.tap(find.text('০৮:২০'));
      await tester.pumpAndSettle();
      expect(find.text('একটি সময় বেছে নিন।'), findsOneWidget);
      expect(primary(tester).onPressed, isNull);
    });

    testWidgets('the footer stays disabled until a slot is chosen', (
      tester,
    ) async {
      await open(tester, apiWithTaken({4}));
      expect(primary(tester).onPressed, isNull);
      await tester.tap(find.text('০৮:০০'));
      await tester.pumpAndSettle();
      expect(find.text('একটি সময় বেছে নিন।'), findsNothing);
      expect(primary(tester).onPressed, isNotNull);
    });

    testWidgets('an empty week explains itself', (tester) async {
      await open(
        tester,
        _api(
          (path) => path.endsWith('/slots')
              ? {
                  'slotMinutes': 20,
                  'slots': <String>[],
                  'takenSlots': <Object>[],
                }
              : null,
        ),
      );
      expect(find.textContaining('এই সপ্তাহে কোনো সময় নেই'), findsOneWidget);
      expect(primary(tester).onPressed, isNull);
    });
  });

  group('add animal', () {
    const cow = CatalogSpecies(
      code: 'COW',
      kind: 'LARGE',
      labelBn: 'গরু',
      labelEn: 'Cow',
      minPhotos: 4,
      requiredAngles: ['LEFT', 'RIGHT', 'FRONT', 'REAR'],
    );

    testWidgets('saving without a name is refused with a message', (
      tester,
    ) async {
      await _pump(
        tester,
        AddAnimalDetailsScreen(
          api: _api((_) => null),
          language: AppLanguage.bengali,
          species: cow,
        ),
        size: const Size(390, 1200),
      );
      await tester.tap(find.text('সংরক্ষণ করে নির্বাচন করুন'));
      await tester.pumpAndSettle();
      expect(find.text('প্রাণীর নাম লিখুন।'), findsOneWidget);
    });

    testWidgets('a name without the required photos is refused', (
      tester,
    ) async {
      await _pump(
        tester,
        AddAnimalDetailsScreen(
          api: _api((_) => null),
          language: AppLanguage.bengali,
          species: cow,
        ),
        size: const Size(390, 1200),
      );
      await tester.enterText(find.byType(TextField).first, 'লালি');
      await tester.pumpAndSettle();
      await tester.tap(find.text('সংরক্ষণ করে নির্বাচন করুন'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ছবি যোগ করুন'), findsOneWidget);
    });

    testWidgets('a picked bird carries through to the details form', (
      tester,
    ) async {
      final api = _api((path) {
        if (path.contains('animal-catalog')) {
          return {
            'ok': true,
            'data': {
              'species': [
                {
                  'code': 'PET_BIRD',
                  'kind': 'PET',
                  'labelBn': 'পোষা পাখি',
                  'labelEn': 'Pet bird',
                  'minPhotos': 1,
                },
              ],
            },
          };
        }
        if (path.contains('instant/species')) {
          return {
            'species': [
              {
                'code': 'PET_BIRD',
                'labelBn': 'পোষা পাখি',
                'children': [
                  {
                    'code': 'bird_budgerigar',
                    'labelBn': 'বাজরিগার',
                    'labelEn': 'Budgerigar',
                  },
                ],
              },
            ],
          };
        }
        return null;
      });
      await _pump(
        tester,
        AddAnimalSpeciesScreen(api: api, language: AppLanguage.bengali),
        size: const Size(390, 1200),
      );
      await tester.tap(find.text('টিয়া, ম্যাকাও, বাজরিগার ও অন্যান্য'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('বাজরিগার'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('পরবর্তী · বাজরিগার'));
      await tester.pumpAndSettle();
      expect(find.byType(AddAnimalDetailsScreen), findsOneWidget);
      expect(find.text('বাজরিগার'), findsOneWidget);
    });

    testWidgets('a popular bird is not listed twice', (tester) async {
      BookingSpecies bird(String code, String bn) => BookingSpecies(
        code: code,
        bookingSpecies: code.substring(5),
        group: 'PET',
        imageKey: code.substring(5),
        labelBn: bn,
        labelEn: code,
      );
      await _pump(
        tester,
        AddBirdSpeciesScreen(
          language: AppLanguage.bengali,
          birds: [
            bird('bird_budgerigar', 'বাজরিগার'),
            bird('bird_cockatiel', 'কোকাটেল'),
            bird('bird_ringneck', 'টিয়া (রিংনেক)'),
            bird('bird_alexandrine', 'আলেকজান্ড্রিন টিয়া'),
          ],
        ),
        size: const Size(390, 1200),
      );
      expect(find.text('বাজরিগার'), findsOneWidget);
      expect(find.text('আলেকজান্ড্রিন টিয়া'), findsOneWidget);
      expect(find.text('টিয়া'), findsOneWidget);
    });
  });

  group('long Bengali copy', () {
    testWidgets('the picker survives a long name at 320 and 1.3x', (
      tester,
    ) async {
      final long =
          'অত্যন্ত দীর্ঘ নামের একটি গাভী যার ট্যাগ নম্বর অনেক বড় ' * 2;
      final animals = [
        for (var i = 0; i < 9; i++)
          _animal(i, name: '$long $i', tag: '১০২/২০২৬'),
      ];
      await _pump(
        tester,
        AnimalPickerScreen(
          api: _api((_) => null),
          language: AppLanguage.bengali,
          animals: animals,
          species: _species,
          selected: null,
        ),
        size: const Size(320, 700),
        scale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the booking screen survives long copy at 320 and 1.3x', (
      tester,
    ) async {
      final controller = TextEditingController();
      await _pump(
        tester,
        BookingScreenView(
          api: _api((_) => null),
          language: AppLanguage.bengali,
          instant: true,
          title: 'জরুরি কল বুকিং',
          subtitle: null,
          doctorName: 'ডা. সামিরা রহমান চৌধুরী',
          doctorDetail: 'জরুরি অনলাইন পরামর্শ ও পরামর্শ সেবা',
          fee: '500.00',
          animal: _animal(
            0,
            name: 'অত্যন্ত দীর্ঘ নামের একটি গাভী যার ট্যাগ নম্বর অনেক বড়',
          ),
          onChangeAnimal: () {},
          problem: controller,
          problemRequired: false,
          problemOk: false,
          balance: 900,
          onTopUp: () {},
          busy: false,
          loading: false,
          failed: false,
          onRetry: () {},
          actionLabel: 'জরুরি কল শুরু করুন · ৳৫০০.০০',
          onAction: () {},
          onBack: () {},
        ),
        size: const Size(320, 700),
        scale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the time screen survives long copy at 320 and 1.3x', (
      tester,
    ) async {
      final now = DateTime.now().toUtc().add(const Duration(hours: 6));
      final base = DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 1, hours: 1));
      await _pump(
        tester,
        BookingTimeScreen(
          api: _api(
            (path) => path.endsWith('/slots')
                ? {
                    'slotMinutes': 20,
                    'slots': [
                      for (var i = 0; i < 6; i++)
                        base.add(Duration(minutes: 20 * i)).toIso8601String(),
                    ],
                    'takenSlots': <Object>[],
                  }
                : null,
          ),
          language: AppLanguage.bengali,
          doctorId: 'd1',
          doctorName: 'ডা. সামিরা রহমান চৌধুরী',
          animalLabel: 'অত্যন্ত দীর্ঘ নামের একটি গাভী যার ট্যাগ নম্বর অনেক বড় · হলস্টেইন ফ্রিজিয়ান ক্রস',
          serviceLabel: 'অনলাইন কনসালটেশন সেবা',
          fee: '550',
        ),
        size: const Size(320, 700),
        scale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
    testWidgets('switching species selects species-specific gig fee', (tester) async {
      final api = _api((path) {
        if (path.endsWith('/animal-services')) {
          return {
            'offerings': [
              {'offeringId': 'macaw', 'species': 'macaw', 'speciesLabelEn': 'Macaw', 'priceBdt': 2500, 'mode': 'ONLINE_CONSULTATION', 'bookingModes': ['SCHEDULED']},
              {'offeringId': 'budgie', 'species': 'budgerigar', 'speciesLabelEn': 'Budgerigar', 'priceBdt': 500, 'mode': 'ONLINE_CONSULTATION', 'bookingModes': ['SCHEDULED']},
            ],
          };
        }
        if (path.contains('/doctors/') && !path.endsWith('/animal-services')) {
          return {
            'services': [
              {'id': 'gig', 'title': 'Consultation', 'mode': 'ONLINE_CONSULTATION', 'priceBdt': path.contains('macaw') ? 2500 : 500},
            ],
          };
        }
        if (path.contains('/instant/species')) return {'species': []};
        if (path == '/animals') return {'animals': []};
        if (path.contains('/instant/mine')) return {'consultations': []};
        return null;
      });
      await _pump(
        tester,
        DoctorServiceAnimalPickerScreen(
          api: api,
          language: AppLanguage.english,
          doctorId: 'doctor-1',
        ),
        size: const Size(390, 1000),
      );
      final macaw = BookingAnimal(
        speciesCode: 'MACAW', bookingSpecies: 'macaw', imageKey: 'macaw',
        speciesLabelBn: 'ম্যাকাও', speciesLabelEn: 'Macaw',
      );
      await _pump(tester, DoctorServiceListScreen(api: api, language: AppLanguage.english, doctorId: 'doctor-1', animal: macaw));
      await tester.pumpAndSettle();
      expect(find.textContaining('2,500'), findsOneWidget);
      final budgie = BookingAnimal(
        speciesCode: 'BUDGERIGAR', bookingSpecies: 'budgerigar', imageKey: 'budgerigar',
        speciesLabelBn: 'বাজরিগার', speciesLabelEn: 'Budgerigar',
      );
      await _pump(tester, DoctorServiceListScreen(api: api, language: AppLanguage.english, doctorId: 'doctor-1', animal: budgie));
      await tester.pumpAndSettle();
      expect(find.textContaining('500'), findsOneWidget);
    });
  });
}

