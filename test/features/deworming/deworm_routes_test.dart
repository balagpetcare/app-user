import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';

void main() {
  test('deworming history, events, and setup routes are registered', () {
    for (final name in [
      '/deworming/animals/animal-1/history',
      '/deworming/animals/animal-1/events',
      '/deworming/animals/animal-1/setup',
    ]) {
      expect(
        dewormingRoute(RouteSettings(name: name)),
        isNotNull,
        reason: name,
      );
    }
    expect(
      dewormingRoute(const RouteSettings(name: '/deworming/records/record-1')),
      isNull,
    );
  });
}
