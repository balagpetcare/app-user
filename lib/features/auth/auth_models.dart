import 'dart:convert';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.area,
    this.locale,
    this.role,
    this.profileComplete,
    this.address,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String phone;
  final String? email;
  final String? area;
  final String? locale;
  final String? role;
  final bool? profileComplete;
  final Map<String, dynamic>? address;
  final String? avatarUrl;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String?,
    area: json['area'] as String?,
    locale: json['locale'] as String?,
    role: json['role'] as String?,
    profileComplete: json['profileComplete'] as bool?,
    address: json['address'] is Map
        ? Map<String, dynamic>.from(json['address'] as Map)
        : null,
    avatarUrl:
        (json['profilePhotoUrl'] ??
                json['profilePhotoThumbUrl'] ??
                json['avatarUrl'])
            as String?,
  );
}

class AuthTokens {
  const AuthTokens({required this.accessToken, this.refreshToken});
  final String accessToken;
  final String? refreshToken;

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    final access = json['accessToken'];
    if (access is! String || access.isEmpty) {
      throw const FormatException('Missing access token.');
    }
    final refresh = json['refreshToken'];
    return AuthTokens(
      accessToken: access,
      refreshToken: refresh is String && refresh.isNotEmpty ? refresh : null,
    );
  }
}

Map<String, dynamic> authObject(dynamic value) {
  if (value is! Map) throw const FormatException('Invalid server response.');
  final envelope = Map<String, dynamic>.from(value);
  if (envelope['ok'] != true || envelope['data'] is! Map) {
    throw const FormatException('Invalid server response.');
  }
  return Map<String, dynamic>.from(envelope['data'] as Map);
}

String authJson(Object value) => jsonEncode(value);
