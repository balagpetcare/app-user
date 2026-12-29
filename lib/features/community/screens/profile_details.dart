import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../community_api.dart';
import '../models/community_models.dart';
import '../../pd_ui/pd_ui.dart';
import '../widgets/community_widgets.dart';
import 'chat.dart';

/// Community profile details (design 07): verified status, areas and courses,
/// with a message button only when the doctor allows messages. Shows the
/// contact-guard warning and the "message" affordance according to
/// `acceptsMessages` / `canMessage` from the backend.
class CommunityProfileDetailsScreen extends StatefulWidget {
  const CommunityProfileDetailsScreen({
    super.key,
    this.api,
    required this.userId,
  });
  final CommunityApi? api;
  final String userId;

  @override
  State<CommunityProfileDetailsScreen> createState() =>
      _CommunityProfileDetailsScreenState();
}

class _CommunityProfileDetailsScreenState
    extends State<CommunityProfileDetailsScreen> {
  CommunityApi? _api;
  Future<CommunityProfileSummary>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = widget.api ?? CommunityScope.of(context);
    if (api != _api) {
      _api = api;
      if (api != null) _future = api.profileDetails(widget.userId);
    }
  }

  void _reload() {
    final api = _api;
    if (api == null) return;
    setState(() {
      _future = api.profileDetails(widget.userId);
    });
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
          'প্রোফাইলের বিস্তারিত',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: api == null
          ? const SizedBox.shrink()
          : CommunityAsyncView<CommunityProfileSummary>(
              future: _future,
              onRetry: _reload,
              empty: const CommunityEmptyView(message: 'বিস্তারিত তথ্য নেই'),
              builder: (context, profile) {
                final name = profile.name ?? 'সদস্য';
                final verified =
                    profile.role?.toUpperCase().contains('DOCTOR') == true;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        children: [
                          CommunityAvatar(
                            name: name,
                            size: 64,
                            doctor: verified,
                            photoUrl: api.resolveUrl(profile.photoUrl ?? ''),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                ),
                              ),
                              if (verified) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  CommunityIcons.verified,
                                  size: 20,
                                  color: colors.primary,
                                ),
                              ],
                            ],
                          ),
                          if (profile.role != null && profile.role!.isNotEmpty)
                            Text(
                              communityRoleLabel(profile.role),
                              style: TextStyle(
                                fontSize: 14,
                                color: colors.muted,
                              ),
                            ),
                          const SizedBox(height: 14),
                          if (profile.bio.isNotEmpty) ...[
                            Text(
                              profile.bio,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.5,
                                color: colors.ink,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (verified)
                            const _InfoRow(label: 'নিবন্ধন', value: 'যাচাইকৃত'),
                          if (profile.experienceYears > 0)
                            _InfoRow(
                              label: 'অভিজ্ঞতা',
                              value: '${bnNum(profile.experienceYears)} বছর',
                            ),
                          if (profile.ratingCount > 0)
                            _InfoRow(
                              label: 'রেটিং',
                              value:
                                  '★ ${bnRating(profile.rating)} (${bnNum(profile.ratingCount)})',
                            ),
                          _InfoRow(
                            label: 'অনুসরণকারী',
                            value: '${bnNum(profile.followers)} জন',
                          ),
                          if (profile.area != null && profile.area!.isNotEmpty)
                            _InfoRow(label: 'এলাকা', value: profile.area!),
                          Divider(height: 24, color: colors.line),
                          if (!profile.acceptsMessages) ...[
                            const PdBanner(
                              message: 'এই ডাক্তার বর্তমানে বার্তা নিচ্ছেন না।',
                              tone: PdTone.warn,
                            ),
                            const SizedBox(height: 14),
                          ],
                          FilledButton.icon(
                            onPressed: profile.canMessage
                                ? () => _openChat(profile)
                                : null,
                            icon: const Icon(CommunityIcons.chat, size: 18),
                            label: Text(
                              profile.canMessage
                                  ? 'বার্তা পাঠান'
                                  : 'বার্তা উপলব্ধ নয়',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.primary,
                              disabledBackgroundColor: colors.bg,
                              disabledForegroundColor: colors.muted,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (profile.courses.isNotEmpty) ...[
                      Text(
                        'কোর্সসমূহ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final course in profile.courses)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.line),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CommunityIcons.course,
                                color: colors.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      course.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      course.isFree
                                          ? 'ফ্রি কোর্স'
                                          : '৳${bnNum(course.priceBdt)}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: colors.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
