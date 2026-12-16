import 'package:material_ui/material_ui.dart';

void main() => runApp(const PraniDoctorUserApp());

class PraniDoctorUserApp extends StatelessWidget {
  const PraniDoctorUserApp({super.key});

  static const _forest = Color(0xFF14532D);
  static const _gold = Color(0xFFC9A227);
  static const _orange = Color(0xFFE8711A);

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Prani Doctor',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _forest,
            primary: _forest,
            secondary: _gold,
            tertiary: _orange,
            surface: Colors.white,
          ),
          useMaterial3: true,
        ),
        home: const _FoundationScreen(),
      );
}

class _FoundationScreen extends StatelessWidget {
  const _FoundationScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Prani Doctor')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'স্বাস্থ্যসেবা ও খামার ব্যবস্থাপনা\n\n'
              'নতুন অ্যাপ ভিত্তি প্রস্তুত। যাচাইকৃত ব্যাকএন্ড সংযোগ ছাড়া '
              'কোনো সেবা সক্রিয় নয়।',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}
