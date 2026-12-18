import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/main.dart';

void main() {
  test(
    'accepts private HTTP only for development and HTTPS for deployment',
    () {
      String normalize(String value, bool debug) =>
          AppConfig.normalizeApiOrigin(value, allowLocalHttp: debug);
      expect(
        normalize('http://192.168.10.111:3000/', true),
        'http://192.168.10.111:3000',
      );
      expect(normalize('http://10.0.2.2:3000', true), 'http://10.0.2.2:3000');
      expect(normalize('http://192.168.10.111:3000', false), '');
      expect(normalize('http://example.com', true), '');
      expect(normalize('https://example.com/', false), 'https://example.com');
      expect(normalize('https://example.com/api', false), '');
      expect(normalize('https://user@example.com', false), '');
      expect(normalize('', true), '');
    },
  );
}
