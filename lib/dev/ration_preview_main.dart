// Run with flutter run -t lib/dev/ration_preview_main.dart.
// This entry point is deliberately unreachable from main.dart.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/ration/ration.dart';
import 'ration_fixtures.dart';

const previewScenes = [
  'library-empty',
  'library-full',
  'weight-missing',
  'weight-stale',
  'weight-ok',
  'wizard-1',
  'wizard-2',
  'wizard-3',
  'wizard-4',
  'wizard-5',
  'wizard-6-blocked',
  'wizard-7',
  'wizard-8',
  'wizard-9',
  'result',
  'add-feeds',
  'target-high',
  'active-none',
  'active-soft',
  'suspended',
  'lock-info',
  'emergency',
  'unavailable',
  'error',
];

void main() => runApp(const PreviewApp());

class PreviewApp extends StatefulWidget {
  const PreviewApp({super.key});
  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  final navigator = GlobalKey<NavigatorState>();
  Timer? timer;
  int index = 0;
  bool english = false;
  static const auto = bool.fromEnvironment('RATION_PREVIEW_AUTO');

  @override
  void initState() {
    super.initState();
    if (auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) => advance());
    }
  }

  void advance() {
    if (!mounted || index >= previewScenes.length) return;
    final scene = previewScenes[index++];
    navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => PreviewScene(scene: scene)),
      (route) => route.isFirst,
    );
    timer = Timer(const Duration(seconds: 3), () {
      // ADB capture harness waits for this marker.
      debugPrint('RATION_PREVIEW_READY $scene');
      timer = Timer(const Duration(seconds: 6), advance);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'NotoSansBengali',
      colorScheme: ColorScheme.fromSeed(seedColor: RationColors.primary),
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      fontFamily: 'NotoSansBengali',
      colorScheme: ColorScheme.fromSeed(
        seedColor: RationColors.primary,
        brightness: Brightness.dark,
      ),
    ),
    builder: (context, child) => RationTheme(
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Material(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: const SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Text(
                    'প্রিভিউ — নমুনা ডেটা',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: child!),
        ],
      ),
    ),
    home: Scaffold(
      appBar: AppBar(
        title: const Text('রেশন প্রিভিউ'),
        actions: [
          TextButton(
            onPressed: () => setState(() => english = !english),
            child: Text(english ? 'বাংলা' : 'English'),
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final scene in previewScenes)
            ListTile(
              title: Text(scene),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => navigator.currentState!.push(
                MaterialPageRoute<void>(
                  builder: (_) => PreviewScene(scene: scene, english: english),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class PreviewScene extends StatefulWidget {
  const PreviewScene({required this.scene, this.english = false, super.key});
  final String scene;
  final bool english;
  @override
  State<PreviewScene> createState() => _PreviewSceneState();
}

class _PreviewSceneState extends State<PreviewScene> {
  String copy(String bn, String en) => widget.english ? en : bn;
  late final fixture = RationFixtures(widget.scene);
  late final auth = fixture.createAuth();
  late final api = RationApi(auth);
  final session = ValueNotifier<String?>('sample');
  late final controller = RationController(api, session, () => session.value);
  late final Future<void> ready = prepare();
  late final Future<RationResult> resultFuture = RationResultFuture.forScene(
    api,
  );
  bool dialogOpened = false;
  void openScene(String scene) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PreviewScene(scene: scene, english: widget.english),
      ),
    );
  }

  Future<void> prepare() async {
    await controller.load();
    if (controller.failure != null) return;
    await controller.chooseAnimal(RationFixtures.animal);
    controller.milk = 8;
  }

  @override
  void dispose() {
    controller.dispose();
    session.dispose();
    auth.dispose();
    super.dispose();
  }

  Future<void> seedWizard(RationController c) async {
    final step = widget.scene.startsWith('weight-')
        ? 2
        : int.tryParse(widget.scene.split('-')[1]) ?? 1;
    if (step > 1) {
      await c.chooseAnimal(RationFixtures.animal);
      c.milk = 8;
    }
    if (widget.scene == 'wizard-6-blocked') {
      c.selected.remove('D');
    }
    c.go(step);
  }

  @override
  Widget build(BuildContext context) {
    final scene = widget.scene;
    if (scene.startsWith('wizard-') ||
        scene.startsWith('weight-') ||
        scene == 'unavailable' ||
        scene == 'error') {
      return RationFlow(
        api: api,
        session: session,
        userId: () => session.value,
        tr: copy,
        farmId: 'sample-farm',
        onReady: scene.startsWith('wizard-') || scene.startsWith('weight-')
            ? seedWizard
            : null,
      );
    }
    return FutureBuilder<void>(
      future: ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || controller.failure != null) {
          return Scaffold(
            body: Text(controller.failure?.bn ?? 'প্রিভিউ ত্রুটি'),
          );
        }
        if (scene.startsWith('library-')) {
          return RationLibraryPage(controller: controller, tr: copy);
        }
        if (scene.startsWith('weight-')) {
          return RationWeightPage(controller: controller, tr: copy);
        }
        if (scene.startsWith('active-') || scene == 'suspended') {
          return RationActivePage(
            controller: controller,
            tr: copy,
            onRecalculate: () => openScene('wizard-1'),
          );
        }
        if (scene == 'lock-info' || scene == 'emergency') {
          if (!dialogOpened) {
            dialogOpened = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              if (scene == 'emergency') {
                emergencyDialog(context, copy);
              } else {
                showRationLockInfo(context, copy);
              }
            });
          }
          return Scaffold(
            appBar: AppBar(
              title: Text(scene == 'lock-info' ? 'লক তথ্য' : 'জরুরি অনুরোধ'),
            ),
            body: Center(
              child: FilledButton(
                onPressed: () => scene == 'emergency'
                    ? emergencyDialog(context, copy)
                    : showRationLockInfo(context, copy),
                child: Text(
                  scene == 'emergency' ? 'জরুরি বদল চাই' : 'বিস্তারিত',
                ),
              ),
            ),
          );
        }
        return FutureBuilder<RationResult>(
          future: resultFuture,
          builder: (context, result) {
            if (result.hasError) {
              return const Scaffold(body: Text('নমুনা ফলাফল পাওয়া যায়নি'));
            }
            if (!result.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final value = result.data!;
            if (value.advice != null) {
              return NoRationPage(
                advice: value.advice,
                animalName: controller.animalName,
                description: 'দুধেল',
                catalogue: controller.catalogue,
                tr: copy,
                onAdd: (codes) async {
                  await api.addFeeds(codes);
                  if (mounted) openScene('result');
                },
                onChoose: () => openScene('wizard-6-blocked'),
                onTarget: () => openScene('wizard-4'),
              );
            }
            return RationResultPage(
              result: value,
              animalName: controller.animalName,
              animalDescription: 'দুধেল',
              tr: copy,
              onSave: (_) async => openScene('active-soft'),
              onDraft: (_) async {},
              onProduct: (code) => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RationProductPage(
                    controller: controller,
                    code: code,
                    tr: copy,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class RationResultFuture {
  static Future<RationResult> forScene(RationApi api) => api.calculate(
    const RationRequest(
      'sample-cow',
      RationAnimalInput(purpose: 'DAIRY', breedGroup: 'CROSSBRED'),
    ),
  );
}
