typedef DewormJson = Map<String, dynamic>;

DewormJson dewormJsonObject(dynamic value) {
  if (value is! Map) throw const FormatException('Expected JSON object.');
  return Map<String, dynamic>.from(value);
}

List<T> dewormJsonList<T>(dynamic value, T Function(DewormJson) parse) {
  if (value is! List) throw const FormatException('Expected JSON array.');
  return value.map((entry) => parse(dewormJsonObject(entry))).toList();
}

class DewormError {
  const DewormError(this.code, this.message);
  final String code, message;
  factory DewormError.fromJson(DewormJson j) =>
      DewormError(j['code'] as String, j['message'] as String);
  DewormJson toJson() => {'code': code, 'message': message};
}
