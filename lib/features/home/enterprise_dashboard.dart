part of '../../main.dart';

class EnterpriseHome extends StatefulWidget {
  const EnterpriseHome({
    required this.controller,
    required this.onNavigate,
    required this.onFarms,
    required this.onAnimals,
    required this.onAppointments,
    required this.onMessages,
    required this.onScan,
    super.key,
  });
  final AppController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback onFarms;
  final VoidCallback onAnimals;
  final VoidCallback onAppointments;
  final VoidCallback onMessages;
  final VoidCallback onScan;
  @override
  State<EnterpriseHome> createState() => _EnterpriseHomeState();
}

class _EnterpriseHomeState extends State<EnterpriseHome> {
  int revision = 0;
  int session = 0;
  String? userId;
  _HomePlace? place;
  List<_HomeTaskRow> tasks = const [];
  FarmScope? farm;
  ShopSession? shop;

  AppLanguage get language => widget.controller.language;
  bool get bengali => language != AppLanguage.english;
  bool get signedIn => widget.controller.user != null;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    userId = widget.controller.user?.id;
    load();
    _loadCommunity();
  }

  @override
  void didUpdateWidget(covariant EnterpriseHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (userId != widget.controller.user?.id) {
      userId = widget.controller.user?.id;
      revision++;
      place = null;
      tasks = const [];
      farm = null;
      shop = null;
      load();
      _loadCommunity();
    }
  }

  /// Everything the home adds to the design's skeleton, one after another so a slow route never
  /// holds up the section above it. Each part is allowed to fail on its own.
  Future<void> load() async {
    final request = ++session;
    final loadedShop = await _loadShop();
    if (!mounted || request != session) return;
    setState(() => shop = loadedShop);
    final loadedPlace = await _loadPlace();
    if (!mounted || request != session) return;
    setState(() => place = loadedPlace);
    final loadedTasks = await _loadTasks();
    if (!mounted || request != session) return;
    setState(() {
      tasks = loadedTasks.rows;
      farm = loadedTasks.scope;
    });
  }

  Future<void> _refresh() async {
    setState(() => revision++);
    unawaited(_loadCommunity());
    await load();
  }

  /// The cart and wishlist every shop card on this page shares.
  Future<ShopSession?> _loadShop() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final cart = ShopCart(preferences);
      await cart.load();
      return ShopSession(
        source: ShopApi(widget.controller.authApi),
        app: widget.controller,
        cart: cart,
      );
    } catch (_) {
      return null;
    }
  }

  /// B6's starting point and B1's pin: the customer's own area name, and the point of the default
  /// saved address. The home never asks for the device location.
  Future<_HomePlace?> _loadPlace() async {
    final user = widget.controller.user;
    var label = (user?.area?.trim().isNotEmpty ?? false)
        ? user!.area!.trim()
        : null;
    double? latitude;
    double? longitude;
    if (signedIn) {
      try {
        final data = await widget.controller.authApi.shopRequest(
          'GET',
          '/addresses',
        );
        final rows = data['items'];
        final addresses = rows is List
            ? rows
                  .whereType<Map>()
                  .map(
                    (row) =>
                        ShopAddress.fromJson(Map<String, dynamic>.from(row)),
                  )
                  .toList()
            : const <ShopAddress>[];
        if (addresses.isNotEmpty) {
          final first = addresses.firstWhere(
            (address) => address.isDefault,
            orElse: () => addresses.first,
          );
          latitude = first.latitude;
          longitude = first.longitude;
          if (label == null) {
            final text = first.areaText.trim().isNotEmpty
                ? first.areaText.trim()
                : first.line.trim();
            label = text.isEmpty ? null : text.split(',').first.trim();
          }
        }
      } catch (_) {
        // No saved address yet, or offline: the greeting simply has no pin.
      }
    }
    if (label == null && latitude == null) return null;
    return _HomePlace(label, latitude, longitude);
  }

  /// B4 - today's work, from the routes the farm tab already uses: the care schedule first (a dose
  /// that is due or late), then the open tasks. Three at most.
  Future<({List<_HomeTaskRow> rows, FarmScope? scope})> _loadTasks() async {
    if (!signedIn) return (rows: const <_HomeTaskRow>[], scope: null);
    final source = LiveFarmDataSource(widget.controller.authApi);
    FarmScope? scope;
    try {
      final resolved = await FarmTab.resolve(source);
      scope = FarmScope(
        controller: widget.controller,
        api: source,
        site: resolved.site,
        section: resolved.section,
      );
    } catch (_) {
      return (rows: const <_HomeTaskRow>[], scope: null);
    }
    if (scope.farmId.isEmpty) {
      return (rows: const <_HomeTaskRow>[], scope: scope);
    }
    final rows = <_HomeTaskRow>[];
    try {
      final data = await source.farm(scope.farmId, 'care-schedule');
      for (final raw in FarmJson.rows(data, 'tasks')) {
        if (rows.length == 3) break;
        final state = FarmJson.text(raw['state']).toUpperCase();
        if (!const {
          'DUE',
          'TODAY',
          'LATE',
          'OVERDUE',
          'MISSED',
        }.contains(state)) {
          continue;
        }
        final kind = FarmJson.text(raw['kind']).toUpperCase();
        final dose = FarmJson.text(raw['titleBn'], FarmJson.text(raw['kind']));
        final animal = FarmJson.text(raw['name']);
        rows.add(
          _HomeTaskRow(
            kind: kind.isEmpty ? 'VACCINE' : kind,
            title: animal.isEmpty ? dose : '$animal’র $dose',
            subtitle: const {'LATE', 'OVERDUE', 'MISSED'}.contains(state)
                ? copy('দিতে দেরি হয়েছে', 'Overdue')
                : copy('আজ দেওয়ার দিন', 'Due today'),
          ),
        );
      }
    } catch (_) {
      // A care schedule that cannot be read must not hide the plain tasks below it.
    }
    if (rows.length < 3) {
      try {
        final data = await source.farm(scope.farmId, 'tasks');
        for (final raw in FarmJson.rows(data, 'tasks')) {
          if (rows.length == 3) break;
          if (FarmJson.text(raw['status']).toUpperCase() != 'OPEN') continue;
          final title = FarmJson.text(raw['title']);
          if (title.isEmpty) continue;
          final detail = FarmJson.text(raw['detail']);
          rows.add(
            _HomeTaskRow(
              kind: 'TASK',
              title: title,
              subtitle: detail.isEmpty ? copy('খোলা কাজ', 'Open task') : detail,
            ),
          );
        }
      } catch (_) {
        // Nothing else to show: the section is hidden while the list stays empty.
      }
    }
    return (rows: rows, scope: scope);
  }

  void _openSearch() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GlobalSearchPage(controller: widget.controller),
    ),
  );

  void _openEmergency() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EmergencyDoctorSearch(
        api: widget.controller.authApi,
        language: language,
      ),
    ),
  );

  void _openNearby() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NearbyProviderScreen(
        language: language,
        api: widget.controller.authApi,
      ),
    ),
  );

  /// Cross-feature routing for community home cards (same delegate as the app
  /// shell's). Shop targets go through ShopNav; haat listings open the detail
  /// (fetched fresh by id); doctor topics open the doctor profile.
  CommunityNavDelegate _communityNavDelegate() => CommunityNavDelegate(
    openShopCategory: (context, department, title) =>
        ShopNav.departmentList(context, department, title),
    openShopProduct: (context, kind, id) => ShopNav.product(context, kind, id),
    openHaatListing: (context, listingId) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HaatListingPage(
            scope: HaatScope(
              api: widget.controller.authApi,
              language: language,
              userId: widget.controller.user?.id,
            ),
            listing: {'id': listingId},
          ),
        ),
      );
    },
    openDoctorTopic: (context, doctorId) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DoctorProfileScreen(
            api: widget.controller.authApi,
            language: language,
            doctorId: doctorId,
          ),
        ),
      );
    },
  );

  void _openPlace() {
    final currentShop = shop;
    if (currentShop == null) {
      widget.onNavigate(_AppDestination.profile);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ShopScope(session: currentShop, child: const ShopAddressesPage()),
      ),
    );
  }

  void _openPage(FarmPage page) {
    final scope = farm;
    if (scope == null || scope.farmId.isEmpty) {
      widget.onNavigate(_AppDestination.farm);
      return;
    }
    FarmNav.open(context, scope, page);
  }

  /// B4 - the dose flow itself. It never marks the dose done from here.
  void _openDose() {
    final scope = farm;
    if (scope == null || scope.farmId.isEmpty) {
      widget.onNavigate(_AppDestination.farm);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FarmGroupDosePage(scope: scope)),
    );
  }

  void _openBreeding() {
    final scope = farm;
    if (scope == null || scope.farmId.isEmpty) {
      widget.onNavigate(_AppDestination.farm);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FarmHerdFocusPage(scope: scope, focus: FarmHerdFocus.breeding),
      ),
    );
  }

  /// ফ্রি জোন: direct free treatment by doctors who have opened their Free Zone.
  void _openFreeQuestions() {
    if (!signedIn) {
      widget.onNavigate(_AppDestination.profile);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FreeZoneLivePage(
          api: widget.controller.authApi,
          english: language == AppLanguage.english,
        ),
      ),
    );
  }

  void _openTelemedicine() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TelemedicineHub(
        language: language,
        onDoctors: _openHomeDoctor,
        onAppointments: widget.onAppointments,
        onMessages: widget.onMessages,
        onScan: widget.onScan,
      ),
    ),
  );

  void _openHomeDoctor() => _openDoctorPets(false);

  void _openPetDoctor() => _openDoctorPets(true);

  void _openDoctorPets(bool pets) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DoctorDiscoveryScreen(
        language: language,
        api: widget.controller.authApi,
        pets: pets,
      ),
    ),
  );

  void _openFeed() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FeedManagementScreen(controller: widget.controller),
    ),
  );

  void _openPetShop() {
    final currentShop = shop;
    if (currentShop == null) {
      widget.onNavigate(_AppDestination.shop);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScope(
          session: currentShop,
          child: const ShopAnimalPage(animal: 'pet'),
        ),
      ),
    );
  }

  // COMMUNITY BEGIN
  /// Whether the community is the home page. It is, for a signed-in customer,
  /// whenever an admin has switched it on. The last answer is kept on the
  /// phone, so the page is right at once and also without a connection.
  static const _communityKey = 'community.home.enabled';
  static bool? _communityKnown;
  bool? community = _communityKnown;

  Future<void> _loadCommunity() async {
    if (!signedIn) return;
    final requestUserId = userId;
    SharedPreferences? preferences;
    try {
      preferences = await SharedPreferences.getInstance();
      final saved = preferences.getBool(_communityKey);
      if (mounted && community == null && saved != null) {
        setState(() => community = saved);
      }
    } catch (_) {
      // Without the remembered answer the server's answer decides below.
    }
    final status = await CommunityApi(widget.controller.authApi).statusOrNull();
    if (!mounted || requestUserId != userId) return;
    final enabled = status?.enabled ?? community ?? false;
    _communityKnown = enabled;
    if (community != enabled) setState(() => community = enabled);
    if (status != null) await preferences?.setBool(_communityKey, enabled);
  }

  /// "সব দেখুন" of a home section: the app's own full list for it.
  VoidCallback? _sectionList(String source) => switch (source) {
    'DOCTORS' || 'DOCTOR_TOPICS' => _openHomeDoctor,
    'TECHNICIANS' => _openNearby,
    'SHOP_CATEGORIES' ||
    'SHOP_PRODUCTS' => () => widget.onNavigate(_AppDestination.shop),
    'HAAT' => _openHaat,
    _ => null,
  };

  Widget _communityHome() => CommunityMainHome(
    key: ValueKey(('community-home', userId)),
    api: CommunityApi(widget.controller.authApi),
    userName: widget.controller.user?.name ?? '',
    nav: _communityNavDelegate(),
    onSearch: _openSearch,
    onSeeAll: _sectionList,
    onRefresh: _refresh,
    shortcuts: [
      CommunityShortcut(
        label: copy('জরুরি ডাক্তার', 'Emergency'),
        icon: Icons.emergency_outlined,
        urgent: true,
        onTap: _openEmergency,
      ),
      CommunityShortcut(
        label: copy('ফ্রি জোন', 'Free Zone'),
        icon: Icons.volunteer_activism_outlined,
        onTap: _openFreeQuestions,
      ),
      CommunityShortcut(
        label: copy('ডাক্তার', 'Doctor'),
        icon: Icons.medical_services_outlined,
        onTap: _openHomeDoctor,
      ),
      CommunityShortcut(
        label: copy('হাট', 'Haat'),
        icon: Icons.store_mall_directory_outlined,
        onTap: _openHaat,
      ),
      CommunityShortcut(
        label: copy('দোকান', 'Shop'),
        icon: Icons.storefront_outlined,
        onTap: () => widget.onNavigate(_AppDestination.shop),
      ),
    ],
    notices: [
      if (tasks.isNotEmpty)
        HomeActionCard(
          icon: Icons.task_alt_outlined,
          iconBackground: const Color(0xFFFBF0CF),
          iconForeground: const Color(0xFF6B4F00),
          title: copy(
            'আজ খামারে ${shopNumber(tasks.length, bengali: bengali)}টি কাজ আছে',
            '${tasks.length} tasks on the farm today',
          ),
          subtitle: tasks.first.title,
          arrow: true,
          onTap: () => widget.onNavigate(_AppDestination.farm),
        ),
      _HomeInProgress(
        key: ValueKey(('progress', userId, revision)),
        controller: widget.controller,
        shop: shop,
        onAppointments: widget.onAppointments,
        onMessages: widget.onMessages,
      ),
    ],
  );

  void _openHaat() {
    if (!signedIn) {
      widget.onNavigate(_AppDestination.profile);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HaatHomePage(
          scope: HaatScope(
            api: widget.controller.authApi,
            language: language,
            userId: widget.controller.user?.id,
            onAddAnimal: (_) async {
              widget.onAnimals();
              return true;
            },
          ),
        ),
      ),
    );
  }

  /// The four main ways in, right under the emergency banner.
  List<HomeServiceTile> _mainTiles() => [
    HomeServiceTile(
      icon: Icons.volunteer_activism_outlined,
      label: copy('ফ্রি জোন', 'Free Zone'),
      background: const Color(0xFFE6EEF8),
      foreground: const Color(0xFF163A69),
      onTap: _openFreeQuestions,
    ),
    HomeServiceTile(
      icon: Icons.medical_services_outlined,
      label: copy('ডাক্তার', 'Doctor'),
      background: const Color(0xFFDDEFE6),
      foreground: const Color(0xFF064E3B),
      onTap: _openHomeDoctor,
    ),
    HomeServiceTile(
      icon: Icons.store_mall_directory_outlined,
      label: copy('হাট', 'Haat'),
      background: const Color(0xFFFBF0CF),
      foreground: const Color(0xFF6B4F00),
      onTap: _openHaat,
    ),
    HomeServiceTile(
      icon: Icons.storefront_outlined,
      label: copy('দোকান', 'Shop'),
      background: const Color(0xFFF5E9E0),
      foreground: const Color(0xFF6E3415),
      onTap: () => widget.onNavigate(_AppDestination.shop),
    ),
  ];
  // COMMUNITY END

  /// B7 - the design's eight tiles, in its order, each on a flow that already exists.
  List<HomeServiceTile> _serviceTiles() {
    const pale = Color(0xFFDDEFE6);
    const paleInk = Color(0xFF064E3B);
    const blue = Color(0xFFE6EEF8);
    const blueInk = Color(0xFF163A69);
    const warm = Color(0xFFF5E9E0);
    const warmInk = Color(0xFF6E3415);
    return [
      HomeServiceTile(
        icon: Icons.videocam_outlined,
        label: copy('অনলাইনে ডাক্তার', 'Doctor online'),
        background: pale,
        foreground: paleInk,
        onTap: _openTelemedicine,
      ),
      HomeServiceTile(
        icon: Icons.home_outlined,
        label: copy('বাড়িতে ডাক্তার', 'Doctor at home'),
        background: pale,
        foreground: paleInk,
        onTap: _openHomeDoctor,
      ),
      HomeServiceTile(
        icon: Icons.vaccines_outlined,
        label: copy('টিকা', 'Vaccination'),
        background: blue,
        foreground: blueInk,
        onTap: () => _openPage(FarmPage.health),
      ),
      HomeServiceTile(
        icon: Icons.medication_outlined,
        label: copy('কৃমিনাশক', 'Deworming'),
        background: blue,
        foreground: blueInk,
        onTap: _openDose,
      ),
      HomeServiceTile(
        icon: Icons.agriculture_outlined,
        label: copy('বীজ দেওয়া', 'Breeding'),
        background: warm,
        foreground: warmInk,
        onTap: _openBreeding,
      ),
      HomeServiceTile(
        icon: Icons.monitor_heart_outlined,
        label: copy('গর্ভ পরীক্ষা', 'Pregnancy check'),
        background: warm,
        foreground: warmInk,
        onTap: _openBreeding,
      ),
      HomeServiceTile(
        icon: Icons.restaurant_outlined,
        label: copy('খাবারের তালিকা', 'Feed plan'),
        background: pale,
        foreground: paleInk,
        onTap: _openFeed,
      ),
      HomeServiceTile(
        icon: Icons.volunteer_activism_outlined,
        label: copy('ফ্রি জোন', 'Free Zone'),
        background: blue,
        foreground: blueInk,
        onTap: _openFreeQuestions,
      ),
    ];
  }

  Widget _tasksCard(BuildContext context) => HomeCard(
    divider: true,
    child: Column(
      children: [
        for (var index = 0; index < tasks.length; index++) ...[
          if (index > 0) const Divider(height: 1),
          HomeRowTile(
            icon: tasks[index].isDose
                ? Icons.vaccines_outlined
                : Icons.check_circle_outline,
            iconBackground: tasks[index].isDose
                ? const Color(0xFFFBF0CF)
                : const Color(0xFFDDEFE6),
            iconForeground: tasks[index].isDose
                ? const Color(0xFF6B4F00)
                : const Color(0xFF064E3B),
            title: tasks[index].title,
            subtitle: tasks[index].subtitle,
            trailingLabel: tasks[index].isDose
                ? copy('দিয়েছি', 'Given')
                : copy('খুলুন', 'Open'),
            onTap: tasks[index].isDose
                ? _openDose
                : () => _openPage(FarmPage.tasks),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    // COMMUNITY BEGIN: the community page is the home page. The dashboard below
    // stays for guests, and for as long as an admin keeps the community off.
    if (signedIn && community == true) return _communityHome();
    // COMMUNITY END
    final user = widget.controller.user;
    final currentPlace = place;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: _DashboardScroll(
        children: [
          HomeSearchPill(
            hint: copy(
              'ডাক্তার, সেবা বা পণ্য খুঁজুন',
              'Search doctors, services or products',
            ),
            onTap: _openSearch,
          ),
          const SizedBox(height: 16),
          _HomeGreeting(
            title: user == null
                ? copy('প্রাণী ডাক্তারে স্বাগতম', 'Welcome to PraniDoctor')
                : copy('স্বাগতম, ${user.name}', 'Welcome, ${user.name}'),
            subtitle: user == null
                ? copy('কাকে দরকার, নিচে বেছে নিন', 'Pick who you need below')
                : tasks.isEmpty
                ? copy('আজ জরুরি কিছু বাকি নেই', 'Nothing urgent today')
                : copy(
                    'আজ খামারে ${shopNumber(tasks.length, bengali: bengali)}টি কাজ আছে',
                    'You have ${tasks.length} tasks on the farm today',
                  ),
            place: currentPlace?.label,
            onPlace: currentPlace?.label == null ? null : _openPlace,
          ),
          const SizedBox(height: 14),
          _ServiceEmergencyBanner(
            title: copy(
              'জরুরি? এখনই ডাক্তার ডাকুন',
              'Emergency? Call a doctor now',
            ),
            subtitle: copy('এপস থেকেই কথা বলুন', 'Talk from inside the app'),
            onTap: _openEmergency,
          ),
          // COMMUNITY BEGIN
          const SizedBox(height: 14),
          HomeServiceGrid(tiles: _mainTiles()),
          if (signedIn) ...[
            const SizedBox(height: 14),
            FreeZoneHomeCard(
              key: ValueKey(('free-zone', userId, revision)),
              api: widget.controller.authApi,
              english: language == AppLanguage.english,
            ),
          ],
          // COMMUNITY END
          const SizedBox(height: 22),
          HomeSectionTitle(copy('কাকে দরকার?', 'Who do you need?')),
          const SizedBox(height: 12),
          // IntrinsicHeight gives both tiles the taller one's height: a Row cannot stretch inside a
          // scrolling column, where the height is unbounded.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: HomeNeedTile(
                    icon: Icons.person_outline,
                    title: copy('ডাক্তার', 'Doctor'),
                    subtitle: copy('অনলাইনে বা বাড়িতে', 'Online or at home'),
                    tone: HomeTone.green,
                    onTap: _openHomeDoctor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HomeNeedTile(
                    icon: Icons.science_outlined,
                    title: copy('প্রজনন কর্মী', 'AI technician'),
                    subtitle: copy(
                      'বীজ দেওয়া, গর্ভ পরীক্ষা',
                      'Breeding, pregnancy',
                    ),
                    tone: HomeTone.gold,
                    onTap: _openNearby,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: HomeNeedTile(
                    icon: Icons.medical_services_outlined,
                    title: copy('স্বাস্থ্যকর্মী', 'Health worker'),
                    subtitle: copy('ইনজেকশন, স্যালাইন', 'Injection, saline'),
                    tone: HomeTone.blue,
                    onTap: _openNearby,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HomeNeedTile(
                    icon: Icons.storefront_outlined,
                    title: copy('দোকান', 'Shop'),
                    subtitle: copy(
                      'ওষুধ, খাদ্য, সরঞ্জাম',
                      'Medicine, feed, tools',
                    ),
                    tone: HomeTone.warm,
                    onTap: () => widget.onNavigate(_AppDestination.shop),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // B3: there is no assistant screen in the app, so the help row opens the all-services
          // list (H05), which is the services tab.
          HomeActionCard(
            icon: Icons.edit_outlined,
            iconBackground: const Color(0xFFDDEFE6),
            iconForeground: const Color(0xFF064E3B),
            title: copy(
              'কাকে ডাকবেন বুঝতে পারছেন না?',
              'Not sure who to call?',
            ),
            subtitle: copy(
              'সমস্যা লিখুন, আমরা খুঁজে দেব',
              'Write the problem, we will find help',
            ),
            arrow: true,
            onTap: () => widget.onNavigate(_AppDestination.services),
          ),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 22),
            HomeSectionTitle(
              copy('আজকের কাজ', "Today's tasks"),
              actionLabel: copy('আমার খামার', 'My farm'),
              onAction: widget.onFarms,
            ),
            const SizedBox(height: 8),
            _tasksCard(context),
          ],
          if (signedIn) ...[
            const SizedBox(height: 22),
            _HomeInProgress(
              key: ValueKey(('progress', userId, revision)),
              controller: widget.controller,
              shop: shop,
              onAppointments: widget.onAppointments,
              onMessages: widget.onMessages,
            ),
          ],
          const SizedBox(height: 22),
          _HomeNearby(
            key: ValueKey(('nearby', userId, revision, currentPlace?.latitude)),
            controller: widget.controller,
            place: currentPlace,
            onOpenMap: _openNearby,
          ),
          const SizedBox(height: 22),
          HomeSectionTitle(
            copy('সব সেবা', 'All services'),
            actionLabel: copy('আরও দেখুন', 'See all'),
            onAction: () => widget.onNavigate(_AppDestination.services),
          ),
          HomeServiceGrid(tiles: _serviceTiles()),
          if (shop != null) ...[
            const SizedBox(height: 22),
            HomeShopRow(
              key: ValueKey(('shop', userId, revision)),
              controller: widget.controller,
              session: shop!,
              onOpenShop: () => widget.onNavigate(_AppDestination.shop),
            ),
          ],
          if (signedIn) ...[
            const SizedBox(height: 22),
            _HomePets(
              key: ValueKey(('pets', userId, revision)),
              controller: widget.controller,
              shop: shop,
              onAdd: widget.onAnimals,
              onDoctor: _openPetDoctor,
              onPetShop: _openPetShop,
            ),
          ],
          if (!signedIn) ...[
            const SizedBox(height: 22),
            _HomeAnimalPicker(
              key: ValueKey(('animal', revision)),
              controller: widget.controller,
              onOpenShop: () => widget.onNavigate(_AppDestination.shop),
            ),
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => widget.onNavigate(_AppDestination.profile),
                icon: const Icon(Icons.login, size: 20),
                label: Text(T.of(language, 'login')),
              ),
            ),
          ],
          if (widget.controller.authApi.baseUrl.isEmpty) ...[
            const SizedBox(height: 22),
            _DashboardError(language: language, onRetry: _refresh),
          ],
          const SizedBox(height: 26),
        ],
      ),
    );
  }
}

class _DashboardScroll extends StatelessWidget {
  const _DashboardScroll({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsets.all(constraints.maxWidth >= 600 ? 24 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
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
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    required this.icon,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          value.toString(),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.language, required this.onRetry});
  final AppLanguage language;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _authCopy(
          language,
          'তথ্য আনা যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
          'Could not load information. Check your connection and try again.',
        ),
      ),
      TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: Text(T.of(language, 'retry')),
      ),
    ],
  );
}

class _NotificationPreferences extends StatefulWidget {
  const _NotificationPreferences({required this.controller, super.key});
  final AppController controller;
  @override
  State<_NotificationPreferences> createState() =>
      _NotificationPreferencesState();
}

class _NotificationPreferencesState extends State<_NotificationPreferences> {
  Map<String, dynamic>? settings;
  bool busy = false;
  bool failed = false;
  static const fields = [
    ('pushEnabled', 'পুশ বিজ্ঞপ্তি', 'Push notifications'),
    ('treatmentReminderEnabled', 'চিকিৎসার রিমাইন্ডার', 'Treatment reminders'),
    ('vaccineReminderEnabled', 'টিকার রিমাইন্ডার', 'Vaccination reminders'),
    ('orderServiceEnabled', 'সেবা ও অর্ডারের খবর', 'Service and order updates'),
    ('marketingEnabled', 'প্রচারমূলক বিজ্ঞপ্তি', 'Promotional notifications'),
  ];
  String copy(String bn, String en) =>
      _authCopy(widget.controller.language, bn, en);
  @override
  void initState() {
    super.initState();
    if (widget.controller.user != null) load();
  }

  Future<void> load() async {
    final requestUserId = widget.controller.user?.id;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.controller.authApi.notificationSettings();
      if (!mounted) return;
      final values = result['settings'];
      if (values is! Map) throw const FormatException('Invalid settings.');
      setState(() {
        settings = Map<String, dynamic>.from(values);
        busy = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  Future<void> update(String key, bool value) async {
    final requestUserId = widget.controller.user?.id;
    setState(() => busy = true);
    try {
      final result = await widget.controller.authApi.updateNotificationSetting(
        key,
        value,
      );
      final values = result['settings'];
      if (values is! Map) throw const FormatException('Invalid settings.');
      if (mounted) setState(() => settings = Map<String, dynamic>.from(values));
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy(
                'পরিবর্তন সংরক্ষণ করা যায়নি।',
                'Could not save the change.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller.user == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          copy(
            'পছন্দ পরিবর্তন করতে লগইন করুন।',
            'Sign in to change preferences.',
          ),
        ),
      );
    }
    if (busy && settings == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (failed) {
      return _DashboardError(
        language: widget.controller.language,
        onRetry: load,
      );
    }
    return Column(
      children: [
        for (final field in fields)
          if (settings?[field.$1] is bool)
            SwitchListTile(
              value: settings![field.$1] as bool,
              onChanged: busy ? null : (value) => update(field.$1, value),
              title: Text(copy(field.$2, field.$3)),
            ),
      ],
    );
  }
}

class EnterpriseServices extends StatefulWidget {
  const EnterpriseServices({
    required this.language,
    required this.onDoctors,
    required this.onNearbyMap,
    required this.onWallet,
    required this.onShop,
    required this.onFarms,
    required this.onTelemedicine,
    required this.onPrescriptions,
    required this.onInventory,
    required this.api,
    super.key,
  });
  final AppLanguage language;
  final VoidCallback onDoctors;
  final VoidCallback onNearbyMap;
  final VoidCallback onWallet;
  final VoidCallback onShop;
  final VoidCallback onFarms;
  final VoidCallback onTelemedicine;
  final VoidCallback onPrescriptions;
  final VoidCallback onInventory;
  final AuthApi api;

  @override
  State<EnterpriseServices> createState() => _EnterpriseServicesState();
}

class _EnterpriseServicesState extends State<EnterpriseServices> {
  List<Map<String, dynamic>>? _homeAnimals;
  bool _homeAnimalsFailed = false;
  List<Map<String, dynamic>>? _homeDoctors;
  bool _homeDoctorsFailed = false;

  String _copy(String bn, String en) => _authCopy(widget.language, bn, en);

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  void initState() {
    super.initState();
    _loadHomeAnimals();
    _loadHomeDoctors();
  }

  /// All real discovery species (COW, GOAT, CHICKEN, DUCK, DOG, CAT, RABBIT,
  /// PET_BIRD with its 25 breeds, REPTILE, OTHER_PET) for the "আপনার প্রাণী
  /// বেছে নিন" section right on the সেবা home page, driven by the same
  /// endpoint the dedicated discovery screen uses.
  Future<void> _loadHomeAnimals() async {
    setState(() {
      _homeAnimalsFailed = false;
      _homeAnimals = null;
    });
    try {
      final instantResult = await widget.api.publicInstantSpecies();
      final instantSpecies = instantResult['species'] as List? ?? const [];
      final rows = instantSpecies
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      if (mounted) setState(() => _homeAnimals = rows);
    } catch (_) {
      if (mounted) setState(() => _homeAnimalsFailed = true);
    }
  }

  /// Up to 20 of the best-rated doctors, in a fresh random order each time the
  /// page opens. The directory search is public, so this works before sign-in.
  Future<void> _loadHomeDoctors() async {
    setState(() {
      _homeDoctorsFailed = false;
      _homeDoctors = null;
    });
    try {
      final data = await widget.api.searchProviders({
        'kinds': 'DOCTOR',
        'page': '1',
        'limit': '30',
        'sort': 'rating',
      });
      final rows = _doctorMaps(data['items']).toList()..shuffle();
      if (mounted) setState(() => _homeDoctors = rows.take(20).toList());
    } catch (_) {
      if (mounted) setState(() => _homeDoctorsFailed = true);
    }
  }

  void _openHomeDoctor(BuildContext context, Map<String, dynamic> doctor) {
    final id = doctor['id']?.toString() ?? '';
    if (id.isEmpty) return;
    _push(
      context,
      DoctorProfileScreen(
        api: widget.api,
        language: widget.language,
        doctorId: id,
      ),
    );
  }

  void _openHomeSpecies(BuildContext context, Map<String, dynamic> value) {
    if (value['group'] == 'FARM') {
      _push(
        context,
        _AnimalServiceModeScreen(
          api: widget.api,
          language: widget.language,
          animal: value,
          species: value['bookingSpecies'] as String,
          farm: true,
        ),
      );
      return;
    }
    _openHomeBird(context, value);
  }

  void _openHomeBird(BuildContext context, Map<String, dynamic> bird) {
    _push(
      context,
      _AnimalServiceModeScreen(
        api: widget.api,
        language: widget.language,
        animal: bird,
        species: bird['bookingSpecies'] as String,
      ),
    );
  }

  /// Opens the AI-technician (breeding worker) directory from the standalone
  /// card on the সেবা home page, between the animal picker and the bird
  /// breed gallery.
  void _openAiTechnicians(BuildContext context) {
    _push(
      context,
      _ProviderListScreen(
        api: widget.api,
        language: widget.language,
        kinds: const ['AI_TECHNICIAN'],
        nearby: false,
        onOpen: (item) {
          final kind = item['kind']?.toString() ?? 'AI_TECHNICIAN';
          final id = item['id'].toString();
          _push(
            context,
            NearbyProviderDetailsScreen(
              api: widget.api,
              language: widget.language,
              kind: kind,
              providerId: id,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeRows = _homeAnimals ?? const <Map<String, dynamic>>[];
    final homeBirds = homeRows
        .where((row) => row['code'] == 'PET_BIRD')
        .expand((row) => (row['children'] as List? ?? const []))
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    return _DashboardScroll(
      children: [
        _ServiceEmergencyBanner(
          title: _copy(
            'জরুরি? এখনই ডাক্তার ডাকুন',
            'Emergency? Call a doctor now',
          ),
          subtitle: _copy('অ্যাপ থেকেই কথা বলুন', 'Talk from inside the app'),
          onTap: () => _push(
            context,
            EmergencyDoctorSearch(api: widget.api, language: widget.language),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: Text(
            _copy('আপনার প্রাণী বেছে নিন', 'Choose your animal'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: Text(
            _copy(
              'ছবিতে ট্যাপ করুন, মিলে যাওয়া ডাক্তার দেখুন',
              'Tap a photo to see matching doctors',
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        if (_homeAnimalsFailed)
          _DashboardError(language: widget.language, onRetry: _loadHomeAnimals)
        else if (_homeAnimals == null)
          const LinearProgressIndicator()
        else if (homeRows.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => _AnimalDiscoveryGrid(
              animals: homeRows,
              selected: null,
              language: widget.language,
              columns: constraints.maxWidth >= 600 ? 5 : 4,
              showSelectionIcon: false,
              imageHeight: constraints.maxWidth >= 600 ? 88 : 64,
              onSelected: (value) => _openHomeSpecies(context, value),
            ),
          ),
        const SizedBox(height: 20),
        _AiTechnicianCard(
          language: widget.language,
          onTap: () => _openAiTechnicians(context),
        ),
        if (homeBirds.isNotEmpty) ...[
          const SizedBox(height: 20),
          _BirdInlineSection(
            language: widget.language,
            birds: homeBirds,
            onSelected: (bird) => _openHomeBird(context, bird),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: Text(
            _copy('ডাক্তার', 'Doctors'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 8),
        // IntrinsicHeight: a stretching Row cannot be laid out in the scrolling column's
        // unbounded height; it must take the taller tile's height instead.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _ServiceSquareTile(
                  icon: Icons.videocam_outlined,
                  image: 'assets/images/home/seba_video_call.png',
                  tone: _ServiceTone.green,
                  title: _copy('অনলাইনে কথা বলুন', 'Talk online'),
                  subtitle: _copy(
                    'লিখে, অডিও বা ভিডিওতে',
                    'Chat, audio or video',
                  ),
                  onTap: widget.onTelemedicine,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ServiceSquareTile(
                  icon: Icons.home_outlined,
                  image: 'assets/images/home/seba_home_visit.png',
                  tone: _ServiceTone.green,
                  title: _copy('বাড়িতে ডাক্তার', 'Doctor at home'),
                  subtitle: _copy('সময় বেছে ডাকুন', 'Pick a time to visit'),
                  onTap: widget.onDoctors,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DashboardPanel(
          child: Column(
            children: [
              _ServiceTile(
                icon: Icons.description_outlined,
                tone: _ServiceTone.green,
                title: _copy('আমার প্রেসক্রিপশন', 'My prescriptions'),
                subtitle: _copy('ওষুধও কিনতে পারবেন', 'and buy the medicine'),
                onTap: widget.onPrescriptions,
              ),
              Divider(
                height: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              _ServiceTile(
                icon: Icons.bolt_outlined,
                tone: _ServiceTone.green,
                title: _copy('জরুরি অনলাইন পরামর্শ', 'Emergency online advice'),
                subtitle: _copy(
                  'প্রাণীর ধরন বেছে ডাক্তার খুঁজুন',
                  'Choose an animal, find a doctor',
                ),
                onTap: () => _push(
                  context,
                  EmergencyDoctorSearch(
                    api: widget.api,
                    language: widget.language,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _HomeDoctorList(
          language: widget.language,
          api: widget.api,
          doctors: _homeDoctors,
          failed: _homeDoctorsFailed,
          onRetry: _loadHomeDoctors,
          onOpen: (doctor) => _openHomeDoctor(context, doctor),
          onSeeAll: widget.onDoctors,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

enum _ServiceTone { green, amber, blue, sand }

/// The soft square a service icon sits in. The tone only tints the icon; every tile also carries
/// its name in words.
class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final _ServiceTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (tone) {
      _ServiceTone.green => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      _ServiceTone.amber => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _ServiceTone.blue => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      _ServiceTone.sand => (scheme.surfaceContainerHighest, scheme.onSurface),
    };
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: foreground, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// The large "AI technician" card: a farm illustration across the top, the
/// title centred below it and a button that opens the breeding-worker list.
class _AiTechnicianCard extends StatelessWidget {
  const _AiTechnicianCard({required this.language, required this.onTap});

  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final english = language == AppLanguage.english;
    String t(String bn, String en) => english ? en : bn;
    const purple = Color(0xFF5B3F94);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 3 / 2,
              child: Image.asset(
                'assets/images/home/seba_ai_breeding.png',
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Color(0xFFE7E1F5),
                  child: Center(
                    child: Icon(
                      Icons.vaccines_outlined,
                      size: 52,
                      color: purple,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        t('কৃত্রিম প্রজনন কর্মী', 'Breeding workers'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: purple,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          t('নতুন', 'New'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(
                      'গাভীর কৃত্রিম প্রজনন — অভিজ্ঞ প্রজনন কর্মী বুক করুন',
                      'Artificial insemination — book an experienced technician',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onTap,
                      style: FilledButton.styleFrom(backgroundColor: purple),
                      icon: const Icon(Icons.format_list_bulleted),
                      label: Text(
                        t(
                          'কৃত্রিম প্রজনন কর্মীর তালিকা দেখুন',
                          'See breeding workers',
                        ),
                      ),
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

/// "ডাক্তারের তালিকা": up to 20 of the best doctors as compact rows. It reads
/// the public directory, so visitors who have not signed in see it too.
class _HomeDoctorList extends StatelessWidget {
  const _HomeDoctorList({
    required this.language,
    required this.api,
    required this.doctors,
    required this.failed,
    required this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });

  final AppLanguage language;
  final AuthApi api;
  final List<Map<String, dynamic>>? doctors;
  final bool failed;
  final VoidCallback onRetry;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final english = language == AppLanguage.english;
    String t(String bn, String en) => english ? en : bn;
    final rows = doctors;
    Widget body;
    if (failed) {
      body = _DashboardError(language: language, onRetry: onRetry);
    } else if (rows == null) {
      body = const LinearProgressIndicator();
    } else if (rows.isEmpty) {
      body = const SizedBox.shrink();
    } else {
      body = _DashboardPanel(
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
              _SeenProvider(
                api: api,
                kind: 'DOCTOR',
                id: rows[i]['id']?.toString(),
                child: _HomeDoctorRow(
                  item: rows[i],
                  english: english,
                  baseUrl: api.baseUrl,
                  onTap: () => onOpen(rows[i]),
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: Text(
            t('ডাক্তারের তালিকা', 'Our doctors'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: Text(
            t('আমাদের সেরা ডাক্তারগণ', 'Some of our best-rated doctors'),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        body,
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onSeeAll,
            icon: const Icon(Icons.medical_information_outlined),
            label: Text(t('সব ডাক্তার দেখুন', 'See all doctors')),
          ),
        ),
      ],
    );
  }
}

class _HomeDoctorRow extends StatelessWidget {
  const _HomeDoctorRow({
    required this.item,
    required this.english,
    required this.baseUrl,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final bool english;
  final String baseUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    String t(String bn, String en) => english ? en : bn;
    final rawName = item['name']?.toString().trim() ?? '';
    final name = rawName.isEmpty ? t('ডাক্তার', 'Doctor') : rawName;
    final subtitle = item['subtitle']?.toString().trim() ?? '';
    final specialization = item['specialization']?.toString().trim() ?? '';
    final detail = {
      subtitle,
      specialization,
    }.where((v) => v.isNotEmpty).join(' · ');
    final online = item['isOnline'] == true;
    final rating = item['rating'] is Map ? item['rating'] as Map : const {};
    final average = (rating['avg'] as num?)?.toDouble() ?? 0;
    final reviews = (rating['count'] as num?)?.toInt() ?? 0;
    // Lowest per-animal online fee. The directory reports offering prices only
    // (never the generic profile fee), so this is what a booking would cost.
    final fees = item['fees'] is Map ? item['fees'] as Map : const {};
    final onlineFee = fees['online'];
    final minFee =
        item['minPriceBdt'] ??
        (onlineFee is num && onlineFee > 0 ? onlineFee : null);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _ProviderPhoto(
              name: name,
              kind: 'DOCTOR',
              url: item['photoUrl']?.toString(),
              baseUrl: baseUrl,
              online: online,
            ),
            const SizedBox(width: 12),
            Expanded(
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (item['verified'] == true) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.verified, size: 16, color: scheme.primary),
                      ],
                    ],
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (average > 0 || online || minFee != null) ...[
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        if (online)
                          _ProviderFact(
                            icon: Icons.circle,
                            iconSize: 10,
                            label: t('এখন আছেন', 'Available now'),
                            color: scheme.primary,
                          ),
                        if (minFee != null)
                          _ProviderFact(
                            icon: Icons.payments_outlined,
                            label:
                                '৳\u00a0${shopNumber(minFee, bengali: !english)} ${t('থেকে', 'from')}',
                            color: scheme.primary,
                          ),
                        if (average > 0)
                          _ProviderFact(
                            icon: Icons.star_rounded,
                            iconColor: _gold,
                            label: reviews > 0
                                ? '${shopRating(average, bengali: !english)} (${_numLabel(reviews, english)})'
                                : shopRating(average, bengali: !english),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// A bigger square "primary action" tile: icon on top, title and subtitle
/// centred below, used for the two most-used doctor actions.
class _ServiceSquareTile extends StatelessWidget {
  const _ServiceSquareTile({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.image,
  });

  final IconData icon;

  /// Asset picture shown across the top of the tile instead of the icon box.
  final String? image;
  final _ServiceTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (tone) {
      _ServiceTone.green => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      _ServiceTone.amber => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _ServiceTone.blue => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      _ServiceTone.sand => (scheme.surfaceContainerHighest, scheme.onSurface),
    };
    final picture = image;
    if (picture != null) {
      return Semantics(
        button: true,
        child: Material(
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 104,
                  width: double.infinity,
                  child: Image.asset(
                    picture,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: background,
                      child: Center(
                        child: Icon(icon, color: foreground, size: 32),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      child: _DashboardPanel(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: foreground, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceEmergencyBanner extends StatelessWidget {
  const _ServiceEmergencyBanner({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      child: Material(
        color: scheme.error,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: scheme.onError,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onError,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onError,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onError),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InboxItem {
  const _InboxItem(this.title, this.body, this.read, {this.notification});
  final String title;
  final String body;
  final bool read;
  final PraniNotification? notification;
  factory _InboxItem.fromJson(dynamic value) {
    if (value is! Map ||
        value['title'] is! String ||
        value['body'] is! String) {
      throw const FormatException('Invalid notification.');
    }
    return _InboxItem(
      value['title'] as String,
      value['body'] as String,
      value['readAt'] != null,
      notification: PraniNotification.fromJson(value),
    );
  }
}

class EnterpriseInbox extends StatefulWidget {
  const EnterpriseInbox({
    required this.controller,
    required this.onProfile,
    required this.active,
    this.onMessages,
    super.key,
  });
  final AppController controller;
  final VoidCallback onProfile;
  final bool active;
  final VoidCallback? onMessages;
  @override
  State<EnterpriseInbox> createState() => _EnterpriseInboxState();
}

class _EnterpriseInboxState extends State<EnterpriseInbox>
    with WidgetsBindingObserver {
  List<_InboxItem> items = [];
  int total = 0;
  int generation = 0;
  bool loaded = false;
  bool loading = false;
  bool failed = false;
  bool marking = false;
  String? userId;
  AppLanguage get language => widget.controller.language;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TelemedPush.inboxRevision.addListener(refreshInbox);
    userId = widget.controller.user?.id;
    if (widget.active && userId != null) load();
  }

  void refreshInbox() {
    if (mounted &&
        widget.active &&
        widget.controller.user != null &&
        !loading &&
        !marking) {
      load();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshInbox();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TelemedPush.inboxRevision.removeListener(refreshInbox);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EnterpriseInbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (userId != widget.controller.user?.id) {
      userId = widget.controller.user?.id;
      generation++;
      items = [];
      total = 0;
      loaded = loading = failed = marking = false;
    }
    if (widget.active &&
        widget.controller.user != null &&
        !loaded &&
        !loading &&
        !failed) {
      load();
    }
  }

  Future<void> load({bool more = false}) async {
    if (widget.controller.user == null) return;
    final request = ++generation;
    final requestUserId = userId;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.controller.authApi.notifications(
        offset: more ? items.length : 0,
      );
      final raw = data['items'];
      final count = data['total'];
      if (raw is! List || count is! int) {
        throw const FormatException('Invalid inbox.');
      }
      final parsed = raw.map(_InboxItem.fromJson).toList();
      if (!mounted || request != generation) return;
      setState(() {
        items = more ? [...items, ...parsed] : parsed;
        total = count;
        loaded = true;
        loading = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(requestUserId, error);
      if (!mounted || request != generation) return;
      setState(() {
        failed = true;
        loading = false;
      });
    }
  }

  Future<void> markAll() async {
    if (marking) return;
    final request = ++generation;
    setState(() {
      marking = true;
      failed = false;
    });
    try {
      await widget.controller.authApi.markNotificationsRead();
      TelemedPush.inboxRevision.value++;
      if (!mounted || request != generation) return;
      setState(() => marking = false);
      await load();
    } catch (_) {
      if (!mounted || request != generation) return;
      setState(() {
        marking = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: load,
      child: _DashboardScroll(
        children: [
          Text(T.of(language, 'inbox'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            copy(
              'আপনার সেবাসংক্রান্ত বিজ্ঞপ্তি এখানে পাবেন।',
              'Your service notifications appear here.',
            ),
          ),
          const SizedBox(height: 24),
          if (widget.controller.user != null && widget.onMessages != null) ...[
            _DashboardPanel(
              child: _DashboardAction(
                icon: Icons.forum_outlined,
                title: T.of(language, 'messages'),
                subtitle: copy(
                  'কথোপকথন ও কল দেখুন',
                  'View conversations and calls',
                ),
                onTap: widget.onMessages,
              ),
            ),
            const SizedBox(height: 20),
          ],
          if (widget.controller.user == null)
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy(
                      'বিজ্ঞপ্তি দেখতে লগইন করুন।',
                      'Sign in to view notifications.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: widget.onProfile,
                    icon: const Icon(Icons.login),
                    label: Text(T.of(language, 'login')),
                  ),
                ],
              ),
            )
          else if (loading && !loaded)
            const Center(child: CircularProgressIndicator())
          else ...[
            if (failed) _DashboardError(language: language, onRetry: load),
            if (loaded && items.isEmpty && !failed)
              _DashboardPanel(
                child: Text(
                  copy('এখনো কোনো বিজ্ঞপ্তি নেই।', 'No notifications yet.'),
                ),
              ),
            if (items.any((item) => !item.read))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: marking || loading ? null : markAll,
                  child: Text(
                    copy('সব পড়া হয়েছে চিহ্নিত করুন', 'Mark all as read'),
                  ),
                ),
              ),
            for (final item in items) ...[
              PraniNotificationTile(
                item: item.notification!,
                english: language == AppLanguage.english,
                onOpen: () async {
                  final n = item.notification!;
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PraniNotificationDetail(
                        item: n,
                        english: language == AppLanguage.english,
                        onAction: (item) => openUserNoticeAction(
                          context,
                          widget.controller.authApi,
                          language,
                          item,
                        ),
                      ),
                    ),
                  );
                  if (!mounted || n.read || n.id.isEmpty) return;
                  try {
                    await widget.controller.authApi.markNotificationRead(n.id);
                    TelemedPush.inboxRevision.value++;
                    if (mounted) await load();
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            copy(
                              'পড়া হিসেবে চিহ্নিত করা যায়নি।',
                              'Could not mark as read.',
                            ),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            if (items.length < total)
              OutlinedButton(
                onPressed: loading || marking ? null : () => load(more: true),
                child: Text(copy('আরও দেখুন', 'Load more')),
              ),
          ],
        ],
      ),
    );
  }
}

/// Where the customer is, as the home needs it: the pin under the greeting and the point the
/// nearby cards are searched from. Both come from the saved address, never from a location prompt
/// on the home itself.
class _HomePlace {
  const _HomePlace(this.label, this.latitude, this.longitude);

  final String? label;
  final double? latitude;
  final double? longitude;

  bool get hasPoint => latitude != null && longitude != null;
}

/// One line of "আজকের কাজ".
class _HomeTaskRow {
  const _HomeTaskRow({
    required this.kind,
    required this.title,
    required this.subtitle,
  });

  /// `DEWORM`, `VACCINE` or `TASK`.
  final String kind;
  final String title;
  final String? subtitle;

  bool get isDose => kind == 'DEWORM' || kind == 'VACCINE';
}

/// One line of "এখন যা চলছে": an appointment, a running consultation or a live order.
class _ProgressRow {
  const _ProgressRow({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.label,
    this.id,
  });

  final String kind;
  final String title;
  final String subtitle;
  final String label;
  final String? id;

  bool get isOrder => kind == 'order';
}

/// B1 - the greeting card: the welcome, what is due today, the customer's area with a pin, and the
/// farmer-with-a-vet picture on the right at phone width.
class _HomeGreeting extends StatelessWidget {
  const _HomeGreeting({
    required this.title,
    required this.subtitle,
    required this.place,
    required this.onPlace,
  });

  final String title;
  final String subtitle;
  final String? place;
  final VoidCallback? onPlace;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = const Color(0xFF064E3B);
    const background = Color(0xFFDDEFE6);
    final width = MediaQuery.sizeOf(context).width;
    final showPicture = width.isFinite && width >= 320;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: text.titleLarge?.copyWith(
                        fontSize: 21,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: text.bodyMedium?.copyWith(
                        height: 1.45,
                        color: ink,
                      ),
                    ),
                    if (place != null)
                      InkWell(
                        onTap: onPlace,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.place_outlined, size: 18, color: ink),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  place!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (showPicture)
              SizedBox(
                width: 132,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.bottomCenter,
                    maxWidth: 235,
                    child: Image.asset(
                      'assets/images/home/hero_farm_vet.png',
                      width: 235,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.bottomCenter,
                      excludeFromSemantics: true,
                      cacheWidth: 470,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// B5 - the next appointment, a consultation that is running, and the active shop order. Nothing
/// is drawn when none of them is there.
class _HomeInProgress extends StatefulWidget {
  const _HomeInProgress({
    required this.controller,
    required this.shop,
    required this.onAppointments,
    required this.onMessages,
    super.key,
  });

  final AppController controller;
  final ShopSession? shop;
  final VoidCallback onAppointments;
  final VoidCallback onMessages;

  @override
  State<_HomeInProgress> createState() => _HomeInProgressState();
}

class _HomeInProgressState extends State<_HomeInProgress> {
  List<_ProgressRow> rows = const [];

  AppLanguage get language => widget.controller.language;
  bool get bengali => language != AppLanguage.english;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  /// A consultation in any of these states is over as far as the home is concerned.
  static const _closed = {
    'CANCELLED',
    'COMPLETED',
    'EXPIRED',
    'REFUNDED',
    'PAYMENT_FAILED',
    'PENDING_PAYMENT',
    'DECLINED',
    'NO_SHOW',
    'CLOSED',
    'REJECTED',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = widget.controller.authApi;
    final found = <_ProgressRow>[];
    try {
      final data = await api.telemedRequest(
        'GET',
        '/api/telemed/appointments/mine',
      );
      final list = data['appointments'];
      final upcoming = <Map>[];
      for (final raw in list is List ? list.whereType<Map>() : const <Map>[]) {
        final status = raw['status']?.toString().toUpperCase() ?? '';
        if (_closed.contains(status)) continue;
        upcoming.add(raw);
      }
      upcoming.sort((a, b) {
        final left =
            DateTime.tryParse(a['scheduledStart']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final right =
            DateTime.tryParse(b['scheduledStart']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return left.compareTo(right);
      });
      if (upcoming.isNotEmpty) {
        final raw = upcoming.first;
        final start = DateTime.tryParse(raw['scheduledStart']?.toString() ?? '')
            ?.toLocal();
        final name = raw['peerName']?.toString().trim() ?? '';
        found.add(
          _ProgressRow(
            kind: 'appointment',
            title: name.isEmpty
                ? copy('ডাক্তারের অ্যাপয়েন্টমেন্ট', 'Doctor appointment')
                : copy('$name-এর সঙ্গে কথা', 'Appointment with $name'),
            subtitle: start == null
                ? copy('সময় নির্ধারিত হয়নি', 'Time not set')
                : '${shopDate(start, bengali: bengali)} · ${shopTime(start, bengali: bengali)}',
            label: copy('খুলুন', 'Open'),
          ),
        );
      }
    } catch (_) {
      // No appointment list: the running consultation and the order still show.
    }
    try {
      final data = await api.telemedRequest('GET', '/api/telemed/instant/mine');
      final list = data['consultations'];
      for (final raw in list is List ? list.whereType<Map>() : const <Map>[]) {
        final status = raw['status']?.toString().toUpperCase() ?? '';
        if (status.isEmpty || _closed.contains(status)) continue;
        final name = raw['peerName']?.toString().trim() ?? '';
        found.add(
          _ProgressRow(
            kind: 'consultation',
            title: name.isEmpty
                ? copy('চলমান পরামর্শ', 'Consultation running')
                : copy(
                    '$name-এর সঙ্গে চলমান পরামর্শ',
                    'Consultation with $name',
                  ),
            subtitle: copy('চ্যাট ও কল দেখুন', 'See the chat and the call'),
            label: copy('খুলুন', 'Open'),
          ),
        );
        break;
      }
    } catch (_) {
      // Telemedicine is optional for the home; a failure here hides one line only.
    }
    final session = widget.shop;
    if (session != null) {
      try {
        final page = await session.source.orders(tab: 'all');
        for (final order in page.items) {
          if (!shopOrderIsActive(order.status)) continue;
          found.add(
            _ProgressRow(
              kind: 'order',
              title: shopOrderStatusName(order.status, bengali),
              subtitle: copy(
                '${shopNumber(order.itemCount, bengali: bengali)}টি পণ্য',
                '${order.itemCount} items',
              ),
              label: copy('দেখুন', 'See'),
              id: order.id,
            ),
          );
          break;
        }
      } catch (_) {
        // The order card is a convenience; the order list is still in the shop.
      }
    }
    if (mounted) setState(() => rows = found);
  }

  void _open(_ProgressRow row) {
    if (row.isOrder) {
      final session = widget.shop;
      final id = row.id;
      if (session == null || id == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShopScope(
            session: session,
            child: ShopOrderTrackingPage(orderId: id),
          ),
        ),
      );
      return;
    }
    if (row.kind == 'consultation') {
      widget.onMessages();
      return;
    }
    widget.onAppointments();
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionTitle(copy('এখন যা চলছে', 'Happening now')),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HomeActionCard(
              icon: row.isOrder
                  ? Icons.inventory_2_outlined
                  : row.kind == 'consultation'
                  ? Icons.chat_bubble_outline
                  : Icons.event_available_outlined,
              iconBackground: const Color(0xFF064E3B),
              iconForeground: Colors.white,
              title: row.title,
              subtitle: row.subtitle,
              trailingLabel: row.label,
              onTap: () => _open(row),
            ),
          ),
      ],
    );
  }
}

/// B6 - who is nearby: the drawn map, the four tabs the design shows, and up to three cards with
/// distance, rating and whether the provider is online right now.
class _HomeNearby extends StatefulWidget {
  const _HomeNearby({
    required this.controller,
    required this.place,
    required this.onOpenMap,
    super.key,
  });

  final AppController controller;
  final _HomePlace? place;
  final VoidCallback onOpenMap;

  @override
  State<_HomeNearby> createState() => _HomeNearbyState();
}

class _HomeNearbyState extends State<_HomeNearby> {
  static const _tabs = ['all', 'DOCTOR', 'AI_TECHNICIAN', 'HEALTH_WORKER'];
  String kind = 'all';
  List<Map<String, dynamic>>? items;
  bool failed = false;
  int request = 0;

  AppLanguage get language => widget.controller.language;
  bool get bengali => language != AppLanguage.english;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _HomeNearby oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place?.latitude != widget.place?.latitude ||
        oldWidget.place?.longitude != widget.place?.longitude) {
      _load();
    }
  }

  String _tabLabel(String key) => switch (key) {
    'DOCTOR' => copy('ডাক্তার', 'Doctor'),
    'AI_TECHNICIAN' => copy('প্রজনন কর্মী', 'AI technician'),
    'HEALTH_WORKER' => copy('স্বাস্থ্যকর্মী', 'Health worker'),
    _ => copy('সব', 'All'),
  };

  String _kindLabel(String value) => switch (value) {
    'AI_TECHNICIAN' => copy('প্রজনন কর্মী', 'AI technician'),
    'HEALTH_WORKER' => copy('স্বাস্থ্যকর্মী', 'Health worker'),
    _ => copy('ডাক্তার', 'Doctor'),
  };

  Future<void> _load() async {
    final place = widget.place;
    if (place == null || !place.hasPoint) {
      if (mounted) {
        setState(() {
          items = const [];
          failed = false;
        });
      }
      return;
    }
    final current = ++request;
    setState(() {
      items = null;
      failed = false;
    });
    final kinds = kind == 'all'
        ? const ['DOCTOR', 'AI_TECHNICIAN', 'HEALTH_WORKER']
        : [kind];
    try {
      final results = await Future.wait(
        kinds.map(
          (value) => widget.controller.authApi.nearbyProviders(
            lat: place.latitude!,
            lng: place.longitude!,
            kind: value,
          ),
        ),
      );
      final rows = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final data in results) {
        final list = data['items'];
        for (final raw
            in list is List ? list.whereType<Map>() : const <Map>[]) {
          final item = Map<String, dynamic>.from(raw);
          if (seen.add('${item['kind']}:${item['id']}')) rows.add(item);
          if (rows.length == 3) break;
        }
        if (rows.length == 3) break;
      }
      if (!mounted || current != request) return;
      setState(() => items = rows);
    } catch (_) {
      if (mounted && current == request) setState(() => failed = true);
    }
  }

  void _select(String value) {
    if (value == kind) return;
    setState(() => kind = value);
    _load();
  }

  double? _rating(Map<String, dynamic> item) {
    final raw = item['rating'] ?? item['ratingAvg'] ?? item['ratingAverage'];
    return raw is num ? raw.toDouble() : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = items;
    final hasPoint = widget.place?.hasPoint ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionTitle(
          copy('কাছাকাছি কারা আছেন', 'Who is nearby'),
          actionLabel: copy('ম্যাপে দেখুন', 'Open the map'),
          onAction: widget.onOpenMap,
        ),
        HomeMapPreview(
          semanticLabel: copy(
            'কাছাকাছি সেবাদাতার নকশা মানচিত্র',
            'A drawn map of nearby providers',
          ),
          pins: rows == null ? 0 : rows.length,
          onTap: widget.onOpenMap,
        ),
        if (!hasPoint)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              copy(
                'ঠিকানা যোগ করলে কাছের সেবাদাতাদের এখানে দেখতে পাবেন।',
                'Add your address and the providers near you appear here.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 14,
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final value = _tabs[index];
                return ChoiceChip(
                  label: Text(_tabLabel(value)),
                  selected: value == kind,
                  onSelected: (_) => _select(value),
                  showCheckmark: false,
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (failed)
            TextButton(
              onPressed: _load,
              child: Text(copy('আবার চেষ্টা করুন', 'Try again')),
            )
          else if (rows == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rows.isEmpty)
            Text(
              copy(
                'এই এলাকায় এখন কেউ নেই। ম্যাপে এলাকা বড় করে দেখুন।',
                'Nobody here right now. Widen the area on the map.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 14,
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SeenProvider(
                  api: widget.controller.authApi,
                  kind: row['kind']?.toString() ?? 'DOCTOR',
                  id: row['id']?.toString(),
                  child: _NearbyCard(
                    item: row,
                    kindLabel: _kindLabel(row['kind']?.toString() ?? 'DOCTOR'),
                    rating: _rating(row),
                    online: row['isOnline'] == true,
                    bengali: bengali,
                    onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NearbyProviderDetailsScreen(
                          api: widget.controller.authApi,
                          language: language,
                          kind: row['kind']?.toString() ?? 'DOCTOR',
                          providerId: row['id']?.toString() ?? '',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.item,
    required this.kindLabel,
    required this.rating,
    required this.online,
    required this.bengali,
    required this.onOpen,
  });

  final Map<String, dynamic> item;
  final String kindLabel;
  final double? rating;
  final bool online;
  final bool bengali;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = item['name']?.toString().trim() ?? '';
    final distance = item['distanceKm'];
    final distanceText = distance is num
        ? shopNumber(
            distance.toStringAsFixed(1),
            bengali: bengali,
            group: false,
          )
        : '—';
    final fee = item['feeService'] ?? item['feeOnline'] ?? item['feeVisit'];
    final statusText = online
        ? (bengali ? 'এখন আছেন' : 'Available now')
        : (bengali ? 'এখন নেই' : 'Offline');
    return HomeCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          HomeIconBox(
            icon: item['kind'] == 'AI_TECHNICIAN'
                ? Icons.science_outlined
                : item['kind'] == 'HEALTH_WORKER'
                ? Icons.medical_services_outlined
                : Icons.person_outline,
            background: const Color(0xFFDDEFE6),
            foreground: const Color(0xFF064E3B),
            size: 48,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name.isEmpty ? kindLabel : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                    if (rating != null && rating! > 0) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.star, size: 16, color: _gold),
                      const SizedBox(width: 3),
                      Text(
                        shopRating(rating!, bengali: bengali),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  [
                    bengali
                        ? '$kindLabel · $distanceText কিমি দূরে'
                        : '$kindLabel · $distanceText km away',
                    if (fee is num)
                      bengali
                          ? '৳ ${shopNumber(fee, bengali: bengali)}'
                          : '৳ ${shopNumber(fee, bengali: false)}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  statusText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: online ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onOpen,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(bengali ? 'দেখুন' : 'View'),
          ),
        ],
      ),
    );
  }
}

/// B11 - the pet owner's own animals, with their photos, straight from the registry, and the two
/// pet routes that already exist.
class _HomePets extends StatefulWidget {
  const _HomePets({
    required this.controller,
    required this.shop,
    required this.onAdd,
    required this.onDoctor,
    required this.onPetShop,
    super.key,
  });

  final AppController controller;
  final ShopSession? shop;
  final VoidCallback onAdd;
  final VoidCallback onDoctor;
  final VoidCallback onPetShop;

  @override
  State<_HomePets> createState() => _HomePetsState();
}

class _HomePetsState extends State<_HomePets> {
  static const _petSpecies = {
    'CAT',
    'DOG',
    'RABBIT',
    'PET_BIRD',
    'REPTILE',
    'OTHER_PET',
  };

  List<BookingAnimal>? pets;

  AppLanguage get language => widget.controller.language;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.controller.authApi.registryGet('/animals');
      final animals = BookingAnimal.parseList(data['animals'])
          .where(
            (animal) => _petSpecies.contains(animal.speciesCode.toUpperCase()),
          )
          .take(4)
          .toList();
      if (mounted) setState(() => pets = animals);
    } catch (_) {
      if (mounted) setState(() => pets = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final animals = pets;
    if (animals == null || animals.isEmpty) return const SizedBox.shrink();
    final width = (MediaQuery.sizeOf(context).width - 32 - 12) / 2;
    final cardWidth = width.clamp(120.0, 360.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionTitle(
          copy('আমার পোষা প্রাণী', 'My pets'),
          actionLabel: copy('যোগ করুন', 'Add'),
          onAction: widget.onAdd,
        ),
        for (var start = 0; start < animals.length; start += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = start; index < start + 2; index++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: index.isEven ? 6 : 0,
                        left: index.isOdd ? 6 : 0,
                      ),
                      child: index < animals.length
                          ? _PetCard(
                              controller: widget.controller,
                              animal: animals[index],
                              width: cardWidth,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
        HomeActionCard(
          icon: Icons.person_outline,
          iconBackground: const Color(0xFFDDEFE6),
          iconForeground: const Color(0xFF064E3B),
          title: copy('পোষা প্রাণীর ডাক্তার', 'Pet doctor'),
          subtitle: copy('প্রাণী অনুযায়ী সেবা', 'Care by species'),
          arrow: true,
          onTap: widget.onDoctor,
        ),
        const SizedBox(height: 10),
        HomeActionCard(
          icon: Icons.storefront_outlined,
          iconBackground: const Color(0xFFF5E9E0),
          iconForeground: const Color(0xFF6E3415),
          title: copy('পোষা প্রাণীর দোকান', 'Pet shop'),
          subtitle: copy('খাদ্য, ওষুধ, সরঞ্জাম', 'Food, medicine, tools'),
          arrow: true,
          onTap: widget.onPetShop,
        ),
      ],
    );
  }
}

class _PetCard extends StatelessWidget {
  const _PetCard({
    required this.controller,
    required this.animal,
    required this.width,
  });

  final AppController controller;
  final BookingAnimal animal;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final language = controller.language;
    final name = animal.hasName ? animal.name! : animal.speciesLabel(language);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookingAnimalPhoto(
              api: controller.authApi,
              animal: animal,
              size: width,
              height: 130,
              radius: 0,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    [
                      animal.speciesLabel(language),
                      if (animal.breedLabel(language) != null)
                        animal.breedLabel(language)!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      color: scheme.onSurfaceVariant,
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

/// B12 - the new user's "কী পালেন?": the eight shipped animal photos, and the choice kept on the
/// phone so the next visit opens on what the customer keeps.
class _HomeAnimalPicker extends StatefulWidget {
  const _HomeAnimalPicker({
    required this.controller,
    required this.onOpenShop,
    super.key,
  });

  final AppController controller;
  final VoidCallback onOpenShop;

  @override
  State<_HomeAnimalPicker> createState() => _HomeAnimalPickerState();
}

class _HomeAnimalPickerState extends State<_HomeAnimalPicker> {
  static const _key = 'home.animals.v1';
  final _chosen = <String>{};
  SharedPreferences? _preferences;

  AppLanguage get language => widget.controller.language;
  bool get bengali => language != AppLanguage.english;
  String copy(String bn, String en) => _authCopy(language, bn, en);

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_key) ?? '';
    if (!mounted) return;
    setState(() {
      _preferences = preferences;
      _chosen.addAll(raw.split(',').where((part) => part.isNotEmpty));
    });
  }

  Future<void> _next() async {
    if (_chosen.isEmpty) {
      widget.onOpenShop();
      return;
    }
    await _preferences?.setString(_key, _chosen.join(','));
    if (!mounted) return;
    widget.onOpenShop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final animals = ShopSession.fallbackAnimals;
    final scale = MediaQuery.devicePixelRatioOf(context);
    final cell = (MediaQuery.sizeOf(context).width * scale / 4).round().clamp(
      64,
      512,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionTitle(copy('কী পালেন?', 'What do you keep?')),
        Text(
          copy(
            'বেছে দিলে হোমে আপনার প্রাণীর সেবা ও পণ্য আগে দেখাব।',
            'Pick them and your animal’s care and products come first on your home.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        for (var start = 0; start < animals.length; start += 4)
          Padding(
            padding: EdgeInsets.only(top: start == 0 ? 0 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = start; index < start + 4; index++)
                  Expanded(
                    child: index < animals.length
                        ? _AnimalChoice(
                            animal: animals[index],
                            bengali: bengali,
                            cacheWidth: cell,
                            selected: _chosen.contains(animals[index].key),
                            onTap: () => setState(() {
                              final key = animals[index].key;
                              if (!_chosen.remove(key)) _chosen.add(key);
                            }),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _next,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _chosen.isEmpty
                  ? copy('পরে বাছব', 'Choose later')
                  : copy(
                      '${shopNumber(_chosen.length, bengali: bengali)}টি বেছেছি, এগিয়ে যান',
                      '${_chosen.length} chosen, continue',
                    ),
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AnimalChoice extends StatelessWidget {
  const _AnimalChoice({
    required this.animal,
    required this.bengali,
    required this.cacheWidth,
    required this.selected,
    required this.onTap,
  });

  final ShopAnimal animal;
  final bool bengali;
  final int cacheWidth;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: animal.name(bengali),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected ? scheme.primary : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    animal.asset,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    cacheWidth: cacheWidth,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.pets_outlined,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                animal.name(bengali),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? scheme.primary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
