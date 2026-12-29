import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'comments.dart';
import 'courses.dart';
import 'create_post.dart';
import 'home_feed.dart';
import 'inbox.dart';
import 'notifications.dart';
import 'profile.dart';
import 'scheduled_posts.dart';

/// One round button in the row under the composer.
class CommunityShortcut {
  const CommunityShortcut({
    required this.label,
    required this.icon,
    required this.onTap,
    this.urgent = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool urgent;
}

/// The app's main home page (design 01): search, composer, a row of ways into
/// the app, topic chips, then the feed with its sections. It fills the home
/// tab; the app header and the bottom bar around it belong to the app shell.
class CommunityMainHome extends StatefulWidget {
  const CommunityMainHome({
    super.key,
    required this.api,
    required this.userName,
    required this.onSearch,
    this.nav,
    this.shortcuts = const [],
    this.notices = const [],
    this.onSeeAll,
    this.onRefresh,
  });
  final CommunityApi api;
  final String userName;
  final VoidCallback onSearch;
  final CommunityNavDelegate? nav;

  /// Ways into the rest of the app (Free Zone, doctor, haat, shop…).
  final List<CommunityShortcut> shortcuts;

  /// Things that need the user today, such as farm tasks or a running
  /// consultation. They sit above the feed.
  final List<Widget> notices;

  /// The full list behind a section, by its source; null when there is none.
  final VoidCallback? Function(String source)? onSeeAll;
  final Future<void> Function()? onRefresh;

  @override
  State<CommunityMainHome> createState() => _CommunityMainHomeState();
}

class _CommunityMainHomeState extends State<CommunityMainHome> {
  static const List<(String?, String)> _topics = [
    (null, 'সব'),
    ('CATTLE', 'গরু'),
    ('GOAT', 'ছাগল'),
    ('POULTRY', 'মুরগি'),
    ('DUCK', 'হাঁস'),
    ('FEED', 'খাবার'),
    ('PET', 'পোষা প্রাণী'),
  ];

  List<CommunityFeedItem> _items = const [];
  String? _next;
  String? _tag;
  bool _loading = false;
  bool _failed = false;
  int _unread = 0;

  /// Raised whenever the feed starts over; answers of an older run are dropped.
  int _run = 0;

  CommunityApi get _api => widget.api;

  @override
  void initState() {
    super.initState();
    _load();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    try {
      final unread = await _api.unreadCounts();
      if (mounted) setState(() => _unread = unread.total);
    } catch (_) {
      // The counter is a convenience; the page works without it.
    }
  }

  Future<void> _load({bool fresh = false}) async {
    if (_loading && !fresh) return;
    if (fresh) _run++;
    final run = _run;
    final cursor = fresh ? null : _next;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final tag = _tag;
      final page = tag == null
          ? await _api.homeFeed(cursor: cursor)
          : await _api.feed(cursor: cursor, tag: tag);
      if (!mounted || run != _run) return;
      setState(() {
        _items = cursor == null ? page.items : [..._items, ...page.items];
        _next = page.nextCursor;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || run != _run) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _refresh() async {
    unawaited(_loadUnread());
    await Future.wait([
      _load(fresh: true),
      if (widget.onRefresh != null) widget.onRefresh!(),
    ]);
  }

  void _selectTopic(String? tag) {
    if (tag == _tag) return;
    setState(() {
      _tag = tag;
      _items = const [];
      _next = null;
    });
    _load(fresh: true);
  }

  Future<void> _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _compose() async {
    await _push(CommunityCreatePostScreen(api: _api));
    if (mounted) await _load(fresh: true);
  }

  List<CommunityShortcut> _shortcuts() => [
    ...widget.shortcuts,
    CommunityShortcut(
      label: 'পাঠশালা',
      icon: CommunityIcons.course,
      onTap: () => _push(CommunityCoursesScreen(api: _api)),
    ),
    CommunityShortcut(
      label: 'বার্তা',
      icon: CommunityIcons.chat,
      onTap: () => _push(CommunityInboxScreen(api: _api)),
    ),
    CommunityShortcut(
      label: _unread > 0 ? 'নোটিফিকেশন (${bnNum(_unread)})' : 'নোটিফিকেশন',
      icon: CommunityIcons.bell,
      onTap: () =>
          _push(CommunityNotificationsScreen(api: _api))
              .then((_) => mounted ? _loadUnread() : null),
    ),
    CommunityShortcut(
      label: 'আমার পোস্ট',
      icon: CommunityIcons.draft,
      onTap: () => _push(CommunityScheduledPostsScreen(api: _api)),
    ),
    CommunityShortcut(
      label: 'আমার পাতা',
      icon: Icons.person_outline_rounded,
      onTap: () => _push(CommunityProfileScreen(api: _api, userId: 'me')),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return ColoredBox(
      color: colors.bg,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (scroll) {
            if (scroll.depth == 0 &&
                scroll.metrics.axis == Axis.vertical &&
                scroll.metrics.extentAfter < 600 &&
                _next != null &&
                !_failed) {
              _load();
            }
            // The app shell also listens, to slide its bars away.
            return false;
          },
          child: ListView.builder(
            key: const PageStorageKey('community-main-home'),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: _items.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) return _head(colors);
              if (index == _items.length + 1) return _tail(colors);
              final item = _items[index - 1];
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _item(item),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _item(CommunityFeedItem item) {
    final section = item.section;
    if (section != null) {
      return CommunitySectionCard(
        section: section,
        flat: true,
        resolve: _api.resolveUrl,
        onSeeAll: section.source == 'COURSES'
            ? () => _push(CommunityCoursesScreen(api: _api))
            : widget.onSeeAll?.call(section.source),
        onCard: (card) => openCommunityCard(context, _api, widget.nav, card),
      );
    }
    final post = item.post!;
    return CommunityPostCard(
      key: ValueKey(post.id),
      post: post,
      api: _api,
      flat: true,
      onAuthorTap: () =>
          _push(CommunityProfileScreen(api: _api, userId: post.authorId)),
      onOpenPost: () => CommunityPostActions.show(context, _api, post),
      onOpenComments: () =>
          _push(CommunityCommentsScreen(api: _api, post: post)),
    );
  }

  Widget _head(CommunityColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        color: colors.surface,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(
          children: [
            _Pill(
              label: 'খুঁজুন: পশু, ডাক্তার, পণ্য',
              icon: CommunityIcons.search,
              onTap: widget.onSearch,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CommunityAvatar(name: widget.userName, size: 42),
                const SizedBox(width: 10),
                Expanded(
                  child: _Pill(
                    label: 'কী নিয়ে কথা বলতে চান?',
                    onTap: _compose,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                for (final (label, icon) in const [
                  ('ছবি', CommunityIcons.photo),
                  ('ভিডিও', CommunityIcons.video),
                  ('ট্যাগ', CommunityIcons.tag),
                ])
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _compose,
                      icon: Icon(icon, size: 19),
                      label: Text(label),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      Divider(height: 1, color: colors.line),
      Container(
        color: colors.surface,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final shortcut in _shortcuts())
                _ShortcutButton(shortcut: shortcut),
            ],
          ),
        ),
      ),
      for (final notice in widget.notices)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: notice,
        ),
      if (widget.notices.isNotEmpty) const SizedBox(height: 10),
      Container(
        color: colors.surface,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (tag, label) in _topics)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CommunityChoiceChip(
                    label: label,
                    selected: tag == _tag,
                    onTap: () => _selectTopic(tag),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _tail(CommunityColors colors) {
    final Widget child;
    if (_loading) {
      child = const Center(child: CircularProgressIndicator());
    } else if (_failed) {
      child = Column(
        children: [
          Text(
            'পোস্ট আনা যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: colors.muted),
          ),
          TextButton.icon(
            onPressed: () => _load(fresh: _items.isEmpty),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('আবার চেষ্টা করুন'),
          ),
        ],
      );
    } else if (_items.isEmpty) {
      child = Text(
        'এখনও কোনো পোস্ট নেই। প্রথম পোস্টটি আপনিই লিখুন।',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: colors.muted),
      );
    } else if (_next != null) {
      child = Center(
        child: TextButton(onPressed: _load, child: const Text('আরও পোস্ট')),
      );
    } else {
      child = Text(
        'সব পোস্ট দেখা হয়েছে',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: colors.muted),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
      child: child,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Material(
      color: colors.bg,
      borderRadius: BorderRadius.circular(23),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: colors.muted),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: colors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({required this.shortcut});
  final CommunityShortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final urgent = shortcut.urgent;
    return InkWell(
      onTap: shortcut.onTap,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 80,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: urgent ? colors.errorBg : colors.primaryLight,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(
                  shortcut.icon,
                  size: 25,
                  color: urgent ? colors.errorInk : colors.primary,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                shortcut.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
