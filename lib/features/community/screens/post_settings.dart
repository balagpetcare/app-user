import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../../pd_ui/pd_ui.dart';
import '../widgets/community_widgets.dart';

/// Post settings (design 15): audience (everyone / followers only), comments
/// on/off, sharing on/off — saved to the backend for a specific post. When
/// [postId] is empty the screen acts as a live composer preview and reports
/// changes through [onChanged].
class CommunityPostSettingsScreen extends StatefulWidget {
  const CommunityPostSettingsScreen({
    super.key,
    this.api,
    this.postId = '',
    this.audience = 'EVERYONE',
    this.commentsEnabled = true,
    this.sharingEnabled = true,
    this.onChanged,
  });
  final CommunityApi? api;
  final String postId;
  final String audience;
  final bool commentsEnabled;
  final bool sharingEnabled;
  final void Function(String audience, bool comments, bool sharing)? onChanged;

  @override
  State<CommunityPostSettingsScreen> createState() =>
      _CommunityPostSettingsScreenState();
}

class _CommunityPostSettingsScreenState
    extends State<CommunityPostSettingsScreen> {
  CommunityApi? _api;
  late bool _followersOnly = widget.audience == 'FOLLOWERS';
  late bool _comments = widget.commentsEnabled;
  late bool _sharing = widget.sharingEnabled;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api ??= widget.api ?? CommunityScope.of(context);
  }

  void _changed() {
    if (widget.onChanged != null) {
      widget.onChanged!(
        _followersOnly ? 'FOLLOWERS' : 'EVERYONE',
        _comments,
        _sharing,
      );
    }
  }

  Future<void> _save() async {
    final api = _api;
    final postId = widget.postId;
    if (api == null || postId.isEmpty || _busy) return;
    setState(() {
      _busy = true;
    });
    try {
      await api.updatePost(
        postId,
        audience: _followersOnly ? 'FOLLOWERS' : 'EVERYONE',
        commentsEnabled: _comments,
        sharingEnabled: _sharing,
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সেটিংস সংরক্ষণ হয়েছে।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।'),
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
    final editable = _api != null && widget.postId.isNotEmpty;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'পোস্ট সেটিংস',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.line),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: RadioGroup<bool>(
                groupValue: _followersOnly,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _followersOnly = value);
                  _changed();
                },
                child: Column(
                  children: [
                    RadioListTile<bool>(
                      title: const Text(
                        'সবার জন্য',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'যে কেউ পোস্টটি দেখতে পারবে',
                        style: TextStyle(fontSize: 13, color: colors.muted),
                      ),
                      value: false,
                      activeColor: colors.primary,
                    ),
                    Divider(height: 1, color: colors.line),
                    RadioListTile<bool>(
                      title: const Text(
                        'শুধু অনুসরণকারীরা',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'শুধু আপনার অনুসরণকারীরা দেখতে পারবে',
                        style: TextStyle(fontSize: 13, color: colors.muted),
                      ),
                      value: true,
                      activeColor: colors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.line),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(
                      'মন্তব্য চালু',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'যে কেউ মন্তব্য করতে পারবে',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                    value: _comments,
                    activeTrackColor: colors.primary,
                    onChanged: (value) {
                      setState(() => _comments = value);
                      _changed();
                    },
                  ),
                  Divider(height: 1, color: colors.line),
                  SwitchListTile(
                    title: const Text(
                      'শেয়ার চালু',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'যে কেউ পোস্টটি শেয়ার করতে পারবে',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                    value: _sharing,
                    activeTrackColor: colors.primary,
                    onChanged: (value) {
                      setState(() => _sharing = value);
                      _changed();
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (editable) ...[
            FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('সংরক্ষণ করুন'),
            ),
            const SizedBox(height: 14),
          ],
          const PdBanner(
            message: 'চিকিৎসা সংক্রান্ত প্রশ্ন কমিউনিটিতে জিজ্ঞেস করবেন না। খামারের রেকর্ড কখনো ফিডে যাবে না।',
            tone: PdTone.warn,
          ),
        ],
      ),
    );
  }
}
