import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/main.dart';

void main() {
  testWidgets('shows user app foundation without claiming live services', (tester) async {
    await tester.pumpWidget(const PraniDoctorUserApp());
    expect(find.text('Prani Doctor'), findsOneWidget);
    expect(find.textContaining('যাচাইকৃত ব্যাকএন্ড সংযোগ ছাড়া'), findsOneWidget);
  });
}
