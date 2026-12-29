import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'chat.dart';
import 'comments.dart';
import 'course.dart';
import 'profile_details.dart';

/// Community profile screen (design 06): header with follow/message actions,
/// stats, and tabs for posts / videos / courses / details. The message button
/// appears only when the profile allows messages (`profile.canMessage`) and
/// the visitor is not blocked (`isBlocked`). Posts page with `nextCursor`.
class CommunityProfileScreen extends StatefulWidget {
  const CommunityProfileScreen({super.key, this.api, required this.userId});
  final CommunityApi? api;
  final String userId;

  @override
  State<CommunityProfileScreen> createState() => _CommunityProfileScreenState();
}

class _CommunityProfileScreenState extends State<CommunityProfileScreen> {
  CommunityApi? _api;
  Future<CommunityProfileSummary>? _future;
  CommunityProfileSummary _current = const CommunityProfileSummary(userId: '');

  /// The answer [_current] was built from; later pages are added to [_current].
  CommunityProfileSummary? _loaded;
  int _tab = 0;
  bool _loadingMore = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) _future = api.profile(widget.userId);
    }
  }

  void _reload() {
    final api = _api;
    if (api == null) return;
    setState(() {
      _future = api.profile(widget.userId);
    });
  }

  Future<void> _loadMorePosts() async {
    final api = _api;
    if (api == null || _loadingMore || _current.nextCursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final next = await api.profile(
        widget.userId,
        cursor: _current.nextCursor,
      );
      if (!mounted) return;
      setState(() {
        _current = _current.withMorePosts(next);
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _toggleFollow(CommunityProfileSummary profile) async {
    final api = _api;
    if (api == null) return;
    try {
      if (profile.isFollowing) {
        await api.unfollow(widget.userId);
      } else {
        await api.follow(widget.userId);
      }
      if (mounted) _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('কিছু সমস্যা হয়েছে। আবার চেষ্টা করুন।')),
      );
    }
  }

  void _openChat(CommunityProfileSummary profile) {
    final api = _api;
    if (api == null) return;
    unawaited(() async {
      try {
        final conversation = await api.startConversation(widget.userId);
        final conversationId = (conversation['id'] ?? '').toString();
        if (!mounted || conversationId.isEmpty) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CommunityChatScreen(
              api: api,
              conversationId: conversationId,
              peerId: widget.userId,
              peerName: profile.name ?? 'সদস্য',
            ),
          ),
        );
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'বার্তা পাঠানো যাচ্ছে না। এই ডাক্তার বার্তা নিচ্ছেন না।',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }());
  }

  void _openDetails(CommunityProfileSummary profile) {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CommunityProfileDetailsScreen(api: api, userId: widget.userId),
      ),
    );
  }

  void _openCourse(CommunityCourse course) {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityCourseScreen(api: api, courseId: course.id),
      ),
    );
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

  Future<void> _setBlocked(bool blocked) async {
    final api = _api;
    if (api == null) return;
    try {
      await (blocked ? api.block(widget.userId) : api.unblock(widget.userId));
      if (mounted) _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('কিছু সমস্যা হয়েছে। আবার চেষ্টা করুন।')),
      );
    }
  }

  void _showMore(CommunityProfileSummary profile) {
    final api = _api;
    if (api == null) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('রিপোর্ট করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                sendCommunityReport(
                  context,
                  api,
                  'PROFILE',
                  widget.userId,
                  'PROFILE',
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded),
              title: Text(profile.isBlocked ? 'আনব্লক করুন' : 'ব্লক করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _setBlocked(!profile.isBlocked);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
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
          'প্রোফাইল',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: api == null
          ? const SizedBox.shrink()
          : CommunityAsyncView<CommunityProfileSummary>(
              future: _future,
              onRetry: _reload,
              empty: const CommunityEmptyView(message: 'প্রোফাইল তথ্য নেই'),
              builder: (context, loaded) {
                if (!identical(_loaded, loaded)) {
                  _loaded = loaded;
                  _current = loaded;
                }
                final profile = _current;
                final canMessage = profile.canMessage && !profile.isBlocked;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _ProfileHeaderCard(
                      profile: profile,
                      photoUrl: api.resolveUrl(profile.photoUrl ?? ''),
                      onFollow: profile.mine
                          ? null
                          : () => _toggleFollow(profile),
                      onMessage: canMessage ? () => _openChat(profile) : null,
                      onMore: profile.mine ? null : () => _showMore(profile),
                    ),
                    if (profile.isBlocked) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'আপনি এই প্রোফাইলটি ব্লক করেছেন।',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.errorInk,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        _TabButton(
                          label: 'পোস্ট',
                          selected: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                        _TabButton(
                          label: 'ভিডিও',
                          selected: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                        ),
                        _TabButton(
                          label: 'পাঠশালা',
                          selected: _tab == 2,
                          onTap: () => setState(() => _tab = 2),
                        ),
                        _TabButton(
                          label: 'বিবরণ',
                          selected: _tab == 3,
                          onTap: () => _openDetails(profile),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_tab == 0)
                      profile.posts.isEmpty
                          ? const CommunityEmptyView(
                              message: 'এখনও কোনো পোস্ট নেই',
                            )
                          : Column(
                              children: [
                                for (final post in profile.posts)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: CommunityPostCard(
                                      post: post,
                                      api: api,
                                      onAuthorTap: () {},
                                      onOpenPost: () =>
                                          CommunityPostActions.show(
                                            context,
                                            api,
                                            post,
                                          ),
                                      onOpenComments: () => _openComments(post),
                                    ),
                                  ),
                                if (profile.nextCursor != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: _loadingMore
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : TextButton.icon(
                                            onPressed: _loadMorePosts,
                                            icon: const Icon(
                                              Icons.expand_more_rounded,
                                            ),
                                            label: const Text('আরও পোস্ট'),
                                          ),
                                  ),
                              ],
                            ),
                    if (_tab == 1)
                      profile.posts.where((p) => p.isVideo).isEmpty
                          ? const CommunityEmptyView(message: 'কোনো ভিডিও নেই')
                          : Column(
                              children: [
                                for (final post in profile.posts.where(
                                  (p) => p.isVideo,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: CommunityPostCard(
                                      post: post,
                                      api: api,
                                      compact: true,
                                      onAuthorTap: () {},
                                      onOpenPost: () =>
                                          CommunityPostActions.show(
                                            context,
                                            api,
                                            post,
                                          ),
                                      onOpenComments: () => _openComments(post),
                                    ),
                                  ),
                              ],
                            ),
                    if (_tab == 2)
                      profile.courses.isEmpty
                          ? const CommunityEmptyView(message: 'কোনো কোর্স নেই')
                          : Column(
                              children: [
                                for (final course in profile.courses)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _CourseCard(
                                      course: course,
                                      onTap: () => _openCourse(course),
                                    ),
                                  ),
                              ],
                            ),
                  ],
                );
              },
            ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({
    required this.profile,
    required this.photoUrl,
    this.onFollow,
    this.onMessage,
    this.onMore,
  });
  final CommunityProfileSummary profile;
  final String photoUrl;
  final VoidCallback? onFollow;
  final VoidCallback? onMessage;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final name = profile.name ?? 'সদস্য';
    final doctor = profile.role?.toUpperCase().contains('DOCTOR') == true;
    final intro = profile.bio.isNotEmpty
        ? profile.bio
        : (profile.headline ?? '');
    final area = profile.area ?? '';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 116,
            child: Stack(
              children: [
                Container(
                  height: 76,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1F6B4A), Color(0xFF2E8A62)],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: CommunityAvatar(
                      name: name,
                      size: 76,
                      doctor: doctor,
                      photoUrl: photoUrl,
                    ),
                  ),
                ),
                if (onMore != null)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      tooltip: 'আরও',
                      onPressed: onMore,
                      icon: const Icon(
                        CommunityIcons.more,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    if (doctor) ...[
                      const SizedBox(width: 6),
                      Icon(
                        CommunityIcons.verified,
                        size: 19,
                        color: colors.primary,
                      ),
                    ],
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    Text(
                      communityRoleLabel(profile.role),
                      style: TextStyle(fontSize: 14, color: colors.muted),
                    ),
                    if (area.isNotEmpty)
                      Text(
                        '· $area',
                        style: TextStyle(fontSize: 14, color: colors.muted),
                      ),
                  ],
                ),
                if (intro.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    intro,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      color: colors.ink,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: colors.line),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _Stat(label: 'পোস্ট', value: bnNum(profile.postCount)),
                    _Stat(label: 'অনুসারী', value: bnNum(profile.followers)),
                    _Stat(label: 'অনুসরণ', value: bnNum(profile.following)),
                    if (profile.ratingCount > 0)
                      _Stat(label: 'রেটিং', value: bnRating(profile.rating)),
                  ],
                ),
                if (onFollow != null || onMessage != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (onFollow != null)
                        Expanded(
                          child: FilledButton(
                            onPressed: onFollow,
                            style: FilledButton.styleFrom(
                              backgroundColor: profile.isFollowing
                                  ? colors.bg
                                  : colors.primary,
                              foregroundColor: profile.isFollowing
                                  ? colors.ink
                                  : Colors.white,
                            ),
                            child: Text(
                              profile.isFollowing
                                  ? 'অনুসরণ করছেন'
                                  : 'অনুসরণ করুন',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      if (onFollow != null && onMessage != null)
                        const SizedBox(width: 10),
                      if (onMessage != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onMessage,
                            icon: const Icon(CommunityIcons.chat, size: 18),
                            label: const Text('বার্তা'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.primary,
                              side: BorderSide(color: colors.primary),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? colors.primary : colors.line,
                width: selected ? 2.5 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? colors.primaryDark : colors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact course card reused by profile and search result lists.
class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});
  final CommunityCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  CommunityIcons.course,
                  color: colors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      course.isFree
                          ? 'ফ্রি কোর্স • ${bnNum(course.lessonCount)}টি পাঠ'
                          : '৳${bnNum(course.priceBdt)} • ${bnNum(course.lessonCount)}টি পাঠ',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Actions bottom sheet shared by post cards (open post details / report).
class CommunityPostActions {
  const CommunityPostActions._();

  static void show(BuildContext context, CommunityApi api, CommunityPost post) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('রিপোর্ট করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                sendCommunityReport(context, api, 'POST', post.id, 'CONTENT');
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
