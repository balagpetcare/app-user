import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:telemed_mobile/telemed_mobile.dart';

File materialFont() {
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

Future<TelemedJson> fixture(
  String method,
  String path, [
  TelemedJson? body,
]) async {
  if (path.startsWith('/api/telemed/chat/sessions')) {
    return {
      'sessions': [
        {
          'consultationId': 'c1',
          'conversationId': 'conv_c1',
          'peerName': 'ডা. সামিরা রহমান',
          'consultationStatus': 'IN_PROGRESS',
          'unread': 2,
          'lastMessage': {
            'type': 'TEXT',
            'text': 'প্রাণীটি এখন কেমন আছে?',
            'createdAt': '2026-12-18T09:30:00Z',
          },
        },
        {
          'consultationId': 'c2',
          'peerName': 'ডা. নাবিলা হক',
          'peerDoctorProfileId': 'd2',
          'consultationStatus': 'COMPLETED',
          'unread': 0,
          'sessionDate': '2026-12-17T09:30:00Z',
        },
      ],
      'nextCursor': null,
    };
  }
  if (path == '/api/telemed/chat/inbox') {
    return {
      'conversations': [
        {
          'consultationId': 'c1',
          'conversationId': 'conv_c1',
          'peerName': 'ডা. সামিরা রহমান',
          'consultationStatus': 'IN_PROGRESS',
          'unread': 2,
          'lastMessage': {
            'type': 'TEXT',
            'text': 'প্রাণীটি এখন কেমন আছে?',
            'createdAt': '2026-12-18T09:30:00Z',
          },
        },
        {
          'consultationId': 'c2',
          'conversationId': 'conv_c2',
          'peerName': 'ডা. নাবিলা হক',
          'peerDoctorProfileId': 'd2',
          'consultationStatus': 'COMPLETED',
          'unread': 0,
          'lastMessage': {
            'type': 'TEXT',
            'text': 'ধন্যবাদ',
            'createdAt': '2026-12-17T09:30:00Z',
          },
        },
      ],
    };
  }
  if (path.contains('/instant/mine') || path.endsWith('/appointments/mine')) {
    return {};
  }
  if (path.endsWith('/direct/threads')) return {'threads': []};
  if (path.endsWith('/conversation')) {
    return {
      'id': 'conv_c1',
      'status': 'IN_PROGRESS',
      'canMessage': true,
      'isDoctor': true,
      'peer': {'userId': 'patient', 'name': 'রহিম উদ্দিন'},
      'readUpTo': {'patient': 1},
    };
  }
  if (path.contains('/messages?')) {
    return {
      'messages': [
        {
          'id': 'm1',
          'seq': 1,
          'mine': false,
          'type': 'TEXT',
          'text': 'আমার বিড়ালটি খাচ্ছে না।',
          'createdAt': '2026-12-18T09:30:00Z',
        },
        {
          'id': 'm2',
          'seq': 2,
          'mine': true,
          'type': 'TEXT',
          'text': 'কতক্ষণ ধরে এমন হচ্ছে?',
          'createdAt': '2026-12-18T09:31:00Z',
        },
      ],
    };
  }
  if (path.endsWith('/reactions')) return {'reactions': []};
  if (method == 'POST') return {};
  throw StateError('Unexpected request $method $path');
}

Future<Uint8List> noDownload(String path) async => throw StateError('No file');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(await materialFont().readAsBytes()),
          ),
        ))
        .load();
  });

  testWidgets('accept opens chat only after the server confirms', (
    tester,
  ) async {
    final calls = <String>[];
    Future<TelemedJson> request(
      String method,
      String path, [
      TelemedJson? body,
    ]) async {
      calls.add('$method $path');
      return fixture(method, path, body);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => acceptInstantAndChat(
                context,
                request: request,
                download: noDownload,
                english: true,
                consultationId: 'c1',
              ),
              child: const Text('Accept'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(calls.first, 'POST /api/telemed/instant/consultations/c1/accept');
    expect(calls[1], 'GET /api/telemed/chat/consultations/c1/conversation');
    expect(find.byType(TelemedChatPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('chat sends a message and opens doctor follow-up options', (
    tester,
  ) async {
    final sent = <TelemedJson>[];
    Future<TelemedJson> request(
      String method,
      String path, [
      TelemedJson? body,
    ]) async {
      if (method == 'POST' && path.endsWith('/messages')) sent.add(body!);
      return fixture(method, path, body);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: TelemedChatPage(
          request: request,
          download: noDownload,
          english: true,
          conversationId: 'conv_c1',
          consultationId: 'c1',
          peer: 'Rahim',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Follow-up message');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(sent.single['text'], 'Follow-up message');
    expect(sent.single['clientMsgId'], isNotEmpty);
    await tester.tap(find.byTooltip('Session options'));
    await tester.pumpAndSettle();
    expect(find.text('Request a review'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('patient submits feedback for a completed session', (
    tester,
  ) async {
    final submitted = <TelemedJson>[];
    Future<TelemedJson> request(
      String method,
      String path, [
      TelemedJson? body,
    ]) async {
      if (path.endsWith('/conversation')) {
        return {
          'id': 'conv_c1',
          'status': 'COMPLETED',
          'canMessage': false,
          'isDoctor': false,
          'peer': {'userId': 'doctor', 'name': 'Doctor'},
          'readUpTo': {},
        };
      }
      if (path.endsWith('/review')) {
        if (method == 'POST') {
          submitted.add(body!);
          return {
            'review': {'status': 'PENDING'},
          };
        }
        return {'review': null};
      }
      return fixture(method, path, body);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: TelemedChatPage(
          request: request,
          download: noDownload,
          english: true,
          conversationId: 'conv_c1',
          consultationId: 'c1',
          peer: 'Doctor',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Session options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Session feedback'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 / 5'));
    await tester.enterText(find.byType(TextField).last, 'Helpful');
    await tester.tap(find.text('Submit review'));
    await tester.pumpAndSettle();
    expect(submitted.single, {'rating': 5, 'comment': 'Helpful'});
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('inbox loads older sessions without duplicating entries', (
    tester,
  ) async {
    Future<TelemedJson> request(
      String method,
      String path, [
      TelemedJson? body,
    ]) async {
      if (path.startsWith('/api/telemed/chat/sessions?')) {
        return {
          'sessions': [
            {'consultationId': 'c1', 'peerName': 'Duplicate'},
            {
              'consultationId': 'c3',
              'peerName': 'Older doctor',
              'consultationStatus': 'COMPLETED',
            },
          ],
          'nextCursor': null,
        };
      }
      if (path == '/api/telemed/chat/sessions') {
        final data = await fixture(method, path, body);
        return {...data, 'nextCursor': 'cursor'};
      }
      return fixture(method, path, body);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: TelemedInbox(
          request: request,
          download: noDownload,
          english: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load older sessions'));
    await tester.pumpAndSettle();
    expect(find.text('Older doctor'), findsOneWidget);
    expect(find.text('Duplicate'), findsNothing);
    expect(find.text('Load older sessions'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('chat remains available without a calling provider', (
    tester,
  ) async {
    Future<TelemedJson> request(
      String method,
      String path, [
      TelemedJson? body,
    ]) async {
      if (path.endsWith('/conversation')) {
        return {
          'id': 'conv_c1',
          'status': 'IN_PROGRESS',
          'canMessage': true,
          'callsConfigured': false,
          'isDoctor': false,
          'peer': {'userId': 'doctor', 'name': 'Doctor'},
          'readUpTo': {},
        };
      }
      return fixture(method, path, body);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: TelemedChatPage(
          request: request,
          download: noDownload,
          english: true,
          conversationId: 'conv_c1',
          consultationId: 'c1',
          peer: 'Doctor',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Audio call'), findsNothing);
    expect(find.byTooltip('Video call'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        for (final surface in ['inbox', 'chat', 'request']) {
          testWidgets(
            'consultation $surface $width ${brightness.name} $english',
            (tester) async {
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = Size(width.toDouble(), 800);
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final key = GlobalKey();
              await tester.pumpWidget(
                MaterialApp(
                  theme: PraniDoctorUserApp.themeFor(brightness),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(english ? 1 : 1.3),
                    ),
                    child: RepaintBoundary(key: key, child: child!),
                  ),
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: Center(
                        child: TextButton(
                          onPressed: () {
                            if (surface == 'request') {
                              showDialog<String>(
                                context: context,
                                builder: (_) => InstantCallDialog(
                                  english: english,
                                  request: {
                                    'peerName': 'রহিম উদ্দিন',
                                    'intakeAnimalType': 'বিড়াল',
                                    'respondBy': DateTime.now()
                                        .add(const Duration(minutes: 10))
                                        .toIso8601String(),
                                  },
                                ),
                              );
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => surface == 'inbox'
                                      ? TelemedInbox(
                                          request: fixture,
                                          download: noDownload,
                                          english: english,
                                          onBookDoctor: (_) {},
                                        )
                                      : TelemedChatPage(
                                          request: fixture,
                                          download: noDownload,
                                          english: english,
                                          conversationId: 'conv_c1',
                                          consultationId: 'c1',
                                          peer: 'রহিম উদ্দিন',
                                        ),
                                ),
                              );
                            }
                          },
                          child: const Text('Open'),
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 500));
              await tester.tap(find.text('Open'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pump(const Duration(milliseconds: 500));
              if (surface == 'request') {
                expect(find.byType(InstantCallDialog), findsOneWidget);
              }
              if (surface == 'inbox') {
                expect(find.text('ডা. সামিরা রহমান'), findsOneWidget);
              }
              if (surface == 'chat') {
                expect(find.text('আমার বিড়ালটি খাচ্ছে না।'), findsOneWidget);
              }
              expect(tester.takeException(), isNull);
              if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
                await tester.runAsync(() async {
                  final boundary =
                      key.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary;
                  final image = await boundary.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory('../reports/consultation-ui')
                    ..createSync(recursive: true);
                  File(
                    '${dir.path}/$surface-$width-${brightness.name}-${english ? 'en' : 'bn'}.png',
                  ).writeAsBytesSync(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }
              await tester.pumpWidget(const SizedBox.shrink());
            },
          );
        }
      }
    }
  }
}
