part of '../../main.dart';

class _AccountFrame extends StatelessWidget {
  const _AccountFrame({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: _FormWidth(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: children,
      ),
    ),
  );
}

class _AccountBanner extends StatelessWidget {
  const _AccountBanner();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: AspectRatio(
      aspectRatio: 2.8,
      child: Image.asset(
        'assets/images/home/hero_farm_vet.png',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({required this.controller, super.key});
  final AppController controller;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool busy = false;
  String? error;
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);
  Future<void> openAuth() async {
    await Navigator.push<AuthUser>(
      context,
      MaterialPageRoute<AuthUser>(
        builder: (_) => AuthScreen(controller: widget.controller),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> editCredentials() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => CredentialEditScreen(controller: widget.controller),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> editProfile() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProfileDetailsScreen(controller: widget.controller),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> changePhoto() async {
    if (busy) return;
    try {
      final result = await const MethodChannel('pranidoctor/photo')
          .invokeMapMethod<String, dynamic>('pick');
      if (!mounted || result == null) return;
      setState(() {
        busy = true;
        error = null;
      });
      final user = await widget.controller.authApi.updateProfilePhoto(
        result['bytes'] as Uint8List,
        result['mime'] as String,
      );
      await widget.controller.setUser(user);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            'ছবি সংরক্ষণ করা যায়নি।',
            'Could not save the photo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(T.of(language, 'logout')),
        content: Text(
          tr('আপনি কি লগআউট করতে চান?', 'Sign out of this account?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(T.of(language, 'logout')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.controller.signOut();
    } catch (_) {
      error = tr('সেশন শেষ হয়েছে।', 'The local session has ended.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.user;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(T.of(language, 'profile'))),
      body: _AccountFrame(
        children: [
          _DashboardPanel(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.primaryContainer,
                  foregroundImage: user?.avatarUrl?.isNotEmpty == true
                      ? publicMediaImage(
                          Uri.parse(AppConfig.apiBaseUrl)
                              .resolve(user!.avatarUrl!)
                              .toString(),
                        )
                      : null,
                  onForegroundImageError: user?.avatarUrl?.isNotEmpty == true
                      ? (_, _) {}
                      : null,
                  child: Icon(
                    Icons.person_outline,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name.isNotEmpty == true
                            ? user!.name
                            : T.of(language, 'guest'),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user == null
                            ? tr(
                                'অ্যাকাউন্টে প্রবেশ করুন',
                                'Sign in to your account',
                              )
                            : tr('গ্রাহক অ্যাকাউন্ট', 'Customer account'),
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (user?.profileComplete != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          user!.profileComplete!
                              ? tr('প্রোফাইল সম্পূর্ণ', 'Profile complete')
                              : tr('প্রোফাইল অসম্পূর্ণ', 'Profile incomplete'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (user != null)
            TextButton.icon(
              onPressed: busy ? null : changePhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(tr('প্রোফাইল ছবি পরিবর্তন', 'Change profile photo')),
            ),
          const SizedBox(height: 24),
          if (user == null)
            FilledButton.icon(
              onPressed: openAuth,
              icon: const Icon(Icons.login),
              label: Text(T.of(language, 'login')),
            )
          else ...[
            Text(
              tr('ব্যক্তিগত তথ্য', 'Personal details'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _DashboardPanel(
              child: Column(
                children: [
                  if (user.phone.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.phone_outlined),
                      title: Text(user.phone),
                    ),
                  if (user.email?.isNotEmpty == true)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.email_outlined),
                      title: Text(user.email!),
                    ),
                  if (user.area?.isNotEmpty == true)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text(user.area!),
                    ),
                  if (user.address?['line1'] is String &&
                      (user.address!['line1'] as String).isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.home_outlined),
                      title: Text(user.address!['line1'] as String),
                      subtitle: user.address?['postalCode'] is String
                          ? Text(user.address!['postalCode'] as String)
                          : null,
                    ),
                  if (user.locale != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.language),
                      title: Text(user.locale == 'bn-BD' ? 'বাংলা' : 'English'),
                    ),
                  OutlinedButton.icon(
                    onPressed: editProfile,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(tr('প্রোফাইল সম্পাদনা', 'Edit profile')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              tr('অ্যাকাউন্ট নিরাপত্তা', 'Account security'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _DashboardPanel(
              child: Column(
                children: [
                  _DashboardAction(
                    icon: Icons.manage_accounts_outlined,
                    title: tr(
                      'মোবাইল বা ইমেইল পরিবর্তন',
                      'Change mobile or email',
                    ),
                    subtitle: tr(
                      'বর্তমান পাসওয়ার্ড প্রয়োজন',
                      'Current password required',
                    ),
                    onTap: editCredentials,
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : logout,
                    icon: const Icon(Icons.logout),
                    label: Text(T.of(language, 'logout')),
                  ),
                ],
              ),
            ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 24),
          _DashboardPanel(
            child: _DashboardAction(
              icon: Icons.settings_outlined,
              title: T.of(language, 'settings'),
              subtitle: tr(
                'ভাষা, থিম ও বিজ্ঞপ্তি',
                'Language, theme and notifications',
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: widget.controller),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileDetailsScreen extends StatefulWidget {
  const ProfileDetailsScreen({required this.controller, super.key});
  final AppController controller;
  @override
  State<ProfileDetailsScreen> createState() => _ProfileDetailsScreenState();
}

class _ProfileDetailsScreenState extends State<ProfileDetailsScreen> {
  late final name = TextEditingController(text: widget.controller.user?.name);
  late final area = TextEditingController(text: widget.controller.user?.area);
  late final address = TextEditingController(
    text: widget.controller.user?.address?['line1'] as String?,
  );
  late final postalCode = TextEditingController(
    text: widget.controller.user?.address?['postalCode'] as String?,
  );
  late String locale = widget.controller.user?.locale == 'en-US'
      ? 'en-US'
      : 'bn-BD';
  bool busy = false;
  String? error;
  String tr(String bn, String en) =>
      _authCopy(widget.controller.language, bn, en);
  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      setState(() => error = tr('নাম লিখুন।', 'Enter your name.'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final user = await widget.controller.authApi.updateProfile({
        'name': name.text.trim(),
        'locale': locale,
        if (area.text.trim().isNotEmpty) 'area': area.text.trim(),
        'fullAddress': {
          'line1': address.text.trim(),
          'postalCode': postalCode.text.trim(),
        },
      });
      await widget.controller.setUser(user);
      await widget.controller.setLanguage(
        locale == 'en-US' ? AppLanguage.english : AppLanguage.bengali,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            'সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
            'Could not save. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    area.dispose();
    address.dispose();
    postalCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('প্রোফাইল সম্পাদনা', 'Edit profile'))),
    body: _AccountFrame(
      children: [
        Text(
          tr('ব্যক্তিগত তথ্য', 'Personal details'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: name,
          decoration: InputDecoration(labelText: tr('নাম', 'Name')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: area,
          decoration: InputDecoration(labelText: tr('এলাকা', 'Area')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: address,
          maxLength: 500,
          decoration: InputDecoration(
            counterText: '',
            labelText: tr('বাড়ি ও রাস্তার ঠিকানা', 'Street address'),
          ),
        ),
        TextField(
          controller: postalCode,
          maxLength: 20,
          decoration: InputDecoration(
            counterText: '',
            labelText: tr('পোস্টকোড', 'Postal code'),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: locale,
          decoration: InputDecoration(labelText: tr('ভাষা', 'Language')),
          items: const [
            DropdownMenuItem(value: 'bn-BD', child: Text('বাংলা')),
            DropdownMenuItem(value: 'en-US', child: Text('English')),
          ],
          onChanged: busy
              ? null
              : (value) => setState(() => locale = value ?? locale),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(tr('সংরক্ষণ করুন', 'Save')),
        ),
      ],
    ),
  );
}
