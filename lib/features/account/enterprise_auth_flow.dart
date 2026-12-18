part of '../../main.dart';

String _asciiDigits(String value) {
  const bn = '০১২৩৪৫৬৭৮৯';
  return value.replaceAllMapped(
    RegExp('[০-৯]'),
    (m) => bn.indexOf(m[0]!).toString(),
  );
}

String? _identifierError(String value, AppLanguage language) {
  String tr(String bn, String en) => _authCopy(language, bn, en);
  final text = value.trim();
  if (text.isEmpty) {
    return tr('মোবাইল বা ইমেইল লিখুন।', 'Enter your mobile or email.');
  }
  if (text.contains('@')) {
    if (text.length > 200 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
      return tr('সঠিক ইমেইল লিখুন।', 'Enter a valid email.');
    }
  } else {
    final phone = _asciiDigits(text).replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^(?:\+?88)?01[3-9][0-9]{8}$').hasMatch(phone)) {
      return tr(
        'সঠিক বাংলাদেশি মোবাইল নম্বর লিখুন।',
        'Enter a valid Bangladesh mobile number.',
      );
    }
  }
  return null;
}

String _normalizeIdentifier(String value) => value.contains('@')
    ? value.trim().toLowerCase()
    : _asciiDigits(value.trim()).replaceAll(RegExp(r'[\s()-]'), '');

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.controller,
    this.initialRegister = false,
    super.key,
  });
  final AppController controller;
  final bool initialRegister;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final identifier = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  late bool register = widget.initialRegister;
  bool visible = false;
  bool confirmVisible = false;
  bool busy = false;
  bool submitted = false;
  String? error;
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      submitted = true;
      error = null;
    });
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    var registered = false;
    try {
      final id = _normalizeIdentifier(identifier.text);
      if (register) {
        await widget.controller.authApi.register(
          name.text.trim(),
          id.contains('@') ? null : id,
          password.text,
          email: id.contains('@') ? id : null,
        );
        registered = true;
      } else {
        await widget.controller.authApi.login(id, password.text);
      }
      final user = await widget.controller.authApi.me();
      await widget.controller.setUser(user);
      if (mounted) Navigator.pop(context, user);
    } catch (e) {
      if (mounted) {
        setState(() {
          if (registered) {
            register = false;
            submitted = false;
            password.clear();
            confirmation.clear();
            error = tr(
              'অ্যাকাউন্ট তৈরি হয়েছে। লগইন করে আবার প্রবেশ করুন।',
              'Your account was created. Please sign in to continue.',
            );
          } else if (e is ApiException && e.statusCode == 409) {
            error = tr(
              'এই মোবাইল বা ইমেইল দিয়ে অ্যাকাউন্ট আছে। লগইন করুন।',
              'An account already uses this contact. Sign in instead.',
            );
          } else if (e is ApiException && e.statusCode == 401) {
            error = tr(
              'মোবাইল বা ইমেইল এবং পাসওয়ার্ড মিলছে না।',
              'Your mobile or email and password do not match.',
            );
          } else if (e is ApiException && e.statusCode == 422) {
            error = tr(
              'নাম, মোবাইল বা ইমেইল এবং পাসওয়ার্ড যাচাই করুন।',
              'Check your name, mobile or email, and password.',
            );
          } else if (e is ApiException && e.statusCode == 429) {
            error = tr(
              'অনেকবার চেষ্টা হয়েছে। কিছুক্ষণ পরে আবার চেষ্টা করুন।',
              'Too many attempts. Please try again later.',
            );
          } else {
            error = tr(
              'সার্ভারের সঙ্গে অনুরোধ সম্পন্ন করা যায়নি। সংযোগ যাচাই করে আবার চেষ্টা করুন।',
              'Could not reach or complete the request with the server. Check your connection and try again.',
            );
          }
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void changeMode() {
    FocusScope.of(context).unfocus();
    setState(() {
      register = !register;
      error = null;
      submitted = false;
      visible = false;
      confirmVisible = false;
      password.clear();
      confirmation.clear();
      form.currentState?.reset();
    });
  }

  Future<void> recover() async {
    FocusScope.of(context).unfocus();
    final reset = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => PasswordRecoveryScreen(
          controller: widget.controller,
          initialIdentifier: identifier.text.trim(),
        ),
      ),
    );
    if (mounted && reset == true) {
      password.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'পাসওয়ার্ড পরিবর্তন হয়েছে। এখন লগইন করুন।',
              'Password updated. You can now sign in.',
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final field in [name, identifier, password, confirmation]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(title: Text(tr('অ্যাকাউন্ট', 'Account'))),
      body: _AccountFrame(
        children: [
          if (!keyboard) ...[
            const _AccountBanner(),
            const SizedBox(height: 24),
          ],
          Text(
            register
                ? tr('অ্যাকাউন্ট তৈরি করুন', 'Create an account')
                : tr('আবার স্বাগতম', 'Welcome back'),
            textAlign: TextAlign.start,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            register
                ? tr(
                    'মোবাইল অথবা ইমেইল দিয়ে নিবন্ধন করুন। এখন কোনো কোড লাগবে না।',
                    'Register with your mobile or email. No code is needed to get started.',
                  )
                : tr(
                    'মোবাইল বা ইমেইল এবং পাসওয়ার্ড দিয়ে লগইন করুন।',
                    'Sign in with your mobile or email and password.',
                  ),
            textAlign: TextAlign.start,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          AutofillGroup(
            child: Form(
              key: form,
              autovalidateMode: submitted
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (register) ...[
                    TextFormField(
                      controller: name,
                      enabled: !busy,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      decoration: InputDecoration(
                        labelText: tr('পূর্ণ নাম', 'Full name'),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? tr('নাম লিখুন।', 'Enter your name.')
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: identifier,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    decoration: InputDecoration(
                      labelText: tr('মোবাইল বা ইমেইল', 'Mobile or email'),
                    ),
                    validator: (v) => _identifierError(v ?? '', language),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    enabled: !busy,
                    maxLength: 200,
                    obscureText: !visible,
                    textInputAction: register
                        ? TextInputAction.next
                        : TextInputAction.done,
                    autofillHints: [
                      register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    onFieldSubmitted: register ? null : (_) => submit(),
                    decoration: InputDecoration(
                      counterText: '',
                      labelText: tr('পাসওয়ার্ড', 'Password'),
                      helperText: register
                          ? tr('অন্তত ৮ অক্ষর', 'At least 8 characters')
                          : null,
                      suffixIcon: IconButton(
                        tooltip: visible
                            ? tr('লুকান', 'Hide password')
                            : tr('দেখান', 'Show password'),
                        onPressed: () => setState(() => visible = !visible),
                        icon: Icon(
                          visible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => (v ?? '').length < (register ? 8 : 1)
                        ? (register
                              ? tr(
                                  'অন্তত ৮ অক্ষরের পাসওয়ার্ড দিন।',
                                  'Use at least 8 characters.',
                                )
                              : tr('পাসওয়ার্ড লিখুন।', 'Enter your password.'))
                        : null,
                  ),
                  if (register) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmation,
                      enabled: !busy,
                      maxLength: 200,
                      obscureText: !confirmVisible,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: tr(
                          'পাসওয়ার্ড আবার লিখুন',
                          'Confirm password',
                        ),
                        suffixIcon: IconButton(
                          tooltip: confirmVisible
                              ? tr('লুকান', 'Hide password')
                              : tr('দেখান', 'Show password'),
                          onPressed: () =>
                              setState(() => confirmVisible = !confirmVisible),
                          icon: Icon(
                            confirmVisible
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                      ),
                      validator: (v) => v != password.text
                          ? tr(
                              'পাসওয়ার্ড দুটি মিলছে না।',
                              'Passwords do not match.',
                            )
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!register)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: busy ? null : recover,
                child: Text(tr('পাসওয়ার্ড ভুলে গেছেন?', 'Forgot password?')),
              ),
            ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : submit,
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    register
                        ? tr('অ্যাকাউন্ট তৈরি', 'Create account')
                        : tr('লগইন', 'Sign in'),
                  ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : changeMode,
            child: Text(
              register
                  ? tr(
                      'আগে থেকেই অ্যাকাউন্ট আছে? লগইন',
                      'Already registered? Sign in',
                    )
                  : tr('নতুন অ্যাকাউন্ট তৈরি করুন', 'Create a new account'),
            ),
          ),
          if (!register) ...[
            const SizedBox(height: 12),
            Divider(color: scheme.outlineVariant),
            const SizedBox(height: 8),
            Text(
              tr(
                'সোশ্যাল লগইন এখনো চালু নেই',
                'Social sign-in is not available yet',
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton(onPressed: null, child: Text('Google')),
                OutlinedButton(onPressed: null, child: Text('Facebook')),
                OutlinedButton(onPressed: null, child: Text('Apple')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    required this.controller,
    this.initialIdentifier = '',
    super.key,
  });
  final AppController controller;
  final String initialIdentifier;
  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final form = GlobalKey<FormState>();
  late final identifier = TextEditingController(text: widget.initialIdentifier);
  final code = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool sent = false;
  bool busy = false;
  bool submitted = false;
  bool visible = false;
  bool confirmVisible = false;
  String? error;
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);

  Future<void> sendCode() async {
    if (busy || _identifierError(identifier.text, language) != null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final id = _normalizeIdentifier(identifier.text);
      await widget.controller.authApi.requestPasswordReset(
        id,
        email: id.contains('@'),
      );
      if (mounted) {
        FocusScope.of(context).unfocus();
        setState(() {
          sent = true;
          submitted = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException && e.statusCode == 429
              ? tr(
                  'কিছুক্ষণ পরে আবার কোড চাইতে পারবেন।',
                  'Please wait before requesting another code.',
                )
              : tr(
                  'কোড পাঠানো যায়নি। পরে আবার চেষ্টা করুন।',
                  'Could not request a code. Try again later.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      submitted = true;
      error = null;
    });
    if (!form.currentState!.validate()) return;
    if (!sent) {
      await sendCode();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      await widget.controller.authApi.resetPassword(
        _normalizeIdentifier(identifier.text),
        _asciiDigits(code.text.trim()),
        password.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException && e.statusCode == 400
              ? tr(
                  'কোড ভুল অথবা মেয়াদ শেষ। নতুন কোড চাইতে পারেন।',
                  'The code is invalid or expired. Request a new code.',
                )
              : tr(
                  'পাসওয়ার্ড পরিবর্তন করা যায়নি। তথ্য ও সংযোগ যাচাই করুন।',
                  'Could not reset your password. Check your details and connection.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    for (final field in [identifier, code, password, confirmation]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('পাসওয়ার্ড রিকভারি', 'Password recovery')),
      ),
      body: _AccountFrame(
        children: [
          Icon(
            sent ? Icons.lock_reset : Icons.key_outlined,
            size: 36,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            sent
                ? tr('নতুন পাসওয়ার্ড দিন', 'Set a new password')
                : tr('পাসওয়ার্ড ভুলে গেছেন?', 'Forgot your password?'),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            sent
                ? tr(
                    'অ্যাকাউন্টটি থাকলে পাঠানো কোডটি লিখুন। তারপর নতুন পাসওয়ার্ড নিশ্চিত করুন।',
                    'If the account exists, enter the code sent to it, then confirm your new password.',
                  )
                : tr(
                    'অ্যাকাউন্টের মোবাইল বা ইমেইল লিখুন। রিকভারি কোড পাঠানো হবে।',
                    'Enter your account mobile or email to request a recovery code.',
                  ),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          Form(
            key: form,
            autovalidateMode: submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!sent)
                  TextFormField(
                    controller: identifier,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: tr('মোবাইল বা ইমেইল', 'Mobile or email'),
                    ),
                    validator: (v) => _identifierError(v ?? '', language),
                  )
                else ...[
                  TextFormField(
                    controller: code,
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: tr('৬ অক্ষরের কোড', '6-digit code'),
                    ),
                    validator: (v) =>
                        RegExp(r'^[0-9]{6}$')
                            .hasMatch(_asciiDigits((v ?? '').trim()))
                        ? null
                        : tr('৬ সংখ্যার কোড লিখুন।', 'Enter the 6-digit code.'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    enabled: !busy,
                    obscureText: !visible,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: tr('নতুন পাসওয়ার্ড', 'New password'),
                      helperText: tr(
                        'অন্তত ৮ অক্ষর, বর্ণ ও সংখ্যা রাখুন।',
                        'Use 8 or more characters, including a letter and a digit.',
                      ),
                      suffixIcon: IconButton(
                        tooltip: tr(
                          'পাসওয়ার্ড দেখান বা লুকান',
                          'Show or hide password',
                        ),
                        onPressed: () => setState(() => visible = !visible),
                        icon: Icon(
                          visible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (v) =>
                        v != null &&
                            v.length >= 8 &&
                            RegExp(r'[A-Za-zঀ-৿]').hasMatch(v) &&
                            RegExp(r'[0-9]').hasMatch(v)
                        ? null
                        : tr(
                            'বর্ণ ও সংখ্যাসহ অন্তত ৮ অক্ষর দিন।',
                            'Use at least 8 characters with a letter and a digit.',
                          ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmation,
                    enabled: !busy,
                    obscureText: !confirmVisible,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: tr(
                        'পাসওয়ার্ড আবার লিখুন',
                        'Confirm password',
                      ),
                      suffixIcon: IconButton(
                        tooltip: tr(
                          'পাসওয়ার্ড দেখান বা লুকান',
                          'Show or hide password',
                        ),
                        onPressed: () =>
                            setState(() => confirmVisible = !confirmVisible),
                        icon: Icon(
                          confirmVisible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => v == password.text
                        ? null
                        : tr(
                            'পাসওয়ার্ড দুটি মিলছে না।',
                            'Passwords do not match.',
                          ),
                  ),
                ],
              ],
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : submit,
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    sent
                        ? tr('পাসওয়ার্ড পরিবর্তন', 'Reset password')
                        : tr('কোড পাঠান', 'Send code'),
                  ),
          ),
          if (sent) ...[
            TextButton(
              onPressed: busy ? null : sendCode,
              child: Text(tr('আবার কোড চান', 'Resend code')),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      sent = false;
                      submitted = false;
                      error = null;
                      code.clear();
                      password.clear();
                      confirmation.clear();
                    }),
              child: Text(
                tr('মোবাইল বা ইমেইল পরিবর্তন', 'Change mobile or email'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
