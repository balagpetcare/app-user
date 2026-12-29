// COMMUNITY feature barrel. Screens live one-per-file under `screens/`,
// shared UI under `widgets/`, state models under `models/`. This file only
// carries re-exports so existing imports keep working.
library;

import 'screens/home_feed.dart';

export 'community_api.dart';
export 'models/community_models.dart';
export 'widgets/community_widgets.dart';

export 'screens/home_feed.dart';
export 'screens/create_post.dart';
export 'screens/schedule_post.dart';
export 'screens/scheduled_posts.dart';
export 'screens/post_settings.dart';
export 'screens/search.dart';
export 'screens/profile.dart';
export 'screens/profile_details.dart';
export 'screens/inbox.dart';
export 'screens/main_home.dart';
export 'screens/chat.dart';
export 'screens/messaging_settings.dart';
export 'screens/course.dart';
export 'screens/notifications.dart';

/// Legacy alias: the community home screen.
typedef CommunityScreen = CommunityHomeScreen;
