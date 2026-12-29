import 'dart:io';

import 'package:flutter/services.dart';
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

File _materialFont() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    for (final suffix in [
      'material_fonts/materialicons-regular.otf',
      'artifacts/material_fonts/materialicons-regular.otf',
    ]) {
      final file = File('${dir.path}/$suffix');
      if (file.existsSync()) return file;
    }
    if (dir.parent.path == dir.path) throw StateError('Material font missing');
    dir = dir.parent;
  }
}

const _birds = [
  {
    'code': 'bird_budgerigar',
    'bookingSpecies': 'bird_budgerigar',
    'imageKey': 'bird_budgerigar',
    'labelBn': 'বাজরিগার',
    'labelEn': 'Budgerigar',
    'scientificName': 'Melopsittacus undulatus',
    'aliases': ['Budgie', 'বাজিগার', 'বাজি'],
  },
  {
    'code': 'bird_cockatiel',
    'bookingSpecies': 'bird_cockatiel',
    'imageKey': 'bird_cockatiel',
    'labelBn': 'কোকাটেল',
    'labelEn': 'Cockatiel',
    'scientificName': 'Nymphicus hollandicus',
    'aliases': ['Cockateel', 'ককাটেল'],
  },
  {
    'code': 'bird_ringneck',
    'bookingSpecies': 'bird_ringneck',
    'imageKey': 'bird_ringneck',
    'labelBn': 'টিয়া (রিংনেক)',
    'labelEn': 'Indian ringneck',
    'scientificName': 'Psittacula krameri',
    'aliases': ['Ring neck', 'Rose-ringed parakeet', 'টিয়া', 'টিয়া'],
  },
  {
    'code': 'bird_alexandrine',
    'bookingSpecies': 'bird_alexandrine',
    'imageKey': 'bird_alexandrine',
    'labelBn': 'অ্যালেক্সান্দ্রিন টিয়া',
    'labelEn': 'Alexandrine parakeet',
    'scientificName': 'Psittacula eupatria',
    'aliases': ['Alexandrine', 'টিয়া'],
  },
  {
    'code': 'bird_blue_gold_macaw',
    'bookingSpecies': 'bird_blue_gold_macaw',
    'imageKey': 'bird_blue_gold_macaw',
    'labelBn': 'নীল-হলুদ ম্যাকাও',
    'labelEn': 'Blue-and-gold macaw',
    'scientificName': 'Ara ararauna',
    'aliases': ['Blue gold macaw', 'Macaw', 'ম্যাকাও', 'মেকাও'],
  },
  {
    'code': 'bird_scarlet_macaw',
    'bookingSpecies': 'bird_scarlet_macaw',
    'imageKey': 'bird_scarlet_macaw',
    'labelBn': 'স্কারলেট ম্যাকাও',
    'labelEn': 'Scarlet macaw',
    'scientificName': 'Ara macao',
    'aliases': ['Macaw', 'ম্যাকাও', 'লাল ম্যাকাও'],
  },
  {
    'code': 'bird_green_wing_macaw',
    'bookingSpecies': 'bird_green_wing_macaw',
    'imageKey': 'bird_green_wing_macaw',
    'labelBn': 'গ্রিন উইং ম্যাকাও',
    'labelEn': 'Green-winged macaw',
    'scientificName': 'Ara chloropterus',
    'aliases': ['Red-and-green macaw', 'Macaw', 'ম্যাকাও'],
  },
  {
    'code': 'bird_hyacinth_macaw',
    'bookingSpecies': 'bird_hyacinth_macaw',
    'imageKey': 'bird_hyacinth_macaw',
    'labelBn': 'হায়াসিন্থ ম্যাকাও',
    'labelEn': 'Hyacinth macaw',
    'scientificName': 'Anodorhynchus hyacinthinus',
    'aliases': ['Macaw', 'ম্যাকাও'],
  },
  {
    'code': 'bird_african_grey',
    'bookingSpecies': 'bird_african_grey',
    'imageKey': 'bird_african_grey',
    'labelBn': 'আফ্রিকান গ্রে',
    'labelEn': 'African grey parrot',
    'scientificName': 'Psittacus erithacus',
    'aliases': ['Grey parrot', 'গ্রে প্যারট'],
  },
  {
    'code': 'bird_peach_lovebird',
    'bookingSpecies': 'bird_peach_lovebird',
    'imageKey': 'bird_peach_lovebird',
    'labelBn': 'পিচ ফেসড লাভবার্ড',
    'labelEn': 'Peach-faced lovebird',
    'scientificName': 'Agapornis roseicollis',
    'aliases': ['Lovebird', 'লাভবার্ড'],
  },
  {
    'code': 'bird_fischer_lovebird',
    'bookingSpecies': 'bird_fischer_lovebird',
    'imageKey': 'bird_fischer_lovebird',
    'labelBn': 'ফিশার লাভবার্ড',
    'labelEn': 'Fischer\'s lovebird',
    'scientificName': 'Agapornis fischeri',
    'aliases': ['Lovebird', 'লাভবার্ড'],
  },
  {
    'code': 'bird_sun_conure',
    'bookingSpecies': 'bird_sun_conure',
    'imageKey': 'bird_sun_conure',
    'labelBn': 'সান কনিউর',
    'labelEn': 'Sun conure',
    'scientificName': 'Aratinga solstitialis',
    'aliases': ['Conure', 'কনুর'],
  },
  {
    'code': 'bird_green_cheek_conure',
    'bookingSpecies': 'bird_green_cheek_conure',
    'imageKey': 'bird_green_cheek_conure',
    'labelBn': 'গ্রিন চীক কনিউর',
    'labelEn': 'Green-cheeked conure',
    'scientificName': 'Pyrrhura molinae',
    'aliases': ['Conure', 'কনুর'],
  },
  {
    'code': 'bird_sulphur_cockatoo',
    'bookingSpecies': 'bird_sulphur_cockatoo',
    'imageKey': 'bird_sulphur_cockatoo',
    'labelBn': 'সালফার ক্রেস্টেড কাকাতুয়া',
    'labelEn': 'Sulphur-crested cockatoo',
    'scientificName': 'Cacatua galerita',
    'aliases': ['Cockatoo', 'কাকাতুয়া'],
  },
  {
    'code': 'bird_blue_fronted_amazon',
    'bookingSpecies': 'bird_blue_fronted_amazon',
    'imageKey': 'bird_blue_fronted_amazon',
    'labelBn': 'ব্লু ফ্রন্টেড অ্যামাজন',
    'labelEn': 'Blue-fronted amazon',
    'scientificName': 'Amazona aestiva',
    'aliases': ['Amazon parrot', 'অ্যামাজন প্যারট'],
  },
  {
    'code': 'bird_rainbow_lorikeet',
    'bookingSpecies': 'bird_rainbow_lorikeet',
    'imageKey': 'bird_rainbow_lorikeet',
    'labelBn': 'রেইনবো লরিকিট',
    'labelEn': 'Rainbow lorikeet',
    'scientificName': 'Trichoglossus moluccanus',
    'aliases': ['Lorikeet', 'লরিকিট'],
  },
  {
    'code': 'bird_eastern_rosella',
    'bookingSpecies': 'bird_eastern_rosella',
    'imageKey': 'bird_eastern_rosella',
    'labelBn': 'ইস্টার্ন রোজেলা',
    'labelEn': 'Eastern rosella',
    'scientificName': 'Platycercus eximius',
    'aliases': ['Rosella', 'রোজেলা'],
  },
  {
    'code': 'bird_common_myna',
    'bookingSpecies': 'bird_common_myna',
    'imageKey': 'bird_common_myna',
    'labelBn': 'সাধারণ ময়না',
    'labelEn': 'Common myna',
    'scientificName': 'Acridotheres tristis',
    'aliases': ['Myna', 'ময়না', 'ময়না'],
  },
  {
    'code': 'bird_hill_myna',
    'bookingSpecies': 'bird_hill_myna',
    'imageKey': 'bird_hill_myna',
    'labelBn': 'পাহাড়ি ময়না',
    'labelEn': 'Hill myna',
    'scientificName': 'Gracula religiosa',
    'aliases': ['Myna', 'ময়না', 'ময়না'],
  },
  {
    'code': 'bird_rock_pigeon',
    'bookingSpecies': 'bird_rock_pigeon',
    'imageKey': 'bird_rock_pigeon',
    'labelBn': 'কবুতর',
    'labelEn': 'Rock pigeon',
    'scientificName': 'Columba livia',
    'aliases': ['Pigeon', 'Dove', 'ফ্যান্সি কবুতর', 'হোমিং কবুতর'],
  },
  {
    'code': 'bird_zebra_finch',
    'bookingSpecies': 'bird_zebra_finch',
    'imageKey': 'bird_zebra_finch',
    'labelBn': 'জেব্রা ফিঞ্চ',
    'labelEn': 'Zebra finch',
    'scientificName': 'Taeniopygia guttata',
    'aliases': ['Finch', 'ফিঞ্চ'],
  },
  {
    'code': 'bird_gouldian_finch',
    'bookingSpecies': 'bird_gouldian_finch',
    'imageKey': 'bird_gouldian_finch',
    'labelBn': 'গোল্ডিয়ান ফিঞ্চ',
    'labelEn': 'Gouldian finch',
    'scientificName': 'Erythrura gouldiae',
    'aliases': ['Finch', 'ফিঞ্চ'],
  },
  {
    'code': 'bird_society_finch',
    'bookingSpecies': 'bird_society_finch',
    'imageKey': 'bird_society_finch',
    'labelBn': 'সোসাইটি ফিঞ্চ',
    'labelEn': 'Society finch',
    'scientificName': 'Lonchura striata domestica',
    'aliases': ['Bengalese finch', 'Finch', 'ফিঞ্চ'],
  },
  {
    'code': 'bird_java_sparrow',
    'bookingSpecies': 'bird_java_sparrow',
    'imageKey': 'bird_java_sparrow',
    'labelBn': 'জাভা স্প্যারো',
    'labelEn': 'Java sparrow',
    'scientificName': 'Lonchura oryzivora',
    'aliases': ['Java finch', 'জাভা ফিঞ্চ'],
  },
  {
    'code': 'bird_canary',
    'bookingSpecies': 'bird_canary',
    'imageKey': 'bird_canary',
    'labelBn': 'ক্যানারি',
    'labelEn': 'Domestic canary',
    'scientificName': 'Serinus canaria',
    'aliases': ['Canary', 'ক্যানারী'],
  },
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(await _materialFont().readAsBytes()),
          ),
        ))
        .load();
  });

  testWidgets('emergency bird selection opens its own page and retries', (
    tester,
  ) async {
    var attempts = 0;
    final api = AuthApi(
      baseUrl: '',
      storage: _Store(),
      transport: (method, path, body, token) async {
        if (path == '/api/telemed/instant/species') {
          return {
            'species': [
              {
                'code': 'PET_BIRD',
                'bookingSpecies': 'bird',
                'group': 'PET',
                'labelBn': 'পোষা পাখি',
                'labelEn': 'Pet bird',
                'imageKey': 'bird',
                'children': _birds,
              },
            ],
          };
        }
        expect(path, '/doctor-discovery');
        expect(body, containsPair('species', 'bird_budgerigar'));
        expect(body, containsPair('mode', 'EMERGENCY_CALL'));
        if (attempts++ == 0) throw StateError('offline');
        return {
          'ok': true,
          'data': {'items': [], 'suggestedDoctors': []},
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EmergencyDoctorSearch(api: api, language: AppLanguage.english),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pet bird'));
    await tester.pumpAndSettle();
    expect(find.text('Bird species'), findsOneWidget);
    final budgie = find.text('Budgerigar');
    await tester.ensureVisible(budgie);
    await tester.tap(budgie);
    await tester.pumpAndSettle();
    expect(find.byType(TextButton), findsOneWidget);
    await tester.ensureVisible(find.byType(TextButton));
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text('Emergency doctors'), findsOneWidget);
    expect(attempts, 2);
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets('bird search $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final bn = language == AppLanguage.bengali;
          final boundary = GlobalKey();
          Map<String, dynamic>? query;
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async {
              if (path == '/api/telemed/instant/species') {
                return {
                  'species': [
                    {
                      'code': 'PET_BIRD',
                      'bookingSpecies': 'bird',
                      'group': 'PET',
                      'labelBn': 'পোষা পাখি',
                      'labelEn': 'Pet bird',
                      'imageKey': 'bird',
                      'children': _birds,
                    },
                  ],
                };
              }
              if (path == '/doctor-discovery') {
                query = body;
                return {
                  'ok': true,
                  'data': {
                    'items': [
                      {
                        'doctorId': 'd1',
                        'offeringId': 'o1',
                        'name': 'Dr. Rahman',
                        'title': bn ? 'অনলাইন পরামর্শ' : 'Online consultation',
                        'priceBdt': '300.00',
                        'onlineAvailable': true,
                      },
                    ],
                    'suggestedDoctors': <Object?>[],
                  },
                };
              }
              if (path.startsWith('/doctor-discovery/areas?')) {
                return {
                  'ok': true,
                  'data': {
                    'items': [
                      {'id': 'area-1', 'name': 'Dhaka', 'nameBn': 'ঢাকা'},
                    ],
                  },
                };
              }
              throw StateError('Unexpected path $path');
            },
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(bn ? 1.3 : 1)),
                child: RepaintBoundary(key: boundary, child: child!),
              ),
              home: DoctorDiscoveryScreen(
                api: api,
                language: language,
                pets: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await Future.wait([
              for (final bird in _birds)
                precacheImage(
                  AssetImage(
                    'assets/images/animals/${bird['imageKey']}_photo.webp',
                  ),
                  boundary.currentContext!,
                ),
              precacheImage(
                const AssetImage(
                  'assets/images/animals/category_bird_photo.webp',
                ),
                boundary.currentContext!,
              ),
            ]);
          });
          await tester.pumpAndSettle();
          final parent = find.text(bn ? 'পোষা পাখি' : 'Pet bird');
          await tester.ensureVisible(parent);
          await tester.tap(parent);
          await tester.pumpAndSettle();
          expect(
            find.text(bn ? 'পাখির প্রজাতি' : 'Bird species'),
            findsOneWidget,
          );
          expect(
            find.text(bn ? 'কোন প্রাণীর জন্য?' : 'Which animal?'),
            findsNothing,
          );
          await expectLater(
            find.byKey(boundary),
            matchesGoldenFile(
              '../../reports/bird-photo-visual/catalog-$width-${brightness.name}-${language.name}.png',
            ),
          );
          final field = find.byType(TextField);
          await tester.ensureVisible(field);
          await tester.enterText(field, bn ? 'ম্যাকাও' : 'Macaw');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          expect(find.text(bn ? 'বাজরিগার' : 'Budgerigar'), findsNothing);
          await expectLater(
            find.byKey(boundary),
            matchesGoldenFile(
              '../../reports/bird-photo-visual/search-$width-${brightness.name}-${language.name}.png',
            ),
          );
          final macaw = find.text(
            bn ? 'নীল-হলুদ ম্যাকাও' : 'Blue-and-gold macaw',
          );
          await tester.ensureVisible(macaw);
          await tester.tap(macaw);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(query, containsPair('species', 'bird_blue_gold_macaw'));
          expect(query, containsPair('mode', 'ONLINE_CONSULTATION'));
          expect(find.text('Dr. Rahman'), findsOneWidget);
          expect(
            find.text(bn ? 'হোম ভিজিট' : 'Home visit'),
            findsOneWidget,
          );
          await expectLater(
            find.byKey(boundary),
            matchesGoldenFile(
              '../../reports/bird-photo-visual/providers-$width-${brightness.name}-${language.name}.png',
            ),
          );
          if (width == 393 && brightness == Brightness.light && bn) {
            final homeVisit = find.text('হোম ভিজিট');
            await tester.ensureVisible(homeVisit);
            await tester.tap(homeVisit);
            await tester.pumpAndSettle();
            // Selecting the home visit segment opens the area picker directly.
            await tester.enterText(find.byType(TextField), 'ঢাকা');
            await tester.tap(find.text('খুঁজুন'));
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(ListTile, 'ঢাকা'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('স্থানাঙ্ক লিখুন বা যাচাই করুন'));
            await tester.pumpAndSettle();
            await tester.enterText(find.byType(TextField).at(0), '23.8');
            await tester.enterText(find.byType(TextField).at(1), '90.4');
            final confirm = find.text('অবস্থান নিশ্চিত করুন');
            await tester.ensureVisible(confirm);
            await tester.tap(confirm);
            await tester.pumpAndSettle();
            expect(query, containsPair('areaId', 'area-1'));
            expect(query, containsPair('lat', 23.8));
            expect(query, containsPair('lng', 90.4));
            expect(find.text('Dr. Rahman'), findsOneWidget);
            expect(find.text('হোম ভিজিট'), findsOneWidget);
            await expectLater(
              find.byKey(boundary),
              matchesGoldenFile(
                '../../reports/bird-photo-visual/providers-near-393-light-bengali.png',
              ),
            );
          }
          // English uses the same label for the segment and the mock offering;
          // select the segment shown first.
          final onlineSegment = find
              .text(bn ? 'অনলাইন কনসালটেশন' : 'Online consultation')
              .first;
          await tester.ensureVisible(onlineSegment);
          await tester.tap(onlineSegment);
          await tester.pumpAndSettle();
          expect(find.text('Dr. Rahman'), findsOneWidget);
          // The care-type screen keeps both segments; going back once returns to
          // the bird-species list.
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            find.text(bn ? 'পাখির প্রজাতি' : 'Bird species'),
            findsOneWidget,
          );
        });
      }
    }
  }
}
