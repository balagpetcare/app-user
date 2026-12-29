import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show kDebugMode, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telemed_mobile/telemed_mobile.dart';

import 'features/auth/auth_api.dart';
import 'features/pd_ui/pd_ui.dart';
import 'features/auth/auth_models.dart';
import 'features/auth/dynamic_onboarding.dart';
import 'features/auth/secure_token_storage.dart';
import 'features/deworming/state/deworming_providers.dart';

import 'features/shop/shop.dart';
import 'features/shop/data/shop_api.dart';
import 'features/shop/models/shop_models.dart';
import 'features/shop/pages/shop_addresses_page.dart';
import 'features/shop/pages/shop_home_page.dart';
import 'features/shop/pages/shop_list_page.dart';
import 'features/shop/pages/shop_order_pages.dart';
import 'features/shop/pages/shop_product_page.dart';
import 'features/shop/pages/shop_nav.dart';
import 'features/shop/state/shop_state.dart';
import 'features/shop/widgets/shop_format.dart';
import 'features/shop/widgets/shop_ui.dart';

// COMMUNITY BEGIN
import 'features/community/community_screen.dart';
// COMMUNITY END
// FREE ZONE LIVE BEGIN
import 'features/free_zone/free_zone_live.dart';
// FREE ZONE LIVE END

import 'features/ration/ration.dart';
import 'features/deworming/pages/deworming_pages.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'features/home/enterprise_dashboard.dart';
part 'features/home/doctor_profile.dart';
part 'features/home/doctor_directory.dart';
part 'features/home/doctor_discovery.dart';
part 'features/home/provider_directory.dart';
part 'features/home/provider_traffic.dart';
part 'features/home/home_shop_sections.dart';
part 'features/wallet/user_wallet.dart';
part 'features/farm/farm_shell.dart';
part 'features/farm/farm_data.dart';
part 'features/farm/farm_ui.dart';
part 'features/farm/farm_bulk_weight.dart';
part 'features/farm/farm_section_detail.dart';
part 'features/farm/farm_pages.dart';
part 'features/farm/farm_actions.dart';
part 'features/farm/farm_add_animal.dart';
part 'features/farm/farm_animal_forms.dart';
part 'features/farm/farm_animal_list.dart';
part 'features/farm/farm_animal_profile.dart';
part 'features/farm/farm_checker.dart';
part 'features/farm/farm_feed.dart';
part 'features/farm/farm_group_ration.dart';
part 'features/farm/farm_health.dart';
part 'features/farm/farm_library.dart';
part 'features/farm/farm_ops_pages.dart';
part 'features/farm/farm_quick_check.dart';
part 'features/farm/farm_ration_hub.dart';
part 'features/farm/farm_registration.dart';

part 'features/home/telemedicine_hub.dart';
part 'features/account/enterprise_account.dart';
part 'features/account/enterprise_auth_flow.dart';
part 'features/registry/enterprise_registry.dart';
part 'features/farms/feed_management.dart';
part 'features/farms/farm_planning.dart';
part 'features/farms/farm_operations.dart';
part 'features/farms/farm_all_care_schedule.dart';
part 'features/animals/animal_profile.dart';
part 'features/home/app_navigation.dart';
part 'features/haat/haat.dart';
part 'features/haat/haat_ui.dart';
part 'features/haat/haat_list.dart';
part 'features/haat/haat_detail.dart';
part 'features/haat/haat_sell.dart';
part 'features/haat/haat_post_animal.dart';
part 'features/haat/haat_post_produce.dart';
part 'features/haat/haat_post_price.dart';
part 'features/haat/haat_myads.dart';
part 'features/booking/add_animal_flow.dart';
part 'features/booking/animal_picker.dart';
part 'features/booking/booking_data.dart';
part 'features/booking/booking_models.dart';
part 'features/booking/booking_screen.dart';
part 'features/booking/booking_style.dart';
part 'features/booking/booking_widgets.dart';
part 'features/booking/time_selection_screen.dart';

Route<dynamic>? dewormingRoute(RouteSettings settings) {
  final name = settings.name ?? '';
  final match = RegExp(r'^/deworming/records/([^/]+)$').firstMatch(name);
  return match == null
      ? null
      : MaterialPageRoute<void>(
          builder: (_) => DewormHistoryPage(animalId: match.group(1)!),
        );
}

const _green = Color(0xFF087F5B);
const _darkGreen = Color(0xFF064E3B);
const _gold = Color(0xFFEABF42);

class AppConfig {
  static const _explicitUrl = String.fromEnvironment('API_BASE_URL');
  static const _channel = MethodChannel('pranidoctor/user_dev');
  static String _debugUrl = '';

  static Future<void> initialize() async {
    if (!kDebugMode || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final host = await _channel.invokeMethod<String>('host') ?? '';
      if (InternetAddress.tryParse(host)?.type == InternetAddressType.IPv4 &&
          !host.startsWith('127.')) {
        _debugUrl = 'http://$host:3000';
      }
    } on PlatformException {
      // An explicit API_BASE_URL can still be supplied.
    } on MissingPluginException {
      // Tests and non-Android platforms may not have the channel.
    }
  }

  static String get apiBaseUrl {
    final value = _explicitUrl.isNotEmpty
        ? _explicitUrl
        : (kDebugMode ? _debugUrl : '');
    return normalizeApiOrigin(value, allowLocalHttp: kDebugMode);
  }

  static String normalizeApiOrigin(
    String value, {
    required bool allowLocalHttp,
  }) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return '';
    }
    final octets = uri.host.split('.').map(int.tryParse).toList();
    final privateHost =
        octets.length == 4 &&
        octets.every((n) => n != null && n >= 0 && n <= 255) &&
        (octets[0] == 10 ||
            (octets[0] == 192 && octets[1] == 168) ||
            (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31) ||
            uri.host == '127.0.0.1');
    if (uri.scheme != 'https' &&
        !(allowLocalHttp && uri.scheme == 'http' && privateHost)) {
      return '';
    }
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  static const apiPrefix = '/api/mobile';
}

class ApiClient {
  ApiClient({HttpClient? client}) : _client = client ?? HttpClient();
  final HttpClient _client;
  Future<dynamic> get(String path) async {
    if (AppConfig.apiBaseUrl.isEmpty) {
      throw const ApiException('API_BASE_URL is not configured.');
    }
    final uri = Uri.parse('${AppConfig.apiBaseUrl}${AppConfig.apiPrefix}$path');
    try {
      final request = await _client
          .getUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Request failed (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      return body.isEmpty ? null : jsonDecode(body);
    } on TimeoutException {
      throw const ApiException('Request timed out.');
    } on SocketException {
      throw const ApiException('No internet connection.');
    } on FormatException {
      throw const ApiException('Invalid server response.');
    }
  }
}

class NetworkStatus {
  static Future<bool> hasInternet() async {
    try {
      final result = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    }
  }
}

enum AppLanguage { bengali, english }

enum AppAppearance { system, light, dark }

class AppController extends ChangeNotifier {
  AppController(this._preferences, {AuthApi? authApi})
    : authApi =
          authApi ??
          AuthApi(baseUrl: AppConfig.apiBaseUrl, storage: SecureTokenStorage());
  final SharedPreferences _preferences;
  final AuthApi authApi;
  AuthUser? user;
  bool authLoading = false;
  AppLanguage language = AppLanguage.bengali;
  AppAppearance appearance = AppAppearance.system;
  static Future<AppController> load([SharedPreferences? preferences]) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final controller = AppController(prefs);
    controller.language = AppLanguage.values.firstWhere(
      (value) => value.name == prefs.getString('app.language'),
      orElse: () => AppLanguage.bengali,
    );
    controller.appearance = AppAppearance.values.firstWhere(
      (value) => value.name == prefs.getString('app.appearance'),
      orElse: () => AppAppearance.system,
    );
    return controller;
  }

  Future<void> restoreSession() async {
    try {
      user = await authApi.me();
      notifyListeners();
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await authApi.storage.clear();
      }
    } catch (_) {
      // Preserve credentials during transient startup failures.
    }
  }

  Future<void> signOut() async {
    try {
      await TelemedPush.unregister(authApi.telemedRequest);
      await authApi.logout();
    } finally {
      user = null;
      notifyListeners();
    }
  }

  void clearUser() {
    user = null;
    notifyListeners();
  }

  Future<void> expireSessionFor(String? userId, Object error) async {
    if (error is! ApiException ||
        error.statusCode != 401 ||
        userId == null ||
        user?.id != userId) {
      return;
    }
    await authApi.storage.clear();
    if (user?.id == userId) clearUser();
  }

  Future<void> setUser(AuthUser value) async {
    user = value;
    notifyListeners();
  }

  ThemeMode get themeMode => switch (appearance) {
    AppAppearance.system => ThemeMode.system,
    AppAppearance.light => ThemeMode.light,
    AppAppearance.dark => ThemeMode.dark,
  };
  Future<void> setLanguage(AppLanguage value) async {
    language = value;
    await _preferences.setString('app.language', value.name);
    notifyListeners();
  }

  Future<void> setAppearance(AppAppearance value) async {
    appearance = value;
    await _preferences.setString('app.appearance', value.name);
    notifyListeners();
  }
}

class T {
  static const _copy = <String, Map<AppLanguage, String>>{
    'telemedicine': {
      AppLanguage.bengali: 'টেলিমেডিসিন',
      AppLanguage.english: 'Telemedicine',
    },
    'home': {AppLanguage.bengali: 'হোম', AppLanguage.english: 'Home'},
    'farm': {AppLanguage.bengali: 'আমার খামার', AppLanguage.english: 'My Farm'},
    'haat': {AppLanguage.bengali: 'হাট', AppLanguage.english: 'Haat'},
    'farmTab': {AppLanguage.bengali: 'খামার', AppLanguage.english: 'Farm'},
    'shopTab': {AppLanguage.bengali: 'দোকান', AppLanguage.english: 'Shop'},
    'services': {AppLanguage.bengali: 'সেবা', AppLanguage.english: 'Services'},
    'inbox': {AppLanguage.bengali: 'ইনবক্স', AppLanguage.english: 'Inbox'},
    'messages': {
      AppLanguage.bengali: 'বার্তা ও কল',
      AppLanguage.english: 'Messages and calls',
    },
    'profile': {
      AppLanguage.bengali: 'প্রোফাইল',
      AppLanguage.english: 'Profile',
    },
    'appointments': {
      AppLanguage.bengali: 'আমার অ্যাপয়েন্টমেন্ট',
      AppLanguage.english: 'My Appointments',
    },
    'doctor': {
      AppLanguage.bengali: 'অনলাইন ডাক্তার',
      AppLanguage.english: 'Online Doctor',
    },
    'ai': {
      AppLanguage.bengali: 'এআই সহকারী',
      AppLanguage.english: 'AI Assistant',
    },
    'animals': {
      AppLanguage.bengali: 'প্রাণীর তথ্য',
      AppLanguage.english: 'Animal Information',
    },
    'feed': {
      AppLanguage.bengali: 'খাদ্য ও পুষ্টি',
      AppLanguage.english: 'Feed & Nutrition',
    },
    'shop': {
      AppLanguage.bengali: 'পণ্য / দোকান',
      AppLanguage.english: 'Products / Shop',
    },
    'orders': {AppLanguage.bengali: 'অর্ডার', AppLanguage.english: 'Orders'},
    'notifications': {
      AppLanguage.bengali: 'বিজ্ঞপ্তি',
      AppLanguage.english: 'Notifications',
    },
    'membership': {
      AppLanguage.bengali: 'সদস্যতা',
      AppLanguage.english: 'Membership',
    },
    'settings': {
      AppLanguage.bengali: 'সেটিংস',
      AppLanguage.english: 'Settings',
    },
    'language': {AppLanguage.bengali: 'ভাষা', AppLanguage.english: 'Language'},
    'theme': {AppLanguage.bengali: 'থিম', AppLanguage.english: 'Theme'},
    'help': {
      AppLanguage.bengali: 'সাহায্য ও সহায়তা',
      AppLanguage.english: 'Help & Support',
    },
    'about': {
      AppLanguage.bengali: 'প্রাণী ডাক্তার সম্পর্কে',
      AppLanguage.english: 'About Prani Doctor',
    },
    'privacy': {
      AppLanguage.bengali: 'গোপনীয়তা নীতি',
      AppLanguage.english: 'Privacy Policy',
    },
    'terms': {
      AppLanguage.bengali: 'শর্তাবলী',
      AppLanguage.english: 'Terms & Conditions',
    },
    'login': {
      AppLanguage.bengali: 'লগইন / নিবন্ধন',
      AppLanguage.english: 'Login / Register',
    },
    'logout': {AppLanguage.bengali: 'লগআউট', AppLanguage.english: 'Log out'},
    'phone': {
      AppLanguage.bengali: 'ফোন নম্বর',
      AppLanguage.english: 'Phone number',
    },
    'guest': {
      AppLanguage.bengali: 'অতিথি ব্যবহারকারী',
      AppLanguage.english: 'Guest user',
    },
    'welcome': {
      AppLanguage.bengali: 'আপনার প্রাণীর যত্নে পাশে আছি',
      AppLanguage.english: 'Here for your animals',
    },
    'chooseService': {
      AppLanguage.bengali: 'সেবা বেছে নিন',
      AppLanguage.english: 'Choose a service',
    },
    'vet': {
      AppLanguage.bengali: 'ডাক্তারের পরামর্শ',
      AppLanguage.english: 'Vet consultation',
    },
    'vaccination': {
      AppLanguage.bengali: 'টিকা ও স্বাস্থ্য',
      AppLanguage.english: 'Vaccination',
    },
    'featured': {
      AppLanguage.bengali: 'প্রচারিত সেবা',
      AppLanguage.english: 'Featured service',
    },
    'offline': {
      AppLanguage.bengali: 'অফলাইন মোড',
      AppLanguage.english: 'Offline mode',
    },
    'online': {
      AppLanguage.bengali: 'ইন্টারনেট সংযুক্ত',
      AppLanguage.english: 'Internet connected',
    },
    'retry': {
      AppLanguage.bengali: 'আবার চেষ্টা করুন',
      AppLanguage.english: 'Try again',
    },
    'system': {
      AppLanguage.bengali: 'ডিভাইসের ডিফল্ট',
      AppLanguage.english: 'System Default',
    },
    'light': {
      AppLanguage.bengali: 'লাইট মোড',
      AppLanguage.english: 'Light Mode',
    },
    'dark': {
      AppLanguage.bengali: 'ডার্ক মোড',
      AppLanguage.english: 'Dark Mode',
    },
    'appearance': {
      AppLanguage.bengali: 'দৃশ্যমানতা',
      AppLanguage.english: 'Appearance',
    },
    'account': {
      AppLanguage.bengali: 'অ্যাকাউন্ট ও প্রোফাইল',
      AppLanguage.english: 'Account & Profile',
    },
    'notificationSettings': {
      AppLanguage.bengali: 'বিজ্ঞপ্তি পছন্দ',
      AppLanguage.english: 'Notification preferences',
    },
    'backendPlaceholder': {
      AppLanguage.bengali: 'এই সেবা ব্যাকএন্ড সংযোগের পর উপলব্ধ হবে।',
      AppLanguage.english:
          'This service will be available after backend integration.',
    },
    'languageSelected': {
      AppLanguage.bengali: 'বাংলা',
      AppLanguage.english: 'English',
    },
    'title': {
      AppLanguage.bengali: 'প্রাণী ডাক্তার',
      AppLanguage.english: 'Prani Doctor',
    },
  };
  static String of(AppLanguage language, String key) =>
      _copy[key]?[language] ?? key;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.initialize();
  runApp(const UserBootstrap());
  unawaited(TelemedPush.initialize('com.pranidoctor.user.pranidoctor_user'));
}

class UserBootstrap extends StatefulWidget {
  const UserBootstrap({super.key});

  @override
  State<UserBootstrap> createState() => _UserBootstrapState();
}

class _UserBootstrapState extends State<UserBootstrap> {
  late Future<AppController> controller = AppController.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<AppController>(
    future: controller,
    builder: (context, snapshot) {
      if (snapshot.hasData) return StartupApp(controller: snapshot.data!);
      if (snapshot.hasError) {
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    setState(() => controller = AppController.load()),
                child: const Text('আবার চেষ্টা করুন / Retry'),
              ),
            ),
          ),
        );
      }
      return const MaterialApp(
        home: BrandStartupScreen(language: AppLanguage.bengali),
      );
    },
  );
}

class StartupApp extends StatefulWidget {
  const StartupApp({required this.controller, super.key});
  final AppController controller;
  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  late final Future<void> startup = widget.controller.restoreSession().timeout(
    const Duration(seconds: 20),
    onTimeout: () {},
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done) {
        return PraniDoctorUserApp(controller: widget.controller);
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: BrandStartupScreen(language: widget.controller.language),
      );
    },
  );
}

class BrandStartupScreen extends StatelessWidget {
  const BrandStartupScreen({required this.language, super.key});
  final AppLanguage language;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/brand/app_icons/brand_mark.png',
              width: 144,
              height: 144,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 12),
            Text(
              T.of(language, 'title'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _darkGreen,
                fontSize: 24,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class PraniDoctorUserApp extends StatelessWidget {
  const PraniDoctorUserApp({super.key, this.controller});
  final AppController? controller;
  static ThemeData themeFor(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: _green,
      brightness: brightness,
      primary: dark ? const Color(0xFF6BD6A7) : _green,
      primaryContainer: dark
          ? const Color(0xFF164D3C)
          : const Color(0xFFDDEFE6),
      onPrimaryContainer: dark ? const Color(0xFFB5E9D1) : _darkGreen,
      secondary: dark ? const Color(0xFFECCB69) : _gold,
      surface: dark ? const Color(0xFF17231F) : Colors.white,
      error: dark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark
          ? const Color(0xFF101A16)
          : const Color(0xFFF7FAF8),
      // COMMUNITY BEGIN
      extensions: [dark ? CommunityColors.dark : CommunityColors.light],
      // COMMUNITY END
      fontFamily: 'NotoSansBengali',
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      dividerColor: scheme.outlineVariant,
    );
    final text = base.textTheme;
    return base.copyWith(
      textTheme: text.copyWith(
        bodySmall: text.bodySmall?.copyWith(height: 1.5, letterSpacing: 0),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.5, letterSpacing: 0),
        bodyLarge: text.bodyLarge?.copyWith(height: 1.5, letterSpacing: 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = controller;
    if (state == null) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Prani Doctor',
        theme: themeFor(Brightness.light),
        darkTheme: themeFor(Brightness.dark),
        themeMode: state.themeMode,
        locale: Locale(state.language == AppLanguage.bengali ? 'bn' : 'en'),
        navigatorObservers: [onboardingRouteObserver],
        home: OnboardingGate(
          api: state.authApi,
          bengali: state.language == AppLanguage.bengali,
          userId: state.user?.id,
          child: HomeShell(controller: state),
          onCompleted: (chosen) {
            if (chosen == 'FARM') _HomeShellState.instance?.openFarmTab();
          },
        ),
      ),
    );
  }
}

class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    required this.language,
    required this.user,
    required this.onMenu,
    required this.onProfile,
    required this.onNotifications,
    super.key,
  });
  final AppLanguage language;
  final AuthUser? user;
  final VoidCallback onMenu;
  final VoidCallback onProfile;
  final VoidCallback onNotifications;
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) => AppBar(
    leading: IconButton(
      tooltip: language == AppLanguage.bengali ? 'মেনু' : 'Menu',
      onPressed: onMenu,
      icon: const Icon(Icons.menu),
    ),
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (MediaQuery.sizeOf(context).width > 360 ||
            MediaQuery.textScalerOf(context).scale(16) <= 18) ...[
          ClipOval(
            child: Image.asset(
              'assets/brand/app_icons/brand_mark.png',
              width: 32,
              height: 32,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            T.of(language, 'title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    ),
    actions: [
      IconButton(
        tooltip: T.of(language, 'notifications'),
        onPressed: onNotifications,
        icon: const Icon(Icons.notifications_none),
      ),
      Padding(
        padding: const EdgeInsets.only(right: 10),
        child: IconButton(
          tooltip: T.of(language, 'profile'),
          onPressed: onProfile,
          icon: _HeaderAvatar(user: user),
        ),
      ),
    ],
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({required this.controller, super.key});
  final AppController controller;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// The visible home shell, so the onboarding hand-off can open the farm tab.
  static _HomeShellState? instance;

  /// Opens the Farm tab, where the existing farm registration starts.
  void openFarmTab() => select(_AppDestination.farm);

  final scaffoldKey = GlobalKey<ScaffoldState>();
  int index = _AppDestination.home;
  int homeRevision = 0;
  bool barsVisible = true;
  double scrollTravel = 0;
  Timer? revealTimer;
  AppLanguage get language => widget.controller.language;

  void handlePushNotification() {
    final id = TelemedPush.openNotificationId.value;
    if (!mounted || id == null || widget.controller.user == null) return;
    TelemedPush.openNotificationId.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.controller.user == null) return;
      unawaited(
        openPraniNotification(
          context: context,
          id: id,
          english: language == AppLanguage.english,
          fetch: widget.controller.authApi.notificationDetail,
          markRead: widget.controller.authApi.markNotificationRead,
        ),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void initState() {
    super.initState();
    instance = this;
    TelemedPush.openNotificationId.addListener(handlePushNotification);
    handlePushNotification();
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    handlePushNotification();
  }

  @override
  void dispose() {
    if (identical(instance, this)) instance = null;
    TelemedPush.openNotificationId.removeListener(handlePushNotification);
    revealTimer?.cancel();
    super.dispose();
  }

  void showBars() {
    revealTimer?.cancel();
    scrollTravel = 0;
    if (!barsVisible && mounted) setState(() => barsVisible = true);
  }

  bool handleScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification.metrics.pixels <= 1) {
      showBars();
      return false;
    }
    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      final delta = notification.scrollDelta ?? 0;
      if (delta == 0) return false;
      if (scrollTravel.sign != delta.sign) scrollTravel = 0;
      scrollTravel += delta;
      if (scrollTravel > 18 && barsVisible) {
        setState(() => barsVisible = false);
        scrollTravel = 0;
      } else if (scrollTravel < -18 && !barsVisible) {
        setState(() => barsVisible = true);
        scrollTravel = 0;
      }
    }
    if ((notification is ScrollUpdateNotification ||
            notification is ScrollEndNotification) &&
        !barsVisible) {
      revealTimer?.cancel();
      revealTimer = Timer(const Duration(milliseconds: 900), showBars);
    }
    return false;
  }

  void select(int value) {
    showBars();
    if (value == _AppDestination.profile) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileScreen(controller: widget.controller),
        ),
      );
      return;
    }
    if (value < 0 || value > _AppDestination.shop) return;
    setState(() {
      if (value == 0 && index != 0) homeRevision++;
      index = value;
    });
  }

  void openDoctors() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          DoctorDirectory(language: language, api: widget.controller.authApi),
    ),
  );

  void openDoctorProfile(String id) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DoctorProfileScreen(
        api: widget.controller.authApi,
        language: language,
        doctorId: id,
      ),
    ),
  );

  void openNearbyProvider(Map<String, dynamic> provider) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NearbyProviderDetailsScreen(
            api: widget.controller.authApi,
            language: language,
            kind: provider['kind']?.toString() ?? 'DOCTOR',
            providerId: provider['id']?.toString() ?? '',
          ),
        ),
      );

  void openNearbyMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NearbyProviderScreen(
        language: language,
        api: widget.controller.authApi,
        onOpenProvider: openNearbyProvider,
      ),
    ),
  );
  void openRegistry(bool farms) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => farms
          ? FarmPlanningHome(controller: widget.controller)
          : RegistryScreen(controller: widget.controller, farms: false),
    ),
  );

  void openMessages() {
    if (widget.controller.user == null) {
      select(_AppDestination.profile);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelemedInbox(
          request: widget.controller.authApi.telemedRequest,
          download: widget.controller.authApi.telemedDownload,
          userId: widget.controller.user?.id,
          english: language == AppLanguage.english,
          onBookDoctor: openDoctorProfile,
          mediaBaseUrl: AppConfig.apiBaseUrl,
          onNavigate: (destination) {
            if (destination == 2) return;
            Navigator.of(context).pop();
            if (destination == 0) select(_AppDestination.home);
            if (destination == 1) openTelemedicine();
            if (destination == 3) select(_AppDestination.profile);
          },
        ),
      ),
    );
  }

  /// Cross-feature routing for community home cards. Shop targets open the
  /// shop page wrapped in the active shop session; haat listings open the
  /// listing detail (fetched fresh from the server by id); doctor topics open
  /// the doctor profile. Without a live shop session, shop targets show a
  /// friendly "not available" snackbar.
  CommunityNavDelegate _communityNav() => CommunityNavDelegate(
    openShopCategory: (context, department, title) {
      final session = context
          .dependOnInheritedWidgetOfExactType<ShopScope>()
          ?.session;
      if (session == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('এই লিঙ্কটি এখন খোলা যাচ্ছে না।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShopScope(
            session: session,
            child: ShopListPage(
              query: ShopListQuery(department: department, title: title),
            ),
          ),
        ),
      );
    },
    openShopProduct: (context, kind, id) {
      final session = context
          .dependOnInheritedWidgetOfExactType<ShopScope>()
          ?.session;
      if (session == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('এই লিঙ্কটি এখন খোলা যাচ্ছে না।'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShopScope(
            session: session,
            child: ShopProductPage(kind: kind, id: id),
          ),
        ),
      );
    },
    openHaatListing: (context, listingId) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HaatListingPage(
            scope: HaatScope(
              api: widget.controller.authApi,
              language: language,
              userId: widget.controller.user?.id,
              onAddAnimal: (animalId) async {
                openRegistry(false);
                return true;
              },
            ),
            listing: {'id': listingId},
          ),
        ),
      );
    },
    openDoctorTopic: (context, doctorId) => openDoctorProfile(doctorId),
  );

  void openNotifications() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(T.of(language, 'notifications'))),
        body: AnimatedBuilder(
          animation: widget.controller,
          builder: (_, _) => EnterpriseInbox(
            controller: widget.controller,
            onProfile: () => select(_AppDestination.profile),
            active: true,
          ),
        ),
      ),
    ),
  );

  void openAppointments() {
    if (widget.controller.user == null) {
      select(_AppDestination.profile);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelemedAppointmentsPage(
          request: widget.controller.authApi.telemedRequest,
          download: widget.controller.authApi.telemedDownload,
          english: language == AppLanguage.english,
          onBookDoctor: openDoctorProfile,
        ),
      ),
    );
  }

  void openTelemedicine() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TelemedicineHub(
        language: language,
        onDoctors: openDoctors,
        onAppointments: openAppointments,
        onMessages: openMessages,
        onScan: () => _placeholder(context, language, 'prescription'),
      ),
    ),
  );
  void openDestination(String key) {
    Navigator.pop(context);
    if (key == 'telemedicine') return openTelemedicine();
    if (key == 'appointments') {
      return openAppointments();
    }
    if (key == 'messages') {
      openMessages();
      return;
    }
    if (key == 'farm') return select(_AppDestination.farm);
    if (key == 'animals') return openRegistry(false);
    if (key == 'home') return select(0);
    if (key == 'services') return select(_AppDestination.services);
    if (key == 'doctor' || key == 'vet') return openDoctors();
    if (key == 'inbox' || key == 'notifications') {
      return select(_AppDestination.inbox);
    }
    if (key == 'shop') return select(_AppDestination.shop);
    // COMMUNITY BEGIN
    if (key == 'community') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommunityHomeScreen(
            api: CommunityApi(widget.controller.authApi),
            nav: _communityNav(),
          ),
        ),
      );
      return;
    }
    // COMMUNITY END
    if (key == 'haat') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HaatHomePage(
            scope: HaatScope(
              api: widget.controller.authApi,
              language: language,
              userId: widget.controller.user?.id,
              onAddAnimal: (animalId) async {
                openRegistry(false);
                return true;
              },
            ),
          ),
        ),
      );
      return;
    }
    if (key == 'profile' || key == 'login') {
      return select(_AppDestination.profile);
    }
    if (key == 'settings' || key == 'language' || key == 'theme') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(controller: widget.controller),
        ),
      );
      return;
    }
    _placeholder(context, language, key);
  }

  @override
  Widget build(BuildContext context) => TelemedCallMonitor(
    enabled: widget.controller.user != null,
    userId: widget.controller.user?.id,
    english: language == AppLanguage.english,
    onBookDoctor: openDoctorProfile,
    mediaBaseUrl: AppConfig.apiBaseUrl,
    request: widget.controller.authApi.telemedRequest,
    download: widget.controller.authApi.telemedDownload,
    child: Scaffold(
      key: scaffoldKey,
      drawer: _NavigationDrawer(
        language: language,
        user: widget.controller.user,
        selectedIndex: index,
        onSelect: openDestination,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _SlidingBar(
              visible: barsVisible && index != _AppDestination.farm,
              child: AppHeader(
                language: language,
                user: widget.controller.user,
                onMenu: () => scaffoldKey.currentState?.openDrawer(),
                onProfile: () => select(_AppDestination.profile),
                onNotifications: openNotifications,
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: handleScroll,
                child: IndexedStack(
                  index: index,
                  children: [
                    EnterpriseHome(
                      key: ValueKey(homeRevision),
                      controller: widget.controller,
                      onNavigate: select,
                      onFarms: () => openRegistry(true),
                      onAnimals: () => openRegistry(false),
                      onAppointments: openAppointments,
                      onMessages: openMessages,
                      onScan: () =>
                          _placeholder(context, language, 'prescription'),
                    ),
                    FarmTab(
                      controller: widget.controller,
                      api: LiveFarmDataSource(widget.controller.authApi),
                    ),
                    EnterpriseServices(
                      language: language,
                      onDoctors: openDoctors,
                      onNearbyMap: openNearbyMap,
                      onWallet: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => UserWalletScreen(
                            api: widget.controller.authApi,
                            language: language,
                          ),
                        ),
                      ),
                      onShop: () => select(_AppDestination.shop),
                      onFarms: () => openRegistry(true),
                      onTelemedicine: openTelemedicine,
                      onPrescriptions: () =>
                          _placeholder(context, language, 'prescription'),
                      onInventory: () => openRegistry(true),
                      api: widget.controller.authApi,
                    ),
                    EnterpriseInbox(
                      controller: widget.controller,
                      onProfile: () => select(_AppDestination.profile),
                      onMessages: openMessages,
                      active: index == _AppDestination.inbox,
                    ),
                    _ShopTab(controller: widget.controller),
                  ],
                ),
              ),
            ),
            _SlidingBar(
              visible: barsVisible,
              child: BottomAppNavigation(
                language: language,
                selectedIndex: index,
                onSelect: select,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NavigationDrawer extends StatelessWidget {
  const _NavigationDrawer({
    required this.language,
    required this.user,
    required this.selectedIndex,
    required this.onSelect,
  });
  final AppLanguage language;
  final AuthUser? user;
  final int selectedIndex;
  final ValueChanged<String> onSelect;

  static const entries = <(String, IconData)>[
    ('home', Icons.home_outlined),
    ('farm', Icons.agriculture_outlined),
    ('services', Icons.medical_services_outlined),
    ('inbox', Icons.chat_bubble_outline),
    ('shop', Icons.storefront_outlined),
    ('haat', Icons.store_mall_directory_outlined),
    ('messages', Icons.forum_outlined),
    ('telemedicine', Icons.video_call_outlined),
    ('appointments', Icons.calendar_month_outlined),
    ('animals', Icons.pets_outlined),
    ('profile', Icons.person_outline),
    ('settings', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/brand/app_icons/brand_mark.png',
                          width: 40,
                          height: 40,
                          excludeFromSemantics: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          T.of(language, 'title'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      child: Icon(
                        Icons.person_outline,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      user?.name.isNotEmpty == true
                          ? user!.name
                          : T.of(language, 'guest'),
                    ),
                    subtitle: Text(
                      T.of(language, user == null ? 'login' : 'profile'),
                    ),
                    onTap: () => onSelect(user == null ? 'login' : 'profile'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (final entry in entries)
                    ListTile(
                      leading: Icon(entry.$2),
                      title: Text(T.of(language, entry.$1)),
                      selected:
                          entry.$1 ==
                          const [
                            'home',
                            'farm',
                            'services',
                            'inbox',
                            'shop',
                          ][selectedIndex],
                      selectedTileColor: scheme.primaryContainer,
                      selectedColor: scheme.onPrimaryContainer,
                      onTap: () => onSelect(entry.$1),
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

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.controller, super.key});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final language = controller.language;
    return Scaffold(
      appBar: AppBar(title: Text(T.of(language, 'settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, T.of(language, 'language'), [
            RadioGroup<AppLanguage>(
              groupValue: language,
              onChanged: (value) {
                if (value != null) controller.setLanguage(value);
              },
              child: Column(
                children: [
                  RadioListTile<AppLanguage>(
                    title: Text(T.of(language, 'languageSelected')),
                    value: AppLanguage.bengali,
                  ),
                  RadioListTile<AppLanguage>(
                    title: const Text('English'),
                    value: AppLanguage.english,
                  ),
                ],
              ),
            ),
          ]),
          _section(context, T.of(language, 'appearance'), [
            RadioGroup<AppAppearance>(
              groupValue: controller.appearance,
              onChanged: (value) {
                if (value != null) controller.setAppearance(value);
              },
              child: Column(
                children: [
                  for (final option in AppAppearance.values)
                    RadioListTile<AppAppearance>(
                      title: Text(T.of(language, option.name)),
                      value: option,
                    ),
                ],
              ),
            ),
          ]),
          _section(context, T.of(language, 'notificationSettings'), [
            if (controller.user != null)
              TelemedNotificationSettingsTile(
                request: controller.authApi.telemedRequest,
                english: language == AppLanguage.english,
              ),
            _NotificationPreferences(
              key: ValueKey(controller.user?.id),
              controller: controller,
            ),
          ]),
          _section(context, T.of(language, 'account'), [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(T.of(language, 'profile')),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ProfileScreen(controller: controller),
                ),
              ),
            ),
          ]),
          _section(context, T.of(language, 'help'), [
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: Text(T.of(language, 'backendPlaceholder')),
            ),
          ]),
          _section(context, T.of(language, 'about'), [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(T.of(language, 'title')),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> children) =>
      Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              ...children,
            ],
          ),
        ),
      );
}

String _authCopy(AppLanguage language, String bn, String en) =>
    language == AppLanguage.bengali ? bn : en;

class _FormWidth extends StatelessWidget {
  const _FormWidth({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: child,
    ),
  );
}

class CredentialEditScreen extends StatefulWidget {
  const CredentialEditScreen({required this.controller, super.key});
  final AppController controller;
  @override
  State<CredentialEditScreen> createState() => _CredentialEditScreenState();
}

class _CredentialEditScreenState extends State<CredentialEditScreen> {
  late final mobile = TextEditingController(
    text: widget.controller.user?.phone,
  );
  late final email = TextEditingController(text: widget.controller.user?.email);
  final password = TextEditingController();
  bool busy = false;
  String? error;
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);

  Future<void> save() async {
    final user = widget.controller.user;
    final nextMobile = mobile.text.trim();
    final nextEmail = email.text.trim().toLowerCase();
    final mobileChanged = nextMobile.isNotEmpty && nextMobile != user?.phone;
    final emailChanged =
        nextEmail.isNotEmpty && nextEmail != user?.email?.toLowerCase();
    if ((!mobileChanged && !emailChanged) || password.text.isEmpty) {
      setState(
        () => error = tr(
          'পরিবর্তিত তথ্য ও বর্তমান পাসওয়ার্ড দিন।',
          'Enter changed details and your current password.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.controller.authApi.changeCredentials(
        mobile: mobileChanged ? nextMobile : null,
        email: emailChanged ? nextEmail : null,
        currentPassword: password.text,
      );
      widget.controller.clearUser();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            'পরিবর্তন করা যায়নি। তথ্য ও পাসওয়ার্ড যাচাই করুন।',
            'Could not update. Check your details and password.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    mobile.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('অ্যাকাউন্টের তথ্য', 'Account details'))),
    body: SafeArea(
      child: _FormWidth(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              tr(
                'পরিবর্তনের পর সব ডিভাইসে আবার লগইন করতে হবে।',
                'After changing these details, sign in again on all devices.',
              ),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: mobile,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: tr('মোবাইল', 'Mobile')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr('ইমেইল', 'Email')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr('বর্তমান পাসওয়ার্ড', 'Current password'),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : save,
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('সংরক্ষণ করুন', 'Save')),
            ),
          ],
        ),
      ),
    ),
  );
}

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    required this.language,
    required this.titleKey,
    super.key,
  });
  final AppLanguage language;
  final String titleKey;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.construction_outlined,
              size: 54,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              T.of(language, titleKey),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              T.of(language, 'backendPlaceholder'),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}

class _PlaceholderMessage extends StatelessWidget {
  const _PlaceholderMessage({
    required this.language,
    required this.destination,
  });
  final AppLanguage language;
  final String destination;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(T.of(language, destination)),
    content: Text(T.of(language, 'backendPlaceholder')),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(T.of(language, 'retry')),
      ),
    ],
  );
}

void _placeholder(
  BuildContext context,
  AppLanguage language,
  String destination,
) => showDialog<void>(
  context: context,
  builder: (_) =>
      _PlaceholderMessage(language: language, destination: destination),
);

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({required this.bengali, super.key});
  final bool bengali;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 64),
            const SizedBox(height: 16),
            Text(
              bengali ? 'ইন্টারনেট সংযোগ নেই' : 'No internet connection',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(bengali ? 'আবার চেষ্টা করুন' : 'Try again'),
            ),
          ],
        ),
      ),
    ),
  );
}
