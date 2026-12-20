import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'discovery_animals.dart';

Future<void> precacheDiscoveryArt(
  WidgetTester tester,
  BuildContext context,
) async {
  await tester.runAsync(() async {
    await Future.wait([
      for (final animal in discoveryAnimals)
        precacheImage(
          AssetImage(
            'assets/images/animals/category_${animal['imageKey']}_photo.webp',
          ),
          context,
        ),
    ]);
  });
  await tester.pumpAndSettle();
}
