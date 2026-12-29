import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

import 'support/discovery_animals.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(ByteData.sublistView(await _materialFont().readAsBytes())),
      );
    await icons.load();
  });
  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    if (!const bool.fromEnvironment('PD_CAPTURE_VISUALS')) return;
    await tester.runAsync(() async {
      final render =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(
        '../reports/agent-work/service-catalog-modes/screenshots',
      )..createSync(recursive: true);
      File('${dir.path}/user-$name.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Widget app(GlobalKey key, Brightness brightness, Widget home) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PraniDoctorUserApp.themeFor(brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: const TextScaler.linear(1.3)),
      child: RepaintBoundary(key: key, child: child!),
    ),
    home: home,
  );

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      final suffix = '$width-${brightness.name}';
      testWidgets('service modes $suffix', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 1500);
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        final slotQueries = <Map<String, String>>[];
        final api = AuthApi(
          baseUrl: '',
          storage: _Store(),
          transport: (method, path, body, token) async {
            if (path == '/api/telemed/instant/species') {
              return {'species': discoveryAnimals};
            }
            if (path == '/api/telemed/animal-catalog') {
              return {'species': const []};
            }
            final uri = Uri.parse(path);
            Object data;
            if (path == '/doctor-discovery') {
              data = (body as Map)['mode'] == 'CLINIC_VISIT'
                  ? {
                      'items': [
                        for (final (id, title, category) in const [
                          ('c1', 'চেম্বারে পরামর্শ', 'CONSULTATION'),
                          ('c2', 'টিকাদান', 'VACCINATION'),
                        ])
                          {
                            'doctorId': id,
                            'offeringId': id,
                            'name': 'ডা. রহমান',
                            'title': title,
                            'category': category,
                            'priceBdt': '400.00',
                            'clinicName': 'রহমান ভেট কেয়ার',
                            'clinicAddress': 'কলেজ রোড, গোপালগঞ্জ',
                          },
                      ],
                    }
                  : {
                      'items': [
                        {
                          'doctorId': 'd1',
                          'offeringId': 'o1',
                          'name': 'ডা. রহমান',
                          'title': 'অনলাইন পরামর্শ',
                          'category': 'CONSULTATION',
                          'priceBdt': '500.00',
                          'instantPriceBdt': '800.00',
                          'bookingModes': ['SCHEDULED', 'INSTANT'],
                          'onlineAvailable': true,
                          'instantAvailable': true,
                        },
                        {
                          'doctorId': 'd2',
                          'offeringId': 'o2',
                          'name': 'ডা. করিম',
                          'title': 'অনলাইন পরামর্শ',
                          'category': 'CONSULTATION',
                          'priceBdt': '300.00',
                          'bookingModes': ['SCHEDULED'],
                          'onlineAvailable': false,
                        },
                      ],
                    };
            } else if (uri.path == '/bookings/slots') {
              slotQueries.add(uri.queryParameters);
              data = {
                'slots': [
                  {'start': '2027-01-01T04:00:00Z'},
                  {'start': '2027-01-01T04:30:00Z'},
                  {'start': '2027-01-02T10:00:00Z'},
                ],
              };
            } else if (uri.path == '/bookings/quote') {
              data = {'totalBdt': 400, 'prepayBdt': 0};
            } else {
              throw StateError('Unexpected path $path');
            }
            return {'ok': true, 'data': data};
          },
        );
        await tester.pumpWidget(
          app(
            key,
            brightness,
            DoctorDiscoveryScreen(
              language: AppLanguage.bengali,
              api: api,
              pets: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String text) async {
          final target = find.text(text).last;
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tap('গরু');
        for (final mode in [
          'হোম ভিজিট',
          'অনলাইন কনসালটেশন',
          'ক্লিনিক সার্ভিস',
        ]) {
          expect(find.text(mode), findsOneWidget);
        }
        await capture(tester, key, 'modes-$suffix');

        await tap('অনলাইন কনসালটেশন');
        expect(find.text('ডা. করিম'), findsOneWidget);
        expect(find.text('৳৫০০'), findsOneWidget);
        expect(find.text('৳৮০০'), findsOneWidget);
        await capture(tester, key, 'online-$suffix');
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tap('ক্লিনিক সার্ভিস');
        expect(find.text('টিকাদান'), findsOneWidget);
        await capture(tester, key, 'clinic-$suffix');
        await tap('পরামর্শ');
        expect(find.text('টিকাদান'), findsNothing);
        await tap('চেম্বারে পরামর্শ');
        await tap('বুকিং করুন');
        expect(slotQueries.single, {'offeringId': 'c1'});
        expect(find.text('সকাল ১০:০০'), findsOneWidget);
        expect(find.text('বিকাল ৪:০০'), findsNothing);
        await tap('শুক্র ১ জানুয়ারি');
        await tap('শনি ২ জানুয়ারি');
        await tap('বিকাল ৪:০০');
        await capture(tester, key, 'booking-$suffix');
        expect(tester.takeException(), isNull);
      });

      testWidgets('home visit plan on profile $suffix', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 2600);
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          app(
            key,
            brightness,
            Scaffold(
              body: DoctorProfileContent(
                english: false,
                profile: {
                  'name': 'ডা. রহমান',
                  'degree': 'DVM',
                  'online': true,
                  'instantAvailable': true,
                  'scheduledEnabled': true,
                  'hasHours': true,
                  'clinic': {
                    'name': 'রহমান ভেট কেয়ার',
                    'address': 'কলেজ রোড, গোপালগঞ্জ',
                  },
                  'homePlan': [
                    for (var i = 0; i < 7; i++)
                      {
                        'date': '2027-01-0${i + 1}',
                        'startMinute': 540,
                        'endMinute': 720,
                        'freeSlots': i == 1 ? 0 : 5,
                        'area': {
                          'name': 'Kashiani',
                          'nameBn': i.isEven ? 'কাশিয়ানী' : 'মুকসুদপুর',
                        },
                      },
                  ],
                  'services': [
                    for (final (title, mode, species) in const [
                      ('অনলাইন পরামর্শ', 'ONLINE_CONSULTATION', 'cow'),
                      ('গরু — টিকাদান', 'HOME_VISIT', 'cow'),
                      ('চেম্বারে পরামর্শ', 'CLINIC_VISIT', 'goat'),
                    ])
                      {
                        'id': title,
                        'title': title,
                        'mode': mode,
                        'species': [species],
                        'priceBdt': '500.00',
                        'instantPriceBdt': '800.00',
                        'bookingModes': ['SCHEDULED', 'INSTANT'],
                      },
                  ],
                },
                onInstant: () {},
                onSchedule: () {},
                onService: (_, _) {},
                onHomeService: (_) {},
                onComplaint: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('হোম ভিজিটের শিডিউল'), findsOneWidget);
        expect(find.text('শুক্র ১ জানুয়ারি'), findsOneWidget);
        expect(find.text('ফাঁকা নেই'), findsOneWidget);
        expect(find.text('বৃহঃ ৭ জানুয়ারি'), findsNothing);
        await capture(tester, key, 'profile-$suffix');
        final more = find.text('পুরো শিডিউল দেখুন');
        await tester.ensureVisible(more);
        await tester.tap(more);
        await tester.pumpAndSettle();
        expect(find.text('বৃহঃ ৭ জানুয়ারি'), findsOneWidget);
        final goat = find.widgetWithText(ChoiceChip, 'ছাগল');
        await tester.ensureVisible(goat);
        await tester.tap(goat);
        await tester.pumpAndSettle();
        expect(find.text('গরু — টিকাদান'), findsNothing);
        expect(find.text('চেম্বারে পরামর্শ'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
