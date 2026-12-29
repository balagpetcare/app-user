part of '../../main.dart';

/// Screen 1 — the booking form, shared by the instant and scheduled paths.
/// The state lives in [_DoctorBookingScreenState]; this is the layout.
class BookingScreenView extends StatelessWidget {
  const BookingScreenView({
    required this.api,
    required this.language,
    required this.instant,
    required this.title,
    required this.subtitle,
    required this.doctorName,
    required this.doctorDetail,
    required this.fee,
    required this.animal,
    required this.onChangeAnimal,
    required this.problem,
    required this.problemRequired,
    required this.problemOk,
    required this.balance,
    required this.onTopUp,
    required this.busy,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.actionLabel,
    required this.onAction,
    required this.onBack,
    this.error,
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final bool instant;
  final String title;
  final String? subtitle;
  final String? doctorName;

  /// `জরুরি অনলাইন পরামর্শ`, or the chosen service's title.
  final String doctorDetail;
  final String? fee;
  final BookingAnimal? animal;
  final VoidCallback onChangeAnimal;
  final TextEditingController problem;

  /// The scheduled path's server contract needs at least three characters.
  final bool problemRequired;
  final bool problemOk;
  final num? balance;
  final VoidCallback onTopUp;
  final bool busy;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final String actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onBack;
  final String? error;

  bool get english => language == AppLanguage.english;
  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: BookingHeader(
        language: language,
        title: title,
        subtitle: subtitle,
        onBack: onBack,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Padding(
                padding: BookingMetrics.pagePadding,
                child: _DashboardError(language: language, onRetry: onRetry),
              ),
            )
          : ListView(
              padding: BookingMetrics.pagePadding,
              children: [
                BookingDoctorCard(
                  language: language,
                  doctorName: doctorName,
                  detail: doctorDetail,
                  fee: fee,
                  notice: instant
                      ? BookingNotice(
                          text: t(
                            'ডাক্তার গ্রহণ করার জন্য সর্বোচ্চ ১০ মিনিট সময় পাবেন',
                            'The doctor has up to 10 minutes to accept',
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: TelemedTokens.spaceLG),
                BookingSectionTitle(t('কোন প্রাণীর জন্য?', 'Which animal?')),
                BookingSelectedAnimalCard(
                  api: api,
                  language: language,
                  animal: animal,
                  onChange: onChangeAnimal,
                ),
                const SizedBox(height: TelemedTokens.spaceLG),
                _ProblemSection(
                  language: language,
                  controller: problem,
                  required: problemRequired,
                  ok: problemOk,
                ),
                if (instant) ...[
                  const SizedBox(height: TelemedTokens.spaceLG),
                  BookingWalletCard(
                    language: language,
                    balance: balance,
                    onTopUp: busy ? null : onTopUp,
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: TelemedTokens.spaceLG),
                  Text(
                    error!,
                    style: BookingType.body(context)
                        .copyWith(color: scheme.error),
                  ),
                ],
                const SizedBox(height: TelemedTokens.spaceLG),
              ],
            ),
      bottomNavigationBar: BookingFooter(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (instant && balance != null) ...[
              _BalanceRow(language: language, balance: balance!, fee: fee),
              const SizedBox(height: TelemedTokens.spaceSM),
            ],
            BookingPrimaryAction(
              label: busy ? t('অপেক্ষা করুন…', 'Please wait…') : actionLabel,
              onPressed: busy ? null : onAction,
            ),
          ],
        ),
      ),
    );
  }
}

/// Label, the 96-point field and — on the scheduled path — the three-character
/// hint the server enforces.
class _ProblemSection extends StatelessWidget {
  const _ProblemSection({
    required this.language,
    required this.controller,
    required this.required,
    required this.ok,
  });

  final AppLanguage language;
  final TextEditingController controller;
  final bool required;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = _authCopy(language, 'সমস্যার বিবরণ', 'Problem description');
    final tag = _authCopy(
      language,
      required ? '(আবশ্যক)' : '(ঐচ্ছিক)',
      required ? '(required)' : '(optional)',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label, style: BookingType.sectionTitle(context)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BookingType.meta(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: TelemedTokens.spaceSM),
        BookingProblemField(
          controller: controller,
          english: language == AppLanguage.english,
          hint: _authCopy(
            language,
            'কী সমস্যা দেখছেন? সংক্ষেপে লিখুন…',
            'What are you seeing? A short note…',
          ),
          counterStyle: BookingType.tiny(context).copyWith(
            fontSize: 12,
            // The counter only turns red once the operator has typed something
            // too short; an untouched field stays neutral so the form does not
            // open under a red wall on the scheduled path.
            color: required && !ok && controller.text.trim().isNotEmpty
                ? scheme.error
                : scheme.onSurfaceVariant,
          ),
          errorText: required && !ok && controller.text.trim().isNotEmpty
              ? _authCopy(
                  language,
                  'কমপক্ষে ৩ অক্ষর লিখুন।',
                  'Write at least 3 characters.',
                )
              : null,
          maxLength: 300,
        ),
      ],
    );
  }
}

/// `ফি কাটার পর ব্যালেন্স ৳৫০০`
class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    required this.language,
    required this.balance,
    required this.fee,
  });

  final AppLanguage language;
  final num balance;
  final String? fee;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final amount = num.tryParse((fee ?? '').trim());
    final after = amount == null ? null : balance - amount;
    final english = language == AppLanguage.english;
    return Row(
      children: [
        Expanded(
          child: Text(
            _authCopy(
              language,
              'ফি কাটার পর ব্যালেন্স',
              'Balance after the fee',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookingType.meta(context)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        Text(
          after == null ? '—' : '৳${bookingMoney(after, english)}',
          style: BookingType.option(context)
              .copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
