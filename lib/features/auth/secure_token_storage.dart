import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStore {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> write({required String accessToken, String? refreshToken});
  Future<void> clear();
}

class SecureTokenStorage implements TokenStore {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();
  static const accessKey = 'auth.access_token';
  static const refreshKey = 'auth.refresh_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAccessToken() async {
    try {
      return await _storage.read(key: accessKey);
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String?> readRefreshToken() async {
    try {
      return await _storage.read(key: refreshKey);
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    try {
      await _storage.write(key: accessKey, value: accessToken);
      if (refreshToken == null || refreshToken.isEmpty) {
        await _storage.delete(key: refreshKey);
      } else {
        await _storage.write(key: refreshKey, value: refreshToken);
      }
    } on MissingPluginException {
      return;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await Future.wait([
        _storage.delete(key: accessKey),
        _storage.delete(key: refreshKey),
      ]);
    } on MissingPluginException {
      return;
    }
  }
}
