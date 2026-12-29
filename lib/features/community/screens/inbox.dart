import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'chat.dart';
import 'messaging_settings.dart';

/// Community inbox — conversation list (design 08). Shows the retention notice
/// banner, a settings icon to MessagingSettings (doctor setting), and rows
/// that open a conversation in Chat. Peer identity comes from the server's
/// `peerId` / `peerName`; the unread dot uses `unreadCount`.
class CommunityInboxScreen extends StatefulWidget {
  const CommunityInboxScreen({super.key, this.api});
  final CommunityApi? api;

  @override
  State<CommunityInboxScreen> createState() => _CommunityInboxScreenState();
}

class _CommunityInboxScreenState extends State<CommunityInboxScreen> {
  CommunityApi? _api;
  Future<List<CommunityConversation>>? _future;
  String _query = '';
  String _filter = 'সব';

  bool _matches(CommunityConversation c) {
    final name = (c.peerName ?? '').toLowerCase();
    if (_query.isNotEmpty && !name.contains(_query.toLowerCase())) return false;
    return switch (_filter) {
      'অপঠিত' => c.unread || c.unreadCount > 0,
      'ডাক্তার' => c.peerIsDoctor,
      'খামারি' => !c.peerIsDoctor,
      _ => true,
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) _future = api.inbox();
    }
  }

  void _reload() {
    final api = _api;
    if (api == null) return;
    setState(() {
      _future = api.inbox();
    });
  }

  void _openChat(CommunityConversation conversation) {
    final api = _api;
    if (api == null) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => CommunityChatScreen(
              api: api,
              conversationId: conversation.id,
              peerId: conversation.peerId.isEmpty ? null : conversation.peerId,
              peerName: conversation.peerName ?? 'সদস্য',
            ),
          ),
        )
        .then((_) {
          if (mounted) _reload();
        });
  }

  void _openSettings() {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityMessagingSettingsScreen(api: api),
      ),
    );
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
          'বার্তা',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'বার্তা সেটিংস',
            onPressed: api == null ? null : _openSettings,
            icon: const Icon(CommunityIcons.settings),
          ),
        ],
      ),
      body: api == null
          ? const SizedBox.shrink()
          : CommunityAsyncView<List<CommunityConversation>>(
              future: _future,
              onRetry: _reload,
              empty: const CommunityEmptyView(message: 'কোনো কথোপকথন নেই'),
              builder: (context, conversations) {
                final shown = conversations.where(_matches).toList();
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        children: [
                          _InboxFilters(
                            selected: _filter,
                            onQuery: (value) =>
                                setState(() => _query = value.trim()),
                            onSelect: (value) =>
                                setState(() => _filter = value),
                          ),
                          if (shown.isEmpty)
                            CommunityEmptyView(
                              message: conversations.isEmpty
                                  ? 'কোনো কথোপকথন নেই'
                                  : 'মিলছে এমন কথোপকথন নেই',
                            )
                          else
                            for (final conversation in shown)
                              _ConversationRow(
                                conversation: conversation,
                                onTap: () => _openChat(conversation),
                              ),
                        ],
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      color: colors.warnBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: SafeArea(
                        top: false,
                        child: Text(
                          'বার্তা কমপক্ষে ২ বছর সংরক্ষিত থাকে। মুছতে অ্যাডমিনের অনুমোদন লাগে।',
                          style: TextStyle(fontSize: 13, color: colors.warnInk),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Search field and filter chips above the conversations. Both work on the
/// loaded list, so they answer at once.
class _InboxFilters extends StatelessWidget {
  const _InboxFilters({
    required this.selected,
    required this.onQuery,
    required this.onSelect,
  });
  final String selected;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Container(
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            onChanged: onQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'নাম দিয়ে খুঁজুন',
              prefixIcon: const Icon(CommunityIcons.search),
              filled: true,
              fillColor: colors.bg,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final label in const ['সব', 'অপঠিত', 'ডাক্তার', 'খামারি'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CommunityChoiceChip(
                      label: label,
                      selected: label == selected,
                      onTap: () => onSelect(label),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation, required this.onTap});
  final CommunityConversation conversation;
  final VoidCallback onTap;

  String _peerName() {
    final peer = conversation.peerName;
    if (peer != null && peer.isNotEmpty) return peer;
    return 'সদস্য';
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final unread = conversation.unread || conversation.unreadCount > 0;
    final unreadCount = conversation.unreadCount;
    final last = conversation.lastMessage;
    final preview = last == null
        ? 'বার্তা শুরু করুন'
        : last.bodyText.isEmpty
        ? 'বার্তা'
        : last.bodyText;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: CommunityAvatar(
            name: _peerName(),
            doctor: conversation.peerIsDoctor,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  _peerName(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
              if (unread)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    unreadCount > 1 ? bnNum(unreadCount) : 'নতুন',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              color: unread ? colors.ink : colors.muted,
              fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          trailing: Text(
            bnRelative(conversation.lastMessageAt),
            style: TextStyle(fontSize: 12, color: colors.muted),
          ),
        ),
      ),
    );
  }
}
