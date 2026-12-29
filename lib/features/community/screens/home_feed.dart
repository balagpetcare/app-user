import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'comments.dart';
import 'course.dart';
import 'create_post.dart';
import 'inbox.dart';
import 'notifications.dart';
import 'profile.dart';
import 'search.dart';

/// Full community home feed: a composer box followed by the interleaved feed
/// (posts and home sections in one cursor list). Design 01. The screen gates
/// itself on the runtime `GET /status` switch: when the backend says the
/// community is off (or is unreachable) nothing is rendered.
class CommunityHomeScreen extends StatefulWidget {
  const CommunityHomeScreen({super.key, this.api, this.nav});
  final CommunityApi? api;

  /// Cross-feature target routing provided by the app shell.
  final CommunityNavDelegate? nav;

  @override
  State<CommunityHomeScreen> createState() => _CommunityHomeScreenState();
}

class _CommunityHomeScreenState extends State<CommunityHomeScreen> {
  CommunityApi? _api;
  Future<CommunityFeedPage>? _future;
  CommunityFeedPage _page = CommunityFeedPage.empty();

  /// The first page [_page] was built from. Later pages are added to [_page],
  /// so a rebuild must not go back to the first one.
  CommunityFeedPage? _firstPage;
  bool _statusChecked = false;
  bool _enabled = false;
  bool _loadingMore = false;
  String? _loadMoreError;

  /// Selected topic tag code, or null for the all-purpose home feed.
  String? _tag;

  static const List<(String?, String)> _topics = [
    (null, 'সব'),
    ('CATTLE', 'গরু'),
    ('GOAT', 'ছাগল'),
    ('POULTRY', 'মুরগি'),
    ('DUCK', 'হাঁস'),
    ('FEED', 'খাবার'),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) {
        _checkStatus(api);
      }
    }
  }

  Future<CommunityFeedPage> _loadFeed({String? cursor}) {
    final api = _api!;
    final tag = _tag;
    if (tag == null) return api.homeFeed(cursor: cursor);
    return api.feed(cursor: cursor, tag: tag);
  }

  void _selectTag(String? tag) {
    if (tag == _tag) return;
    setState(() {
      _tag = tag;
      _page = CommunityFeedPage.empty();
      _loadMoreError = null;
      _future = _loadFeed();
    });
  }

  Future<void> _checkStatus(CommunityApi api) async {
    final status = await api.status();
    if (!mounted || api != _api) return;
    setState(() {
      _statusChecked = true;
      _enabled = status.enabled;
    });
    if (status.enabled) {
      final future = _loadFeed();
      // Observe failures immediately so a fast error is never reported as
      // unhandled before FutureBuilder subscribes on the next frame.
      unawaited(future.then<void>((_) {}, onError: (_) {}));
      setState(() {
        _future = future;
      });
    }
  }

  void _reload() {
    if (_api == null) return;
    setState(() {
      _future = _loadFeed();
      _loadMoreError = null;
    });
  }

  Future<void> _loadMore() async {
    if (_api == null || _loadingMore || _page.nextCursor == null) return;
    final tag = _tag;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final next = await _loadFeed(cursor: _page.nextCursor);
      if (!mounted) return;
      if (tag != _tag) {
        // The reader moved to another topic while this page was coming.
        setState(() => _loadingMore = false);
        return;
      }
      setState(() {
        _page = CommunityFeedPage(
          items: [..._page.items, ...next.items],
          nextCursor: next.nextCursor,
          hasMore: next.hasMore,
        );
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _loadMoreError = 'আরও লোড করা যায়নি।';
      });
    }
  }

  void _openCreate() {
    final api = _api;
    if (api == null) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => CommunityCreatePostScreen(api: api),
          ),
        )
        .then((_) {
          if (mounted) _reload();
        });
  }

  void _openSearch() {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CommunitySearchScreen(api: api)),
    );
  }

  void _openNotifications() {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityNotificationsScreen(api: api),
      ),
    );
  }

  void _openProfile(CommunityPost post) {
    _openProfileId(post.authorId);
  }

  void _openComments(CommunityPost post) {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityCommentsScreen(api: api, post: post),
      ),
    );
  }

  void _openProfileId(String userId) {
    final api = _api;
    if (api == null || userId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityProfileScreen(api: api, userId: userId),
      ),
    );
  }

  void _openCard(CommunityCard card) =>
      openCommunityCard(context, _api, widget.nav, card);

  @override
  Widget build(BuildContext context) {
    if (!_statusChecked) return const Scaffold(body: SizedBox.shrink());
    if (!_enabled) return const Scaffold(body: SizedBox.shrink());
    final api = _api;
    return Scaffold(
      backgroundColor: CommunityColors.of(context).bg,
      appBar: AppBar(
        backgroundColor: CommunityColors.of(context).surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'উঠান',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'খুঁজুন',
            onPressed: api == null ? null : _openSearch,
            icon: const Icon(CommunityIcons.search),
          ),
          IconButton(
            tooltip: 'বার্তা',
            onPressed: api == null
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CommunityInboxScreen(api: api),
                    ),
                  ),
            icon: const Icon(CommunityIcons.chat),
          ),
          IconButton(
            tooltip: 'নোটিফিকেশন',
            onPressed: api == null ? null : _openNotifications,
            icon: const Icon(CommunityIcons.bell),
          ),
        ],
      ),
      body: Column(
        children: [
          _ComposerBox(api: api, onTap: _openCreate),
          _TopicChips(topics: _topics, selected: _tag, onTap: _selectTag),
          Expanded(
            child: CommunityAsyncView<CommunityFeedPage>(
              future: _future,
              onRetry: _reload,
              empty: const CommunityEmptyView(
                message: 'এখনও কোনো পোস্ট নেই। প্রথম পোস্টটি আপনিই লিখুন।',
              ),
              builder: (context, firstPage) {
                if (!identical(_firstPage, firstPage)) {
                  _firstPage = firstPage;
                  _page = firstPage;
                }
                final page = _page;
                if (page.items.isEmpty) {
                  return const CommunityEmptyView(
                    message: 'এখনও কোনো পোস্ট নেই। প্রথম পোস্টটি আপনিই লিখুন।',
                  );
                }
                final hasMore = page.nextCursor != null;
                return NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.metrics.pixels >=
                        notification.metrics.maxScrollExtent - 300) {
                      _loadMore();
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: page.items.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == page.items.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: _loadMoreError != null
                                ? TextButton.icon(
                                    onPressed: _loadMore,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 18,
                                    ),
                                    label: Text(_loadMoreError!),
                                  )
                                : const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                          ),
                        );
                      }
                      final item = page.items[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: item.type == 'section' && item.section != null
                            ? CommunitySectionCard(
                                section: item.section!,
                                onCard: _openCard,
                                resolve: api?.resolveUrl,
                              )
                            : CommunityPostCard(
                                post: item.post!,
                                api: api ?? _api!,
                                onAuthorTap: () => _openProfile(item.post!),
                                onOpenPost: () => CommunityPostActions.show(
                                  context,
                                  api ?? _api!,
                                  item.post!,
                                ),
                                onOpenComments: () => _openComments(item.post!),
                              ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens what a home card points at: community pages directly, shop and haat
/// through the [CommunityNavDelegate] of the app shell.
void openCommunityCard(
  BuildContext context,
  CommunityApi? api,
  CommunityNavDelegate? nav,
  CommunityCard card,
) {
  final target = card.target;
  if (target == null || target.id.isEmpty) return;
  void push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  switch (target.type) {
    case 'PROFILE' when api != null:
      push(CommunityProfileScreen(api: api, userId: target.id));
      return;
    case 'COURSE' when api != null:
      push(CommunityCourseScreen(api: api, courseId: target.id));
      return;
    case 'SHOP_CATEGORY' when nav?.openShopCategory != null:
      nav!.openShopCategory!(context, target.id, card.title);
      return;
    case 'SHOP_PRODUCT' when nav?.openShopProduct != null:
      nav!.openShopProduct!(context, 'product', target.id);
      return;
    case 'SHOP_MEDICINE' when nav?.openShopProduct != null:
      nav!.openShopProduct!(context, 'medicine', target.id);
      return;
    case 'HAAT_LISTING' when nav?.openHaatListing != null:
      nav!.openHaatListing!(context, target.id);
      return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('এই লিঙ্কটি এখন খোলা যাচ্ছে না।'),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Composer box pinned above the feed (design 01): text + photo/video/tag
/// shortcuts, all of which open CreatePost.
class _ComposerBox extends StatelessWidget {
  const _ComposerBox({required this.api, required this.onTap});
  final CommunityApi? api;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final enabled = api != null;
    return Container(
      width: double.infinity,
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Material(
        color: colors.bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'কী নিয়ে কথা বলতে চান?',
                    style: TextStyle(fontSize: 14.5, color: colors.muted),
                  ),
                ),
                Icon(CommunityIcons.photo, size: 22, color: colors.primary),
                const SizedBox(width: 16),
                Icon(CommunityIcons.video, size: 22, color: colors.primary),
                const SizedBox(width: 16),
                Icon(CommunityIcons.tag, size: 22, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of topic chips (design 01): সব selects the all-purpose home
/// feed; the others switch to the tag-filtered feed.
class _TopicChips extends StatelessWidget {
  const _TopicChips({
    required this.topics,
    required this.selected,
    required this.onTap,
  });
  final List<(String?, String)> topics;
  final String? selected;
  final ValueChanged<String?> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Container(
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: topics.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final (tag, label) = topics[index];
            final isSelected = tag == selected;
            return InkWell(
              onTap: () => onTap(tag),
              borderRadius: BorderRadius.circular(17),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: isSelected ? colors.primary : colors.bg,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: isSelected ? colors.primary : colors.line,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : colors.ink,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
