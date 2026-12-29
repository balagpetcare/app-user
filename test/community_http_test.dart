import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/features/community/community_api.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
  @override
  Future<void> clear() async {}
}

class _Server {
  _Server(this.server);
  final HttpServer server;
  final paths = <String>[];
  final bodies = <String, Map<String, dynamic>>{};
  Future<void> handle(HttpRequest request) async {
    paths.add(
      '${request.method} ${request.uri.path}${request.uri.hasQuery ? '?${request.uri.query}' : ''}',
    );
    final raw = await utf8.decoder.bind(request).join();
    if (raw.isNotEmpty &&
        request.headers.contentType?.mimeType == 'application/json') {
      bodies[request.uri.path] = jsonDecode(raw) as Map<String, dynamic>;
    }
    final path = request.uri.path;
    final method = request.method;
    if (method == 'PUT' && path.startsWith('/signed/')) {
      request.response.statusCode = 200;
      request.response.headers.set(HttpHeaders.etagHeader, 'etag');
      await request.response.close();
      return;
    }
    dynamic data;
    if (path == '/api/mobile/community/status') {
      data = {'enabled': true, 'userId': 'u1', 'isDoctor': false, 'tags': []};
    } else if (path == '/api/mobile/community/home' ||
        path == '/api/mobile/community/feed') {
      data = {'items': [], 'nextCursor': null};
    } else if (path == '/api/mobile/community/posts' && method == 'POST') {
      data = {
        'id': 'p1',
        'authorId': 'u1',
        'authorName': 'User',
        'bodyText': 'hello',
        'kind': 'TEXT',
        'status': 'PUBLISHED',
        'tags': ['CATTLE'],
        'createdAt': '2026-12-29T00:00:00Z',
        'media': [],
        'commentsEnabled': true,
        'sharingEnabled': true,
      };
    } else if (path.startsWith('/api/mobile/community/posts/') &&
        path.endsWith('/comments') &&
        method == 'POST') {
      final body = bodies[path] ?? const <String, dynamic>{};
      data = {
        'id': 'c1',
        'postId': 'p1',
        'authorId': 'u1',
        'authorName': 'User',
        'bodyText': body['bodyText'] ?? 'nice',
        'parentId': body['parentId'],
        'createdAt': '2026-12-29T00:00:00Z',
        'mine': true,
      };
    } else if (path.endsWith('/comments') && method == 'GET') {
      data = {'items': []};
    } else if (path == '/api/mobile/community/comments/c1' &&
        method == 'DELETE') {
      data = {};
    } else if (path.contains('/messages/conversations')) {
      data = [];
    } else if (path.endsWith('/shares')) {
      data = {'shareCount': 1};
    } else if (path == '/api/mobile/community/courses') {
      data = [];
    } else if (path.endsWith('/purchase')) {
      data = {'status': 'OWNED'};
    } else if (path.endsWith('/playback')) {
      data = {
        'playlistUrl': '/api/media/playlist.m3u8',
        'posterUrl': '/api/media/poster.jpg',
        'expiresAt': '2099-01-01T00:00:00Z',
        'durationSec': 30,
        'resumeAt': 0,
      };
    } else if (path == '/api/mobile/upload') {
      data = {'mediaId': 'photo1'};
    } else if (path == '/api/media/uploads') {
      final body = bodies['/api/media/uploads'] ?? const <String, dynamic>{};
      if ((body['fileName'] ?? '').toString().contains('multi')) {
        data = {
          'uploadId': 'u2',
          'mode': 'MULTIPART',
          'partSizeBytes': 2,
          'partCount': 2,
        };
      } else {
        data = {
          'uploadId': 'u1',
          'mode': 'SINGLE',
          'uploadUrl': 'http://${server.address.host}:${server.port}/signed/u1',
        };
      }
    } else if (path.startsWith('/api/media/uploads/') &&
        path.endsWith('/parts') &&
        method == 'POST') {
      data = {
        'parts': [
          {
            'partNumber': 1,
            'url': 'http://${server.address.host}:${server.port}/signed/p1',
          },
          {
            'partNumber': 2,
            'url': 'http://${server.address.host}:${server.port}/signed/p2',
          },
        ],
      };
    } else if (path.endsWith('/complete')) {
      data = {'mediaId': 'video1'};
    } else {
      request.response.statusCode = 404;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'ok': false,
          'error': {'code': 'NOT_FOUND', 'message': 'not found'},
        }),
      );
      await request.response.close();
      return;
    }
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode({'ok': true, 'data': data}));
    await request.response.close();
  }
}

void main() {
  test('real HTTP community paths and envelopes', () async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    final harness = _Server(server);
    server.listen(harness.handle);
    final auth = AuthApi(
      baseUrl: 'http://127.0.0.1:${server.port}',
      storage: _Store(),
    );
    try {
      final api = CommunityApi(auth);
      expect((await api.status()).enabled, isTrue);
      expect((await api.homeFeed()).items, isEmpty);
      await api.createPost(
        bodyText: 'hello',
        tags: ['CATTLE'],
        clientPostId: 'client-1',
      );
      expect(await api.comments('p1'), isEmpty);
      final added = await api.addComment(
        'p1',
        'nice',
        clientCommentId: 'comment-1',
      );
      expect(added.id, 'c1');
      expect(added.bodyText, 'nice');
      expect(added.mine, isTrue);
      await api.deleteComment('c1');
      await api.share('p1');
      expect(await api.inbox(), isEmpty);
      expect(await api.courses(), isEmpty);
      expect((await api.purchaseCourse('c1'))['status'], 'OWNED');
      expect(
        (await api.lessonPlayback('c1', 'l1'))['playlistUrl'],
        startsWith('/api/'),
      );
      expect(await api.uploadPhoto([1, 2, 3], 'image/jpeg'), 'photo1');
      final file = File('${Directory.systemTemp.path}/community-http.mp4')
        ..writeAsBytesSync(Uint8List.fromList([1, 2, 3]));
      expect(
        await api.uploadVideo(
          PlatformFile(name: 'x.mp4', size: 3, path: file.path),
        ),
        'video1',
      );
      // MULTIPART video upload: init with mode/partCount, signed parts, real
      // PUTs to the signed URLs and a complete call.
      final multiFile = File('${Directory.systemTemp.path}/community-http-multi.mp4')
        ..writeAsBytesSync(Uint8List.fromList([1, 2, 3, 4]));
      expect(
        await api.uploadVideo(
          PlatformFile(name: 'multi.mp4', size: 4, path: multiFile.path),
        ),
        'video1',
      );
      expect(harness.paths, contains('GET /api/mobile/community/status'));
      expect(harness.paths, contains('POST /api/media/uploads'));
      expect(harness.paths, contains('PUT /signed/u1'));
      expect(harness.paths, contains('POST /api/media/uploads/u2/parts'));
      expect(harness.paths, contains('PUT /signed/p1'));
      expect(harness.paths, contains('PUT /signed/p2'));
      expect(harness.paths, contains('POST /api/media/uploads/u2/complete'));
      expect(harness.bodies['/api/mobile/community/posts']!['tags'], [
        'CATTLE',
      ]);
      // Comments add/delete hit the right routes and bodies.
      expect(harness.paths, contains('POST /api/mobile/community/posts/p1/comments'));
      expect(harness.paths, contains('DELETE /api/mobile/community/comments/c1'));
      expect(
        harness.bodies['/api/mobile/community/posts/p1/comments']!['parentId'],
        isNull,
      );
      expect(
        harness.bodies['/api/mobile/community/posts/p1/comments']!['clientCommentId'],
        'comment-1',
      );
      file.deleteSync();
      multiFile.deleteSync();
    } finally {
      auth.dispose();
      await server.close(force: true);
    }
  });

  test('real HTTP error envelope', () async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((request) async {
      request.response.statusCode = 422;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'ok': false,
          'error': {'code': 'BAD', 'message': 'bad'},
        }),
      );
      await request.response.close();
    });
    final auth = AuthApi(
      baseUrl: 'http://127.0.0.1:${server.port}',
      storage: _Store(),
    );
    try {
      final api = CommunityApi(auth);
      await expectLater(
        api.createPost(bodyText: 'x', clientPostId: 'x'),
        throwsA(isA<CommunityApiException>()),
      );
    } finally {
      auth.dispose();
      await server.close(force: true);
    }
  });
}
