import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/ration_preview_main.dart';

// Match the preview menu's pushed route, including the back button.
class PreviewRouteHost extends StatefulWidget {
  const PreviewRouteHost({
    required this.scene,
    this.english = false,
    super.key,
  });
  final String scene;
  final bool english;
  @override
  State<PreviewRouteHost> createState() => _PreviewRouteHostState();
}

class _PreviewRouteHostState extends State<PreviewRouteHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PreviewScene(scene: widget.scene, english: widget.english),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
