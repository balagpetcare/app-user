import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// file_picker is already used by the local `telemed_mobile` package this app
// depends on; it is not a new package.
// ignore_for_file: depend_on_referenced_packages
import 'package:file_picker/file_picker.dart';

import '../community_api.dart';
import '../../pd_ui/pd_ui.dart';
import '../widgets/community_widgets.dart';
import 'post_settings.dart';
import 'schedule_post.dart';
import 'scheduled_posts.dart';

/// One picked media on its way to the server: what the user sees and the
/// uploaded media asset id once the upload completes.
class _PickedMedia {
  _PickedMedia({
    required this.kind,
    this.mime = '',
    this.bytes = const [],
    this.platformFile,
    this.localName = '',
  });
  final String kind; // 'IMAGE' | 'VIDEO'
  final String mime;
  final List<int> bytes;
  final PlatformFile? platformFile;
  final String localName;
  String? assetId;
  bool uploading = false;
  String? error;

  bool get ready => assetId != null && assetId!.isNotEmpty;
}

/// Create post (design 12): text body, tag chips, audience toggle, optional
/// schedule link, post settings link, photos or one video, and publish /
/// save-draft actions. Every choice the user makes is sent to the server,
/// including tags, audience, comments/sharing choices (post settings), and a
/// `clientPostId` that is generated once per composition so a retry returns
/// the same post.
class CommunityCreatePostScreen extends StatefulWidget {
  const CommunityCreatePostScreen({super.key, this.api, this.draftPost});
  final CommunityApi? api;
  final dynamic draftPost;

  @override
  State<CommunityCreatePostScreen> createState() =>
      _CommunityCreatePostScreenState();
}

class _CommunityCreatePostScreenState extends State<CommunityCreatePostScreen> {
  static const int _serverLimit = 2000;
  static const int _maxPhotos = 10;
  static const Map<String, String> _tags = {
    'CATTLE': 'গরু',
    'GOAT': 'ছাগল',
    'POULTRY': 'মুরগি',
    'DUCK': 'হাঁস',
    'PET': 'পোষা প্রাণী',
    'FEED': 'খাবার',
    'GENERAL': 'সাধারণ',
  };

  late final TextEditingController _body = TextEditingController(
    text: widget.draftPost is Map
        ? ((widget.draftPost as Map)['bodyText'] ?? '') as String
        : '',
  );
  late final String _clientPostId =
      '${DateTime.now().microsecondsSinceEpoch}-${widget.hashCode.toRadixString(16)}';
  CommunityApi? _api;
  final Set<String> _selectedTags = {};
  bool _followersOnly = false;
  bool _commentsEnabled = true;
  bool _sharingEnabled = true;
  DateTime? _scheduledAt;
  bool _saving = false;
  String? _error;
  final List<_PickedMedia> _media = [];

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api ??= widget.api ?? CommunityScope.of(context);
  }

  bool get _hasVideo => _media.any((m) => m.kind == 'VIDEO');
  int get _photoCount => _media.where((m) => m.kind == 'IMAGE').length;
  bool get _uploading =>
      _media.any((m) => m.uploading || (m.error == null && !m.ready));

  // ------ media pick & upload ------------------------------------------------

  Future<void> _pickPhoto() async {
    final api = _api;
    if (api == null || _saving || _uploading) return;
    if (_photoCount >= _maxPhotos) {
      _snack('সর্বোচ্চ ${bnNum(_maxPhotos)}টি ছবি যোগ করা যাবে।');
      return;
    }
    if (_hasVideo) {
      _snack('একটি ভিডিওর সাথে ছবি যোগ করা যাবে না।');
      return;
    }
    try {
      final raw = await const MethodChannel('pranidoctor/photo')
          .invokeMethod<Map>('pick');
      if (raw == null) return; // cancelled
      final bytes = raw['bytes'];
      final mime = raw['mime'];
      if (bytes is! List<int> || mime is! String) return;
      final picked = _PickedMedia(kind: 'IMAGE', mime: mime, bytes: bytes);
      setState(() => _media.add(picked));
      await _uploadPhoto(picked);
    } on MissingPluginException {
      // Tests / non-Android platforms: pick via file_picker as a fallback.
      await _pickPhotoWithFilePicker();
    } on PlatformException {
      _snack('ছবিটি পড়া যায়নি।');
    }
  }

  Future<void> _pickPhotoWithFilePicker() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file == null || file.bytes == null) return;
    final ext = (file.extension ?? '').toLowerCase();
    final mime = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
        ? 'image/webp'
        : 'image/jpeg';
    final picked = _PickedMedia(
      kind: 'IMAGE',
      mime: mime,
      bytes: file.bytes!,
      localName: file.name,
    );
    setState(() => _media.add(picked));
    await _uploadPhoto(picked);
  }

  Future<void> _pickVideo() async {
    final api = _api;
    if (api == null || _saving || _uploading) return;
    if (_media.isNotEmpty) {
      _snack('একটি ভিডিওর সাথে ছবি যোগ করা যাবে না।');
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      withData: false,
    );
    final file = result?.files.firstOrNull;
    if (file == null) return;
    final ext = (file.extension ?? '').toLowerCase();
    if (!const ['mp4', 'mov', 'webm'].contains(ext)) {
      _snack('শুধু MP4, MOV বা WebM ভিডিও যোগ করা যাবে।');
      return;
    }
    final picked = _PickedMedia(
      kind: 'VIDEO',
      platformFile: file,
      localName: file.name,
    );
    setState(() => _media.add(picked));
    await _uploadVideo(picked);
  }

  Future<void> _uploadPhoto(_PickedMedia picked) async {
    final api = _api;
    if (api == null) return;
    setState(() => picked.uploading = true);
    try {
      final id = await api.uploadPhoto(picked.bytes, picked.mime);
      if (!mounted) return;
      setState(() {
        picked.assetId = id;
        picked.uploading = false;
        picked.error = null;
      });
    } on CommunityOfflineError {
      if (!mounted) return;
      setState(() {
        picked.uploading = false;
        picked.error = 'ইন্টারনেট সংযোগ নেই।';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        picked.uploading = false;
        picked.error = 'আপলোড ব্যর্থ হয়েছে।';
      });
    }
  }

  Future<void> _uploadVideo(_PickedMedia picked) async {
    final api = _api;
    final file = picked.platformFile;
    if (api == null || file == null) return;
    setState(() => picked.uploading = true);
    try {
      final id = await api.uploadVideo(file);
      if (!mounted) return;
      setState(() {
        picked.assetId = id;
        picked.uploading = false;
        picked.error = null;
      });
    } on CommunityOfflineError {
      if (!mounted) return;
      setState(() {
        picked.uploading = false;
        picked.error = 'ইন্টারনেট সংযোগ নেই।';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        picked.uploading = false;
        picked.error = 'ভিডিও আপলোড ব্যর্থ হয়েছে।';
      });
    }
  }

  void _removeMedia(_PickedMedia picked) {
    if (picked.uploading) return;
    setState(() => _media.remove(picked));
  }

  // ------ actions ------------------------------------------------------------

  Future<bool> _ensureUploadsDone() async {
    for (final picked in _media) {
      if (picked.ready || picked.error != null) continue;
      if (picked.kind == 'VIDEO') {
        await _uploadVideo(picked);
      } else {
        await _uploadPhoto(picked);
      }
    }
    if (!mounted) return false;
    return _media.every((m) => m.ready || m.error != null);
  }

  Future<void> _save({required bool draft}) async {
    final api = _api;
    if (api == null || _saving) return;
    final text = _body.text.trim();
    if (text.isEmpty && _media.isEmpty) {
      setState(() => _error = 'কিছু লিখুন।');
      return;
    }
    if (!draft) {
      final uploadsDone = await _ensureUploadsDone();
      if (!uploadsDone) {
        setState(() => _error = 'কিছু মিডিয়া আপলোড হয়নি। আবার চেষ্টা করুন।');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.createPost(
        bodyText: text,
        mediaAssetIds: _media
            .where((m) => m.ready)
            .map((m) => m.assetId!)
            .toList(),
        tags: _selectedTags.toList(),
        scheduledAt: _scheduledAt,
        draft: draft && _scheduledAt == null,
        audience: _followersOnly ? 'FOLLOWERS' : 'EVERYONE',
        commentsEnabled: _commentsEnabled,
        sharingEnabled: _sharingEnabled,
        clientPostId: _clientPostId,
      );
      if (!mounted) return;
      _snack(draft ? 'খসড়া সংরক্ষণ হয়েছে।' : 'পোস্ট প্রকাশিত হয়েছে।');
      Navigator.of(context).pop(true);
    } on CommunityOfflineError {
      if (!mounted) return;
      setState(() => _error = 'ইন্টারনেট সংযোগ নেই। আবার চেষ্টা করুন।');
    } on CommunityApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.message.isEmpty
            ? 'পোস্টটি পাঠানো যায়নি। আবার চেষ্টা করুন।'
            : error.message,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'পোস্টটি পাঠানো যায়নি। আবার চেষ্টা করুন।');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _openSchedule() {
    final api = _api;
    if (api == null) return;
    final saved = _scheduledAt;
    Navigator.of(context)
        .push<DateTime>(
          MaterialPageRoute<DateTime>(
            builder: (_) =>
                CommunitySchedulePostScreen(api: api, initial: saved),
          ),
        )
        .then((value) {
          if (value != null && mounted) setState(() => _scheduledAt = value);
        });
  }

  void _openSettings() {
    final api = _api;
    if (api == null) return;
    // Pre-publish post settings: values are passed through the callback and
    // sent with the create call (no post exists yet, so no server call).
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityPostSettingsScreen(
          api: api,
          postId: '',
          audience: _followersOnly ? 'FOLLOWERS' : 'EVERYONE',
          commentsEnabled: _commentsEnabled,
          sharingEnabled: _sharingEnabled,
          onChanged: (audience, comments, sharing) {
            if (!mounted) return;
            setState(() {
              _followersOnly = audience == 'FOLLOWERS';
              _commentsEnabled = comments;
              _sharingEnabled = sharing;
            });
          },
        ),
      ),
    );
  }

  void _openScheduledPosts() {
    final api = _api;
    if (api == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityScheduledPostsScreen(api: api),
      ),
    );
  }

  // ------ build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    final api = _api;
    final enabled = api != null && !_saving;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'পোস্ট তৈরি করুন',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: enabled ? _openScheduledPosts : null,
            style: TextButton.styleFrom(foregroundColor: colors.primary),
            child: const Text('নির্ধারিত ও খসড়া'),
          ),
        ],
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
            child: TextField(
              controller: _body,
              minLines: 6,
              maxLines: 12,
              autofocus: true,
              maxLength: _serverLimit,
              onChanged: (_) => setState(() {}),
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => Text(
                    '${bnNum(currentLength)} / ${bnNum(maxLength ?? 0)}',
                    style: TextStyle(fontSize: 12, color: colors.muted),
                  ),
              decoration: InputDecoration(
                hintText: 'কী নিয়ে কথা বলতে চান?',
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                hintStyle: TextStyle(color: colors.muted),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _MediaStrip(
            media: _media,
            canAddPhoto: enabled && !_hasVideo && _photoCount < _maxPhotos,
            canAddVideo: enabled && _media.isEmpty,
            onAddPhoto: _pickPhoto,
            onAddVideo: _pickVideo,
            onRemove: _removeMedia,
          ),
          const SizedBox(height: 14),
          Text(
            'ট্যাগ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _tags.entries)
                CommunityChoiceChip(
                  label: entry.value,
                  selected: _selectedTags.contains(entry.key),
                  onTap: enabled
                      ? () => setState(() {
                          if (_selectedTags.contains(entry.key)) {
                            _selectedTags.remove(entry.key);
                          } else if (_selectedTags.length < 3) {
                            _selectedTags.add(entry.key);
                          }
                        })
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.line),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                title: const Text(
                  'শুধু অনুসরণকারীরা দেখবে',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                value: _followersOnly,
                onChanged: enabled
                    ? (v) => setState(() => _followersOnly = v)
                    : null,
                activeTrackColor: colors.primary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ComposeLink(
            icon: CommunityIcons.calendar,
            title: _scheduledAt == null
                ? 'পরে পোস্ট করুন'
                : 'পোস্ট চলবে: ${bnTime(_scheduledAt)}',
            subtitle: 'তারিখ ও সময় বেছে নিন (বাংলাদেশ সময়)',
            onTap: enabled ? _openSchedule : null,
          ),
          const SizedBox(height: 10),
          _ComposeLink(
            icon: CommunityIcons.settings,
            title: 'পোস্ট সেটিংস',
            subtitle: 'অডিয়েন্স, মন্তব্য ও শেয়ার',
            onTap: enabled ? _openSettings : null,
          ),
          const SizedBox(height: 10),
          _ComposeLink(
            icon: CommunityIcons.draft,
            title: 'আমার পোস্ট',
            subtitle: 'খসড়া ও নির্ধারিত পোস্ট দেখুন',
            onTap: enabled ? _openScheduledPosts : null,
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            PdBanner(message: _error!, tone: PdTone.error),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: enabled ? () => _save(draft: true) : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('খসড়া সংরক্ষণ'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: enabled ? () => _save(draft: false) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _scheduledAt == null
                              ? 'প্রকাশ করুন'
                              : 'সময় নির্ধারণ করুন',
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MediaStrip extends StatelessWidget {
  const _MediaStrip({
    required this.media,
    required this.canAddPhoto,
    required this.canAddVideo,
    required this.onAddPhoto,
    required this.onAddVideo,
    required this.onRemove,
  });
  final List<_PickedMedia> media;
  final bool canAddPhoto;
  final bool canAddVideo;
  final VoidCallback onAddPhoto;
  final VoidCallback onAddVideo;
  final ValueChanged<_PickedMedia> onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: canAddPhoto ? onAddPhoto : null,
          icon: Icon(CommunityIcons.photo, size: 18, color: colors.primary),
          label: const Text('ছবি'),
          style: OutlinedButton.styleFrom(
            foregroundColor: colors.primary,
            side: BorderSide(color: colors.line),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: canAddVideo ? onAddVideo : null,
          icon: Icon(CommunityIcons.video, size: 18, color: colors.primary),
          label: const Text('ভিডিও'),
          style: OutlinedButton.styleFrom(
            foregroundColor: colors.primary,
            side: BorderSide(color: colors.line),
          ),
        ),
        if (media.isNotEmpty) ...[
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: media.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final picked = media[index];
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: colors.primaryLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: picked.uploading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                picked.error != null
                                    ? Icons.error_outline_rounded
                                    : picked.kind == 'VIDEO'
                                    ? CommunityIcons.video
                                    : CommunityIcons.photo,
                                size: 20,
                                color: picked.error != null
                                    ? colors.errorInk
                                    : colors.primary,
                              ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: InkWell(
                          onTap: () => onRemove(picked),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: colors.errorInk,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ComposeLink extends StatelessWidget {
  const _ComposeLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CommunityColors.of(context);
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: colors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: colors.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
