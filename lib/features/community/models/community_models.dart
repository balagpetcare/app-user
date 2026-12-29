// COMMUNITY models: typed view models for the community feature screens.
// Every model parses the JSON the community backend returns (the `data`
// payload of the `{ok, data}` envelope). Unknown or missing fields degrade to
// safe defaults so the UI never crashes on partial payloads.

typedef CommunityJson = Map<String, dynamic>;

/// Tolerant string extraction used by all models.
String _text(dynamic value, [String fallback = '']) =>
    value is String ? value : fallback;

int _int(dynamic value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;

bool _bool(dynamic value, [bool fallback = false]) =>
    value is bool ? value : fallback;

DateTime? _date(dynamic value) {
  if (value is DateTime) return value;
  if (value is! String || value.isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  return parsed ?? DateTime.tryParse(value.replaceFirst(' ', 'T'));
}

List<CommunityJson> _list(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => CommunityJson.from(e)).toList()
    : const [];

List<String> _stringList(dynamic value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const [];

/// `GET /status` — the feature switch.
class CommunityStatus {
  const CommunityStatus({
    this.enabled = false,
    this.userId,
    this.isDoctor = false,
    this.tags = const [],
  });

  final bool enabled;
  final String? userId;
  final bool isDoctor;
  final List<String> tags;

  factory CommunityStatus.fromJson(CommunityJson json) => CommunityStatus(
    enabled: _bool(json['enabled']),
    userId: _text(json['userId']),
    isDoctor: _bool(json['isDoctor']),
    tags: _stringList(json['tags']),
  );
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.authorId,
    this.authorName,
    this.authorPhotoUrl,
    this.authorRole,
    this.authorIsDoctor = false,
    this.authorArea,
    this.bodyText,
    this.kind = 'TEXT',
    this.status = 'PUBLISHED',
    this.tags = const [],
    this.scheduledAt,
    this.audience = 'EVERYONE',
    this.commentsEnabled = true,
    this.sharingEnabled = true,
    this.commentCount = 0,
    this.likeCount = 0,
    this.shareCount = 0,
    this.createdAt,
    this.media = const [],
    this.liked = false,
    this.mine = false,
  });

  final String id;
  final String authorId;
  final String? authorName;
  final String? authorPhotoUrl;
  final String? authorRole;
  final bool authorIsDoctor;
  final String? authorArea;
  final String? bodyText;
  final String kind;
  final String status;
  final List<String> tags;
  final DateTime? scheduledAt;
  final String audience;
  final bool commentsEnabled;
  final bool sharingEnabled;
  final int commentCount;
  final int likeCount;
  final int shareCount;
  final DateTime? createdAt;
  final List<CommunityPostMedia> media;
  final bool liked;
  final bool mine;

  factory CommunityPost.fromJson(CommunityJson json) => CommunityPost(
    id: _text(json['id']),
    authorId: _text(json['authorId']),
    authorName: json['authorName'] is String
        ? json['authorName'] as String
        : _text(json['author']),
    authorPhotoUrl: _text(json['authorPhotoUrl']),
    authorRole: _text(json['authorRole']),
    authorIsDoctor: _bool(json['authorIsDoctor']),
    authorArea: _text(json['authorArea']),
    bodyText: json['bodyText'] is String ? json['bodyText'] as String : null,
    kind: _text(json['kind'], 'TEXT').toUpperCase(),
    status: _text(json['status'], 'PUBLISHED').toUpperCase(),
    tags: _stringList(json['tags']),
    scheduledAt: _date(json['scheduledAt']),
    audience: _text(json['audience'], 'EVERYONE').toUpperCase(),
    commentsEnabled: _bool(json['commentsEnabled'], true),
    sharingEnabled: _bool(json['sharingEnabled'], true),
    commentCount: _int(json['commentCount']),
    likeCount: _int(json['likeCount']),
    shareCount: _int(json['shareCount']),
    createdAt: _date(json['createdAt']),
    media: _list(json['media'])
        .map(CommunityPostMedia.fromJson)
        .toList(growable: false),
    liked: _bool(json['liked']),
    mine: _bool(json['mine']),
  );

  bool get hasMedia => media.isNotEmpty;
  bool get isVideo => kind == 'VIDEO' || media.any((m) => m.kind == 'VIDEO');
}

/// One comment (or reply) on a post. Replies are linked to a top-level parent
/// through [parentId]; the backend keeps replies to a single level.
class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.postId,
    this.parentId,
    required this.authorId,
    this.authorName,
    this.authorPhotoUrl,
    this.authorIsDoctor = false,
    this.bodyText = '',
    this.createdAt,
    this.mine = false,
  });

  final String id;
  final String postId;
  final String? parentId;
  final String authorId;
  final String? authorName;
  final String? authorPhotoUrl;
  final bool authorIsDoctor;
  final String bodyText;
  final DateTime? createdAt;
  final bool mine;

  bool get isReply =>
      parentId != null && parentId!.isNotEmpty && parentId != postId;

  factory CommunityComment.fromJson(CommunityJson json) => CommunityComment(
    id: _text(json['id']),
    postId: _text(json['postId'], _text(json['post'])),
    parentId:
        json['parentId'] is String && (json['parentId'] as String).isNotEmpty
        ? json['parentId'] as String
        : null,
    authorId: _text(json['authorId']),
    authorName: json['authorName'] is String
        ? json['authorName'] as String
        : _text(json['author']),
    authorPhotoUrl: _text(json['authorPhotoUrl']),
    authorIsDoctor: _bool(json['authorIsDoctor']),
    bodyText: _text(json['bodyText']),
    createdAt: _date(json['createdAt']),
    mine: _bool(json['mine']),
  );
}

class CommunityPostMedia {
  const CommunityPostMedia({
    required this.id,
    required this.kind,
    this.mediaAssetId,
    this.sortOrder = 0,
    this.url,
    this.posterUrl,
    this.durationSec = 0,
    this.status = 'READY',
  });

  final String id;
  final String kind;
  final String? mediaAssetId;
  final int sortOrder;
  final String? url;
  final String? posterUrl;
  final int durationSec;
  final String status;

  factory CommunityPostMedia.fromJson(CommunityJson json) => CommunityPostMedia(
    id: _text(json['id']),
    kind: _text(json['kind'], 'IMAGE').toUpperCase(),
    mediaAssetId: _text(json['mediaAssetId'], _text(json['mediaId'])),
    sortOrder: _int(json['sortOrder']),
    url: _text(json['url'], _text(json['renditionUrl'])),
    posterUrl: _text(json['posterUrl']),
    durationSec: _int(json['durationSec']),
    status: _text(json['status'], 'READY').toUpperCase(),
  );
}

/// One card inside a home section (e.g. a course row or a doctor card).
class CommunityCard {
  const CommunityCard({
    required this.id,
    this.title = '',
    this.subtitle = '',
    this.imageUrl,
    this.badge = '',
    this.priceBdt,
    this.target,
    this.children = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String badge;
  final int? priceBdt;
  final CommunityTarget? target;
  final List<CommunityCard> children;

  factory CommunityCard.fromJson(CommunityJson json) => CommunityCard(
    id: _text(json['id']),
    title: _text(json['title']),
    subtitle: _text(json['subtitle']),
    imageUrl: _text(json['imageUrl']),
    badge: _text(json['badge']),
    priceBdt: json['priceBdt'] is num
        ? (json['priceBdt'] as num).toInt()
        : null,
    target: json['target'] is Map
        ? CommunityTarget.fromJson(CommunityJson.from(json['target'] as Map))
        : null,
    children: _list(json['children']).map(CommunityCard.fromJson).toList(),
  );
}

/// Where a [CommunityCard] leads. `type` is one of PROFILE, COURSE,
/// SHOP_CATEGORY, SHOP_PRODUCT, SHOP_MEDICINE, HAAT_LISTING, DOCTOR_TOPIC.
class CommunityTarget {
  const CommunityTarget({required this.type, this.id = ''});

  final String type;
  final String id;

  factory CommunityTarget.fromJson(CommunityJson json) => CommunityTarget(
    type: _text(json['type']).toUpperCase(),
    id: _text(json['id']),
  );
}

class CommunitySection {
  const CommunitySection({
    required this.key,
    required this.title,
    this.titleEn = '',
    this.source = '',
    this.items = const [],
    this.audience = 'EVERYONE',
    this.interleaveAfter = 5,
    this.enabled = true,
    this.sortOrder = 0,
  });

  final String key;
  final String title;
  final String titleEn;
  final String source;
  final List<CommunityCard> items;
  final String audience;
  final int interleaveAfter;
  final bool enabled;
  final int sortOrder;

  factory CommunitySection.fromJson(CommunityJson json) => CommunitySection(
    key: _text(json['key'], _text(json['id'])),
    title: _text(json['title']),
    titleEn: _text(json['titleEn']),
    source: _text(json['source']),
    items: _list(json['items']).map(CommunityCard.fromJson).toList(),
    audience: _text(json['audience'], 'EVERYONE'),
    interleaveAfter: _int(json['interleaveAfter'], 5),
    enabled: _bool(json['enabled'], true),
    sortOrder: _int(json['sortOrder']),
  );
}

class CommunityFeedItem {
  const CommunityFeedItem.post(this.post) : type = 'post', section = null;
  const CommunityFeedItem.section(this.section) : type = 'section', post = null;

  final String type;
  final CommunityPost? post;
  final CommunitySection? section;

  static CommunityFeedItem fromJson(CommunityJson json) {
    final type = _text(json['type']);
    if (type == 'section' && json['section'] is Map) {
      return CommunityFeedItem.section(
        CommunitySection.fromJson(CommunityJson.from(json['section'] as Map)),
      );
    }
    if (json['post'] is Map) {
      return CommunityFeedItem.post(
        CommunityPost.fromJson(CommunityJson.from(json['post'] as Map)),
      );
    }
    return CommunityFeedItem.post(CommunityPost.fromJson(json));
  }
}

class CommunityFeedPage {
  const CommunityFeedPage({
    required this.items,
    this.nextCursor,
    this.hasMore = false,
  });

  final List<CommunityFeedItem> items;
  final String? nextCursor;
  final bool hasMore;

  factory CommunityFeedPage.fromJson(CommunityJson json) {
    final items = _list(json['items']).map(CommunityFeedItem.fromJson).toList();
    final cursor = _text(json['nextCursor']);
    return CommunityFeedPage(
      items: items,
      nextCursor: cursor.isEmpty ? null : cursor,
      hasMore: items.isNotEmpty && cursor.isNotEmpty,
    );
  }

  static CommunityFeedPage empty() => const CommunityFeedPage(items: []);
}

class CommunityCourse {
  const CommunityCourse({
    required this.id,
    required this.doctorId,
    required this.title,
    this.description = '',
    this.priceBdt = 0,
    this.status = 'DRAFT',
    this.freeLessonCount = 0,
    this._lessonCount,
    this.doctorName = '',
    this.doctorPhotoUrl,
    this.publishedAt,
    this.lessons = const [],
    this.createdAt,
    this.owned = false,
    this.mine = false,
    this.locked = false,
    this.coverUrl,
    this.reviewNote,
  });

  final String id;
  final String doctorId;
  final String title;
  final String description;
  final int priceBdt;
  final String status;
  final int freeLessonCount;
  final int? _lessonCount;

  /// Lists carry only the count; the course page carries the lessons.
  int get lessonCount => _lessonCount ?? lessons.length;
  final String doctorName;
  final String? doctorPhotoUrl;
  final DateTime? publishedAt;
  final List<CommunityLesson> lessons;
  final DateTime? createdAt;
  final bool owned;
  final bool mine;
  final bool locked;
  final String? coverUrl;
  final String? reviewNote;

  bool get isFree => priceBdt <= 0;
  bool get published => status == 'PUBLISHED';
  bool get inReview => status == 'REVIEW';

  factory CommunityCourse.fromJson(CommunityJson json) => CommunityCourse(
    id: _text(json['id']),
    doctorId: _text(json['doctorId'], _text(json['doctor'])),
    title: _text(json['title']),
    description: _text(json['description']),
    priceBdt: _int(json['priceBdt']),
    status: _text(json['status'], 'DRAFT').toUpperCase(),
    freeLessonCount: _int(json['freeLessonCount']),
    lessonCount: json['lessonCount'] is num
        ? (json['lessonCount'] as num).toInt()
        : null,
    doctorName: _text(json['doctorName']),
    doctorPhotoUrl: _text(json['doctorPhotoUrl']),
    publishedAt: _date(json['publishedAt']),
    createdAt: _date(json['createdAt']),
    lessons: _list(json['lessons'])
        .map(CommunityLesson.fromJson)
        .toList(growable: false),
    owned: _bool(json['owned']),
    mine: _bool(json['mine']),
    locked: _bool(json['locked']),
    coverUrl: _text(json['coverUrl']),
    reviewNote: _text(json['reviewNote']),
  );
}

class CommunityLesson {
  const CommunityLesson({
    required this.id,
    required this.courseId,
    required this.title,
    this.sortOrder = 0,
    this.mediaAssetId,
    this.isFree = false,
    this.previewSeconds = 0,
    this.locked = false,
    this.videoStatus = 'READY',
    this.durationSec = 0,
    this.seconds = 0,
    this.completed = false,
  });

  final String id;
  final String courseId;
  final String title;
  final int sortOrder;
  final String? mediaAssetId;
  final bool isFree;
  final int previewSeconds;
  final bool locked;
  final String videoStatus;
  final int durationSec;
  final int seconds;
  final bool completed;

  factory CommunityLesson.fromJson(CommunityJson json) => CommunityLesson(
    id: _text(json['id']),
    courseId: _text(json['courseId']),
    title: _text(json['title']),
    sortOrder: _int(json['sortOrder']),
    mediaAssetId: _text(json['mediaAssetId']),
    isFree: _bool(json['isFree']),
    previewSeconds: _int(json['previewSeconds']),
    locked: _bool(json['locked']),
    videoStatus: _text(json['videoStatus'], 'READY').toUpperCase(),
    durationSec: _int(json['durationSec']),
    seconds: _int(json['seconds']),
    completed: _bool(json['completed']),
  );
}

class CommunityConversation {
  const CommunityConversation({
    required this.id,
    this.peerId = '',
    this.peerName,
    this.peerIsDoctor = false,
    this.peerPhotoUrl,
    this.lastMessageAt,
    this.lastMessage,
    this.unread = false,
    this.unreadCount = 0,
    this.muted = false,
  });

  final String id;
  final String peerId;
  final String? peerName;
  final bool peerIsDoctor;
  final String? peerPhotoUrl;
  final DateTime? lastMessageAt;
  final CommunityMessage? lastMessage;
  final bool unread;
  final int unreadCount;
  final bool muted;

  factory CommunityConversation.fromJson(CommunityJson json) {
    final messages = _list(json['messages']);
    final last = messages.isEmpty
        ? null
        : CommunityMessage.fromJson(messages.last);
    return CommunityConversation(
      id: _text(json['id']),
      peerId: _text(json['peerId'], _text(json['userId'])),
      peerName: json['peerName'] is String ? json['peerName'] as String : null,
      peerIsDoctor: _bool(json['peerIsDoctor']),
      peerPhotoUrl: _text(json['peerPhotoUrl']),
      lastMessageAt: _date(json['lastMessageAt']),
      lastMessage: last,
      unread: _bool(json['unread']),
      unreadCount: _int(json['unreadCount']),
      muted: _bool(json['muted']),
    );
  }
}

class CommunityMessage {
  const CommunityMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.clientMessageId,
    required this.bodyText,
    this.status = 'SENT',
    this.createdAt,
    this.pending = false,
    this.mine = false,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String clientMessageId;
  final String bodyText;
  final String status;
  final DateTime? createdAt;
  final bool pending;
  final bool mine;

  /// Legacy helper kept for callers that still carry a "current user" id.
  bool sentByMe(String currentUserId) => mine || senderId == currentUserId;

  factory CommunityMessage.fromJson(CommunityJson json) => CommunityMessage(
    id: _text(json['id']),
    conversationId: _text(json['conversationId']),
    senderId: _text(json['senderId']),
    clientMessageId: _text(json['clientMessageId']),
    bodyText: _text(json['bodyText']),
    status: _text(json['status'], 'SENT').toUpperCase(),
    createdAt: _date(json['createdAt']),
    mine: _bool(json['mine']),
  );
}

class CommunityNotificationItem {
  const CommunityNotificationItem({
    required this.id,
    required this.type,
    this.scope = 'GENERAL',
    this.title = '',
    this.body = '',
    this.payload = const {},
    this.count = 0,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String type;
  final String scope;
  final String title;
  final String body;
  final CommunityJson payload;
  final int count;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get read => readAt != null;

  factory CommunityNotificationItem.fromJson(CommunityJson json) =>
      CommunityNotificationItem(
        id: _text(json['id']),
        type: _text(json['type']),
        scope: _text(json['scope'], 'GENERAL').toUpperCase(),
        title: _text(json['title']),
        body: _text(json['body']),
        payload: json['payload'] is Map
            ? CommunityJson.from(json['payload'] as Map)
            : const {},
        count: _int(json['count']),
        readAt: _date(json['readAt']),
        createdAt: _date(json['createdAt']),
      );
}

class CommunityProfileSummary {
  const CommunityProfileSummary({
    required this.userId,
    this.acceptsMessages = true,
    this.canMessage = false,
    this.posts = const [],
    this.courses = const [],
    this.followers = 0,
    this.following = 0,
    this.isFollowing = false,
    this.isBlocked = false,
    this.postCount = 0,
    this.nextCursor,
    this.name,
    this.photoUrl,
    this.role,
    this.headline,
    this.area,
    this.bio = '',
    this.experienceYears = 0,
    this.rating = 0,
    this.ratingCount = 0,
    this.mine = false,
  });

  final String userId;
  final bool acceptsMessages;
  final bool canMessage;
  final List<CommunityPost> posts;
  final List<CommunityCourse> courses;
  final int followers;
  final int following;
  final bool isFollowing;
  final bool isBlocked;
  final int postCount;
  final String? nextCursor;
  final String? name;
  final String? photoUrl;
  final String? role;
  final String? headline;
  final String? area;
  final String bio;
  final int experienceYears;
  final double rating;
  final int ratingCount;

  /// The same profile with the next page of posts added.
  CommunityProfileSummary withMorePosts(CommunityProfileSummary next) =>
      CommunityProfileSummary(
        userId: userId,
        acceptsMessages: acceptsMessages,
        canMessage: canMessage,
        posts: [...posts, ...next.posts],
        courses: courses,
        followers: followers,
        following: following,
        isFollowing: isFollowing,
        isBlocked: isBlocked,
        postCount: postCount,
        nextCursor: next.nextCursor,
        name: name,
        photoUrl: photoUrl,
        role: role,
        headline: headline,
        area: area,
        bio: bio,
        experienceYears: experienceYears,
        rating: rating,
        ratingCount: ratingCount,
        mine: mine,
      );
  final bool mine;

  factory CommunityProfileSummary.fromJson(CommunityJson json) {
    final profile = json['profile'] is Map
        ? CommunityJson.from(json['profile'] as Map)
        : json;
    final about = json['about'] is Map
        ? CommunityJson.from(json['about'] as Map)
        : const <String, dynamic>{};
    final cursor = _text(json['nextCursor']);
    return CommunityProfileSummary(
      userId: _text(profile['userId'], _text(json['userId'])),
      acceptsMessages: _bool(profile['acceptsMessages'], true),
      canMessage: _bool(profile['canMessage']),
      posts: _list(json['posts'])
          .map(CommunityPost.fromJson)
          .toList(growable: false),
      courses: _list(json['courses'])
          .map(CommunityCourse.fromJson)
          .toList(growable: false),
      followers: _int(json['followers']),
      following: _int(json['following']),
      isFollowing: _bool(json['isFollowing']),
      isBlocked: _bool(json['isBlocked']),
      postCount: _int(json['postCount']),
      nextCursor: cursor.isEmpty ? null : cursor,
      name: json['name'] is String ? json['name'] as String : null,
      photoUrl: _text(json['photoUrl']),
      role: json['role'] is String ? json['role'] as String : null,
      headline: json['headline'] is String ? json['headline'] as String : null,
      area: json['area'] is String ? json['area'] as String : null,
      bio: _text(about['bio']),
      experienceYears: _int(about['experienceYears']),
      rating: about['ratingAvg'] is num
          ? (about['ratingAvg'] as num).toDouble()
          : 0,
      ratingCount: _int(about['ratingCount']),
      mine: _bool(json['mine']),
    );
  }
}

class CommunityUnread {
  const CommunityUnread({this.general = 0, this.farm = 0});

  final int general;
  final int farm;

  int get total => general + farm;

  factory CommunityUnread.fromJson(CommunityJson json) =>
      CommunityUnread(general: _int(json['GENERAL']), farm: _int(json['FARM']));
}

class CommunitySearchResults {
  const CommunitySearchResults({
    this.profiles = const [],
    this.posts = const [],
    this.courses = const [],
  });

  final List<CommunityJson> profiles;
  final List<CommunityPost> posts;
  final List<CommunityCourse> courses;

  bool get isEmpty => profiles.isEmpty && posts.isEmpty && courses.isEmpty;

  factory CommunitySearchResults.fromJson(CommunityJson json) =>
      CommunitySearchResults(
        profiles: _list(json['profiles']),
        posts: _list(json['posts'])
            .map(CommunityPost.fromJson)
            .toList(growable: false),
        courses: _list(json['courses'])
            .map(CommunityCourse.fromJson)
            .toList(growable: false),
      );
}

/// Doctor earnings (`GET /doctor/earnings`).
class CommunityEarnings {
  const CommunityEarnings({
    this.months = const [],
    this.totalSales = 0,
    this.totalShareBdt = 0,
  });

  final List<CommunityEarningsMonth> months;
  final int totalSales;
  final int totalShareBdt;

  factory CommunityEarnings.fromJson(CommunityJson json) => CommunityEarnings(
    months: _list(json['months'])
        .map(CommunityEarningsMonth.fromJson)
        .toList(growable: false),
    totalSales: _int(json['totalSales']),
    totalShareBdt: _int(json['totalShareBdt']),
  );
}

class CommunityEarningsMonth {
  const CommunityEarningsMonth({
    this.month = '',
    this.sales = 0,
    this.gross = 0,
    this.share = 0,
  });

  final String month;
  final int sales;
  final int gross;
  final int share;

  factory CommunityEarningsMonth.fromJson(CommunityJson json) =>
      CommunityEarningsMonth(
        month: _text(json['month']),
        sales: _int(json['sales']),
        gross: _int(json['gross']),
        share: _int(json['share']),
      );
}
