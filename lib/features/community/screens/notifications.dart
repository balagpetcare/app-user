import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'chat.dart';
import 'comments.dart';
import 'course.dart';
import 'profile.dart';

/// Community notifications with two tabs: সাধারণ (GENERAL) and খামার (FARM).
/// Design 02 / 03. Each tab shows its items with the server-provided `title`;
/// tapping marks an item read and routes by `type` using the ids in `payload`.
/// "সব পড়া হয়েছে" sends `{all:true,scope}`.
class CommunityNotificationsScreen extends StatefulWidget {
  const CommunityNotificationsScreen({super.key, this.api});
  final CommunityApi? api;

  @override
  State<CommunityNotificationsScreen> createState() =>
      _CommunityNotificationsScreenState();
}

class _CommunityNotificationsScreenState
    extends State<CommunityNotificationsScreen> {
  CommunityApi? _api;
  String _scope = 'GENERAL';
  Future<List<CommunityNotificationItem>>? _future;
  bool _markingAll = false;
  CommunityUnread _unread = const CommunityUnread();

  Future<void> _loadUnread() async {
    final api = _api;
    if (api == null) return;
    try {
      final unread = await api.unreadCounts();
      if (mounted) setState(() => _unread = unread);
    } catch (_) {
      // The list below still works without the counters.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) {
        _future = api.notifications(_scope);
        _loadUnread();
      }
    }
  }

  void _reload() {
    final api = _api;
    if (api == null) return;
    setState(() {
      _future = api.notifications(_scope);
    });
    _loadUnread();
  }

  void _selectTab(int index) {
    final api = _api;
    if (api == null) return;
    final scope = index == 0 ? 'GENERAL' : 'FARM';
    setState(() {
      _scope = scope;
      _future = api.notifications(scope);
    });
  }

  Future<void> _markAllRead() async {
    final api = _api;
    if (api == null || _markingAll) return;
    setState(() => _markingAll = true);
    try {
      await api.markNotificationsRead(const [], all: true, scope: _scope);
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সব পড়া হিসেবে চিহ্নিত করা যায়নি।'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _openItem(CommunityNotificationItem item) async {
    final api = _api;
    if (api == null) return;
    if (!item.read) {
      try {
        await api.markNotificationsRead([item.id]);
      } catch (_) {
        // Opening matters more than the read mark.
      }
      if (!mounted) return;
    }
    final page = await _pageFor(api, item);
    if (!mounted) return;
    if (page != null) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => page));
    }
    if (mounted && (page != null || !item.read)) _reload();
  }

  /// The page a notification opens. The server sends types such as POST_LIKE
  /// or COURSE_REVIEWED; the ids in the payload say where to go.
  Future<Widget?> _pageFor(
    CommunityApi api,
    CommunityNotificationItem item,
  ) async {
    String id(String key) => (item.payload[key] ?? '').toString();
    if (id('conversationId').isNotEmpty) {
      final name = id('actorName');
      return CommunityChatScreen(
        api: api,
        conversationId: id('conversationId'),
        peerName: name.isEmpty ? 'সদস্য' : name,
      );
    }
    if (id('postId').isNotEmpty) {
      try {
        final post = await api.post(id('postId'));
        return CommunityCommentsScreen(api: api, post: post);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('পোস্টটি আর নেই, অথবা এখন খোলা যাচ্ছে না।'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return null;
      }
    }
    if (id('courseId').isNotEmpty) {
      return CommunityCourseScreen(api: api, courseId: id('courseId'));
    }
    if (id('userId').isNotEmpty) {
      return CommunityProfileScreen(api: api, userId: id('userId'));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final api = _api;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'নোটিফিকেশন',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: api == null || _markingAll ? null : _markAllRead,
            style: TextButton.styleFrom(foregroundColor: colors.primary),
            child: const Text('সব পড়া হয়েছে'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: colors.surface,
            child: Row(
              children: [
                Expanded(
                  child: _TabChip(
                    label: 'সাধারণ',
                    count: _unread.general,
                    selected: _scope == 'GENERAL',
                    onTap: () => _selectTab(0),
                  ),
                ),
                Expanded(
                  child: _TabChip(
                    label: 'খামার',
                    count: _unread.farm,
                    selected: _scope == 'FARM',
                    onTap: () => _selectTab(1),
                  ),
                ),
              ],
            ),
          ),
          if (_scope == 'FARM')
            Container(
              width: double.infinity,
              color: colors.warnBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                'শুধু আপনার খামারের বিষয়। সাধারণ বার্তা এখানে আসবে না।',
                style: TextStyle(fontSize: 13, color: colors.warnInk),
              ),
            ),
          Expanded(
            child: api == null
                ? const SizedBox.shrink()
                : CommunityAsyncView<List<CommunityNotificationItem>>(
                    future: _future,
                    onRetry: _reload,
                    empty: const CommunityEmptyView(
                      message: 'কোনো নোটিফিকেশন নেই',
                    ),
                    builder: (context, items) {
                      if (items.isEmpty) {
                        return const CommunityEmptyView(
                          message: 'কোনো নোটিফিকেশন নেই',
                        );
                      }
                      return ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: colors.line),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return _NotificationTile(
                            item: item,
                            onTap: () => _openItem(item),
                          );
                        },
                      );
                    },
                  ),
          ),
          if (api != null)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.line)),
              ),
              child: SafeArea(top: false, child: _SettingsFooter(api: api)),
            ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count = 0,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.primary : colors.line,
              width: selected ? 2.5 : 1,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? colors.primary : colors.muted,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? colors.primary : colors.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  bnNum(count),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : colors.muted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});
  final CommunityNotificationItem item;
  final VoidCallback onTap;

  IconData _icon() {
    switch (item.type.toUpperCase()) {
      case 'LIKE' || 'POST_LIKE':
        return CommunityIcons.thumbsUpFilled;
      case 'COMMENT' || 'POST_COMMENT' || 'COMMENT_REPLY':
        return CommunityIcons.comment;
      case 'FOLLOW':
        return CommunityIcons.follow;
      case 'MESSAGE':
        return CommunityIcons.chat;
      case final type when type.startsWith('COURSE'):
        return CommunityIcons.course;
      case 'SYSTEM':
        return Icons.info_outline_rounded;
      default:
        return CommunityIcons.bell;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final unread = !item.read;
    // The server sends ready Bengali `title`; fall back to a built one.
    final title = item.title.isNotEmpty
        ? item.title
        : item.type.toUpperCase() == 'MESSAGE'
        ? '${item.payload['actorName'] ?? 'নতুন'} বার্তা এসেছে'
        : communityNoticeLabel(item.type);
    return Container(
      color: unread
          ? Color.alphaBlend(
              colors.primaryLight.withValues(alpha: 0.5),
              colors.surface,
            )
          : colors.surface,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon(), color: colors.primary, size: 22),
          ),
          title: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
              color: colors.ink,
            ),
          ),
          subtitle: Text(
            bnRelative(item.createdAt),
            style: TextStyle(fontSize: 12.5, color: colors.muted),
          ),
          trailing: unread
              ? Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: item.scope == 'FARM'
                        ? colors.likeRed
                        : colors.primary,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _SettingsFooter extends StatelessWidget {
  const _SettingsFooter({required this.api});
  final CommunityApi api;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _NotificationSettingsScreen(api: api),
          ),
        );
      },
      icon: const Icon(CommunityIcons.settings, size: 18),
      label: const Text('নোটিফিকেশন সেটিংস'),
      style: TextButton.styleFrom(
        foregroundColor: CommunityColors.of(context).primary,
      ),
    ),
  );
}

/// Notification preference list for the community scopes (per-type push /
/// in-app toggles backed by the backend prefs endpoints).
class _NotificationSettingsScreen extends StatefulWidget {
  const _NotificationSettingsScreen({required this.api});
  final CommunityApi api;

  @override
  State<_NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<_NotificationSettingsScreen> {
  late Future<List<CommunityJson>> _future = widget.api.notificationPrefs();
  bool _saving = false;

  Future<void> _toggle(CommunityJson pref, String key, bool value) async {
    setState(() => _saving = true);
    try {
      await widget.api.updateNotificationPref(
        (pref['type'] ?? '').toString(),
        pushEnabled: key == 'pushEnabled'
            ? value
            : (pref['pushEnabled'] as bool? ?? true),
        inAppEnabled: key == 'inAppEnabled'
            ? value
            : (pref['inAppEnabled'] as bool? ?? true),
      );
      if (!mounted) return;
      setState(() {
        _future = widget.api.notificationPrefs();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'নোটিফিকেশন সেটিংস',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: CommunityAsyncView<List<CommunityJson>>(
        future: _future,
        empty: const CommunityEmptyView(message: 'কোনো সেটিংস নেই'),
        builder: (context, prefs) {
          if (prefs.isEmpty) {
            return const CommunityEmptyView(message: 'কোনো সেটিংস নেই');
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final pref in prefs) ...[
                Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.line),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        _PrefSwitch(
                          title: communityNoticeLabel(
                            (pref['type'] ?? '').toString(),
                          ),
                          subtitle: 'পুশ নোটিফিকেশন',
                          value: pref['pushEnabled'] as bool? ?? true,
                          enabled: !_saving,
                          onChanged: (v) => _toggle(pref, 'pushEnabled', v),
                        ),
                        Divider(height: 1, color: colors.line),
                        _PrefSwitch(
                          title: communityNoticeLabel(
                            (pref['type'] ?? '').toString(),
                          ),
                          subtitle: 'ইন-অ্যাপ নোটিফিকেশন',
                          value: pref['inAppEnabled'] as bool? ?? true,
                          enabled: !_saving,
                          onChanged: (v) => _toggle(pref, 'inAppEnabled', v),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PrefSwitch extends StatelessWidget {
  const _PrefSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return SwitchListTile(
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12.5, color: colors.muted),
      ),
      value: value,
      onChanged: enabled ? onChanged : null,
      activeTrackColor: colors.primary,
    );
  }
}
