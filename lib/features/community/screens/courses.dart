import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../widgets/community_widgets.dart';
import 'course.dart';

/// All published courses (`GET /courses`): cover, doctor, lessons and price.
class CommunityCoursesScreen extends StatefulWidget {
  const CommunityCoursesScreen({super.key, required this.api});
  final CommunityApi api;

  @override
  State<CommunityCoursesScreen> createState() => _CommunityCoursesScreenState();
}

class _CommunityCoursesScreenState extends State<CommunityCoursesScreen> {
  late Future<List<CommunityCourse>> _future = widget.api.courses();

  void _reload() => setState(() => _future = widget.api.courses());

  Future<void> _open(CommunityCourse course) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CommunityCourseScreen(api: widget.api, courseId: course.id),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    const empty = CommunityEmptyView(
      message: 'এখনও কোনো কোর্স আসেনি',
      icon: CommunityIcons.course,
    );
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'পাঠশালা',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: CommunityAsyncView<List<CommunityCourse>>(
        future: _future,
        onRetry: _reload,
        empty: empty,
        builder: (context, courses) => courses.isEmpty
            ? empty
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: courses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _CourseTile(
                  course: courses[index],
                  coverUrl: widget.api.resolveUrl(
                    courses[index].coverUrl ?? '',
                  ),
                  onTap: () => _open(courses[index]),
                ),
              ),
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    required this.course,
    required this.coverUrl,
    required this.onTap,
  });
  final CommunityCourse course;
  final String coverUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final blank = Center(
      child: Icon(CommunityIcons.course, size: 40, color: colors.primary),
    );
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 140,
              width: double.infinity,
              color: colors.primaryLight,
              child: coverUrl.isEmpty
                  ? blank
                  : Image.network(
                      coverUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => blank,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (course.doctorName.isNotEmpty) course.doctorName,
                      '${bnNum(course.lessonCount)}টি পাঠ',
                      if (course.freeLessonCount > 0 && !course.isFree)
                        '${bnNum(course.freeLessonCount)}টি ফ্রি',
                    ].join(' · '),
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    course.owned
                        ? 'কেনা আছে'
                        : course.isFree
                        ? 'ফ্রি'
                        : '৳${bnNum(course.priceBdt)}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
