import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'comments.dart';
import 'course.dart';
import 'profile.dart';

/// Community search across profiles, posts and courses (design 10).
class CommunitySearchScreen extends StatefulWidget {
  const CommunitySearchScreen({super.key, this.api});
  final CommunityApi? api;

  @override
  State<CommunitySearchScreen> createState() => _CommunitySearchScreenState();
}

class _CommunitySearchScreenState extends State<CommunitySearchScreen> {
  final TextEditingController _controller = TextEditingController();
  CommunityApi? _api;
  Future<CommunitySearchResults>? _future;
  bool _typed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api ??= widget.api ?? CommunityScope.of(context);
  }

  void _search(String value) {
    final api = _api;
    if (api == null) return;
    final query = value.trim();
    setState(() {
      _typed = query.isNotEmpty;
      _future = api.search(query);
    });
  }

  void _openProfile(CommunityJson profile) {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityProfileScreen(
          api: api,
          userId: (profile['userId'] ?? profile['id'] ?? '').toString(),
        ),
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

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              onChanged: (value) {
                if (value.trim().isEmpty && _typed) {
                  setState(() => _typed = false);
                }
              },
              decoration: InputDecoration(
                hintText: 'ডাক্তার, কোর্স, পোস্ট খুঁজুন…',
                prefixIcon: const Icon(CommunityIcons.search, size: 22),
                filled: true,
                fillColor: colors.bg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.primary),
                ),
              ),
            ),
          ),
        ),
      ),
      body: _typed
          ? CommunityAsyncView<CommunitySearchResults>(
              future: _future,
              empty: const CommunityEmptyView(message: 'কোনো ফল পাওয়া যায়নি'),
              builder: (context, results) {
                if (results.isEmpty) {
                  return const CommunityEmptyView(
                    message: 'কোনো ফল পাওয়া যায়নি',
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (results.profiles.isNotEmpty) ...[
                      _SectionLabel('প্রোফাইল'),
                      for (final profile in results.profiles)
                        _ProfileResultTile(
                          profile: profile,
                          onTap: () => _openProfile(profile),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (results.courses.isNotEmpty) ...[
                      _SectionLabel('কোর্স'),
                      for (final course in results.courses)
                        _CourseResultTile(
                          course: course,
                          onTap: () => _openCourse(course),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (results.posts.isNotEmpty) ...[
                      _SectionLabel('পোস্ট'),
                      for (final post in results.posts)
                        CommunityPostCard(
                          post: post,
                          api: _api!,
                          compact: true,
                          onAuthorTap: () =>
                              _openProfile({'userId': post.authorId}),
                          onOpenComments: () => _openComments(post),
                        ),
                    ],
                  ],
                );
              },
            )
          : const CommunityEmptyView(
              message: 'অনুসন্ধান শুরু করুন',
              icon: CommunityIcons.search,
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: CommunityColors.of(context).ink,
      ),
    ),
  );
}

class _ProfileResultTile extends StatelessWidget {
  const _ProfileResultTile({required this.profile, required this.onTap});
  final CommunityJson profile;
  final VoidCallback onTap;

  String _name() =>
      (profile['name'] ?? profile['displayName'] ?? 'সদস্য').toString();
  String _role() => (profile['role'] ?? '').toString();
  bool _doctor() =>
      _role().toUpperCase().contains('DOCTOR') ||
      _role().toUpperCase().contains('VET');

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: CommunityAvatar(name: _name(), doctor: _doctor()),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  _name(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (_doctor()) ...[
                const SizedBox(width: 5),
                Icon(CommunityIcons.verified, size: 16, color: colors.primary),
              ],
            ],
          ),
          subtitle: Text(
            _role().isEmpty ? 'সদস্য' : communityRoleLabel(_role()),
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: colors.muted),
        ),
      ),
    );
  }
}

class _CourseResultTile extends StatelessWidget {
  const _CourseResultTile({required this.course, required this.onTap});
  final CommunityCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(CommunityIcons.course, color: colors.primary, size: 24),
          ),
          title: Text(
            course.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          subtitle: Text(
            course.isFree ? 'ফ্রি কোর্স' : '৳${bnNum(course.priceBdt)}',
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: colors.muted),
        ),
      ),
    );
  }
}
