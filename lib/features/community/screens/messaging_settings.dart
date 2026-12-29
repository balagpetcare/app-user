import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../widgets/community_widgets.dart';
import 'blocks.dart';

/// Doctor messaging setting (design 09): "বার্তা গ্রহণ করুন" toggle. Only
/// doctors get the switch — the backend answers `{isDoctor,acceptsMessages}`
/// and PATCH is 403 for non-doctors. Reachable from the user-app inbox
/// settings icon; non-doctors see an informational screen instead.
class CommunityMessagingSettingsScreen extends StatefulWidget {
  const CommunityMessagingSettingsScreen({super.key, this.api});
  final CommunityApi? api;

  @override
  State<CommunityMessagingSettingsScreen> createState() =>
      _CommunityMessagingSettingsScreenState();
}

class _CommunityMessagingSettingsScreenState
    extends State<CommunityMessagingSettingsScreen> {
  CommunityApi? _api;
  bool? _accepts;
  bool? _isDoctor;
  bool _busy = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api ??= widget.api ?? CommunityScope.of(context);
  }

  Future<void> _load() async {
    final api = _api;
    if (api == null) return;
    try {
      final setting = await api.messagingSettingFull();
      if (!mounted) return;
      setState(() {
        _isDoctor = setting['isDoctor'] == true;
        _accepts = setting['acceptsMessages'] is bool
            ? setting['acceptsMessages'] as bool
            : true;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _isDoctor = false;
        _accepts = true;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _toggle(bool value) async {
    final api = _api;
    if (api == null || _busy) return;
    setState(() {
      _busy = true;
      _accepts = value;
    });
    try {
      await api.setMessaging(value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _accepts = !value);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সেটিংস সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final accepts = _accepts ?? true;
    final isDoctor = _isDoctor ?? false;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'বার্তা সেটিংস',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loaded && !isDoctor)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.line),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: colors.infoInk),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'বার্তা গ্রহণের সুবিধা শুধু ডাক্তারদের জন্য।',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            )
          else if (_loaded)
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.line),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  title: const Text(
                    'বার্তা গ্রহণ করুন',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    accepts
                        ? 'চালু আছে। বন্ধ করলে নতুন বার্তা আসবে না, আগেরগুলো থাকবে।'
                        : 'আপনি বর্তমানে নতুন বার্তা পাচ্ছেন না।',
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                  value: accepts,
                  onChanged: _busy ? null : _toggle,
                  activeTrackColor: colors.primary,
                ),
              ),
            ),
          const CommunityMessageRules(),
          if (_api != null) CommunityBlocksTile(api: _api!),
        ],
      ),
    );
  }
}
