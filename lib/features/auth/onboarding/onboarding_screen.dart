import 'dart:async';
import 'dart:io' as io;

import 'package:material_ui/material_ui.dart';

import '../auth_api.dart';
import '../../pd_ui/pd_ui.dart';
import 'onboarding_strings.dart';
import 'onboarding_workflow.dart';

/// Duration after which the loading skeleton switches to a "slow" notice.
const _slowLoadThreshold = Duration(seconds: 4);

/// Duration after which a running save shows a "still saving" notice.
const _slowSaveThreshold = Duration(seconds: 5);

/// How long the "Saved" confirmation stays visible.
const _savedFlashDuration = Duration(milliseconds: 1400);

/// True when [error] looks like a missing network, rather than a server error.
bool isOfflineError(Object error) {
  if (error is io.SocketException) return true;
  if (error is ApiException) {
    final message = error.message.toLowerCase();
    return message.contains('internet') ||
        message.contains('connection') ||
        message.contains('offline') ||
        message.contains('network');
  }
  return false;
}

/// The full onboarding flow: one question per screen, with loading skeleton,
/// empty, error-with-retry, offline, slow, saving, saved and completion states.
/// In dark mode every surface uses Material 3 semantic roles from the app theme.
class DynamicOnboardingPage extends StatefulWidget {
  const DynamicOnboardingPage({
    super.key,
    required this.api,
    required this.bengali,
    required this.onFinished,
    this.onLater,
  });

  final AuthApi api;
  final bool bengali;

  /// Called when the person taps "later" on a question (not when loading
  /// failed), so the caller can remember not to ask again straight away.
  final VoidCallback? onLater;

  /// Called after the workflow is completed or the person chooses "later".
  /// Saved answers are kept either way.
  final void Function(String? context, {required bool completed}) onFinished;

  @override
  State<DynamicOnboardingPage> createState() => _DynamicOnboardingPageState();
}

class _DynamicOnboardingPageState extends State<DynamicOnboardingPage> {
  List<OnboardingStepDef> steps = const [];
  final Map<String, Object?> answers = {};
  int index = 0;

  bool loading = true;
  bool slowLoad = false;
  bool loadFailed = false;
  bool offlineLoad = false;
  bool saving = false;
  bool slowSave = false;
  bool savedFlash = false;
  bool completed = false;
  String? saveError;
  Timer? _slowLoadTimer;
  Timer? _slowSaveTimer;
  Timer? _savedFlashTimer;

  bool get bn => widget.bengali;

  List<OnboardingStepDef> get visible =>
      steps.where((s) => s.appliesTo(answers)).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slowLoadTimer?.cancel();
    _slowSaveTimer?.cancel();
    _savedFlashTimer?.cancel();
    super.dispose();
  }

  /// ── workflow loading ────────────────────────────────────────────────

  void _readAnswers(Object? progress) {
    answers.clear();
    final list = progress is Map && progress['answers'] is List
        ? progress['answers'] as List
        : const [];
    for (final item in list.whereType<Map>()) {
      final value = item['value'];
      answers[item['stepId'] as String] = value is List
          ? List<String>.from(value.whereType<String>())
          : value;
    }
  }

  Future<void> _load() async {
    _slowLoadTimer?.cancel();
    setState(() {
      loading = true;
      loadFailed = false;
      offlineLoad = false;
      slowLoad = false;
      saveError = null;
    });
    _slowLoadTimer = Timer(_slowLoadThreshold, () {
      if (mounted && loading) setState(() => slowLoad = true);
    });
    try {
      final data = unwrapOnboardingData(
        await widget.api.onboarding('GET', '/$customerWorkflowKey'),
      );
      final definition = data['definition'];
      final defs =
          (definition is Map ? definition['steps'] as List? : null) ?? const [];
      steps = defs
          .whereType<Map>()
          .map((s) => OnboardingStepDef.fromJson(Map<String, dynamic>.from(s)))
          .toList();
      _readAnswers(data['progress']);
      // Resume at the first required step that has no answer yet.
      final shown = visible;
      final next = shown.indexWhere((s) => s.required && answers[s.id] == null);
      index = next < 0 ? 0 : next;
      _slowLoadTimer?.cancel();
      if (mounted) setState(() => loading = false);
    } catch (error) {
      _slowLoadTimer?.cancel();
      if (mounted) {
        setState(() {
          loading = false;
          loadFailed = true;
          offlineLoad = isOfflineError(error);
        });
      }
    }
  }

  bool _hasAnswer(OnboardingStepDef step) {
    final value = answers[step.id];
    if (value == null) return false;
    return value is List ? value.isNotEmpty : true;
  }

  void _choose(OnboardingStepDef step, String option) {
    setState(() {
      saveError = null;
      if (step.type == 'multi_choice') {
        final current = List<String>.from(
          (answers[step.id] as List?) ?? const [],
        );
        if (current.contains(option)) {
          current.remove(option);
        } else {
          current.add(option);
        }
        answers[step.id] = current;
      } else {
        answers[step.id] = option;
      }
    });
  }

  void _flashSaved() {
    _savedFlashTimer?.cancel();
    setState(() => savedFlash = true);
    _savedFlashTimer = Timer(_savedFlashDuration, () {
      if (mounted) setState(() => savedFlash = false);
    });
  }

  /// ── step navigation ─────────────────────────────────────────────────

  void _back() {
    if (index > 0) {
      setState(() {
        index -= 1;
        saveError = null;
        savedFlash = false;
      });
    }
  }

  void _later() => widget.onFinished(null, completed: false);

  void _laterFromQuestion() {
    widget.onLater?.call();
    _later();
  }

  Future<void> _continue() async {
    final shown = visible;
    if (index >= shown.length) return;
    final step = shown[index];
    _slowSaveTimer?.cancel();
    setState(() {
      saving = true;
      saveError = null;
      slowSave = false;
    });
    _slowSaveTimer = Timer(_slowSaveThreshold, () {
      if (mounted && saving) setState(() => slowSave = true);
    });
    try {
      if (_hasAnswer(step)) {
        final saved = unwrapOnboardingData(
          await widget.api.onboarding(
            'PUT',
            '/$customerWorkflowKey/answers/${step.id}',
            {'value': answers[step.id]},
          ),
        );
        _readAnswers(saved); // trust the server's copy: it drops stale answers
        _flashSaved();
      } else if (step.required) {
        throw const ApiException('required');
      }
      final after = visible;
      _slowSaveTimer?.cancel();
      if (index + 1 < after.length) {
        if (mounted) {
          setState(() {
            index += 1;
            saving = false;
          });
        }
        return;
      }
      await widget.api.onboarding('POST', '/$customerWorkflowKey/complete');
      _slowSaveTimer?.cancel();
      if (mounted) {
        setState(() {
          saving = false;
          completed = true;
        });
      }
    } catch (_) {
      _slowSaveTimer?.cancel();
      if (mounted) {
        setState(() {
          saving = false;
          slowSave = false;
          saveError = bn
              ? OnboardingStrings.saveErrorMessageBn
              : OnboardingStrings.saveErrorMessageEn;
        });
      }
    }
  }

  /// ── rendering ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (completed) return _CompletionScreen(bengali: bn, onDone: _finishDone);
    if (loading) return _buildLoading(context);
    if (loadFailed) return _buildLoadError(context);
    final shown = visible;
    if (shown.isEmpty) return _buildEmpty(context);
    final safeIndex = index.clamp(0, shown.length - 1).toInt();
    final step = shown[safeIndex];
    final isLast = safeIndex == shown.length - 1;
    final canContinue = !step.required || _hasAnswer(step);
    return _buildQuestion(
      context,
      step,
      safeIndex,
      shown.length,
      isLast,
      canContinue,
    );
  }

  void _finishDone() {
    final chosen = answers['context'];
    widget.onFinished(chosen is String ? chosen : null, completed: true);
  }

  Widget _buildLoading(BuildContext context) {
    return _OnboardingShell(
      bengali: bn,
      title: obStr(OnboardingStrings.titleBn, OnboardingStrings.titleEn, bn),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          if (slowLoad)
            PdBanner(
              message: obStr(
                OnboardingStrings.slowBn,
                OnboardingStrings.slowEn,
                bn,
              ),
              tone: PdTone.info,
            ),
          if (slowLoad) const SizedBox(height: 12),
          const PdLoading(label: null),
        ],
      ),
    );
  }

  Widget _buildLoadError(BuildContext context) {
    final offline = offlineLoad;
    final title = offline
        ? obStr(
            OnboardingStrings.offlineTitleBn,
            OnboardingStrings.offlineTitleEn,
            bn,
          )
        : obStr(
            OnboardingStrings.loadErrorTitleBn,
            OnboardingStrings.loadErrorTitleEn,
            bn,
          );
    final message = offline
        ? obStr(
            OnboardingStrings.offlineMessageBn,
            OnboardingStrings.offlineMessageEn,
            bn,
          )
        : obStr(
            OnboardingStrings.loadErrorMessageBn,
            OnboardingStrings.loadErrorMessageEn,
            bn,
          );
    return _OnboardingShell(
      bengali: bn,
      title: obStr(OnboardingStrings.titleBn, OnboardingStrings.titleEn, bn),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Semantics(
            liveRegion: true,
            child: _InlineError(
              icon: offline
                  ? Icons.wifi_off_rounded
                  : Icons.error_outline_rounded,
              title: title,
              message: message,
              retryLabel: obStr(
                OnboardingStrings.retryBn,
                OnboardingStrings.retryEn,
                bn,
              ),
              onRetry: _load,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _later,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
              minimumSize: const Size(48, 48),
            ),
            child: Text(
              obStr(OnboardingStrings.laterBn, OnboardingStrings.laterEn, bn),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return _OnboardingShell(
      bengali: bn,
      title: obStr(OnboardingStrings.titleBn, OnboardingStrings.titleEn, bn),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Semantics(
            liveRegion: true,
            child: _InlineEmpty(
              title: obStr(
                OnboardingStrings.emptyTitleBn,
                OnboardingStrings.emptyTitleEn,
                bn,
              ),
              message: obStr(
                OnboardingStrings.emptyBodyBn,
                OnboardingStrings.emptyBodyEn,
                bn,
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _later,
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
              side: BorderSide(color: Theme.of(context).colorScheme.outline),
              minimumSize: const Size(48, 52),
            ),
            child: Text(
              obStr(OnboardingStrings.laterBn, OnboardingStrings.laterEn, bn),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestion(
    BuildContext context,
    OnboardingStepDef step,
    int safeIndex,
    int total,
    bool isLast,
    bool canContinue,
  ) {
    final help = onboardingLabel(step.help, bn);
    final selected = answers[step.id];
    final stepLabel = obStr(
      OnboardingStrings.stepOfBn
          .replaceAll('@current', '${safeIndex + 1}')
          .replaceAll('@total', '$total'),
      OnboardingStrings.stepOfEn
          .replaceAll('@current', '${safeIndex + 1}')
          .replaceAll('@total', '$total'),
      bn,
    );
    final progressSemantics = obStr(
      OnboardingStrings.progressSemanticsBn
          .replaceAll('@current', '${safeIndex + 1}')
          .replaceAll('@total', '$total'),
      OnboardingStrings.progressSemanticsEn
          .replaceAll('@current', '${safeIndex + 1}')
          .replaceAll('@total', '$total'),
      bn,
    );

    return _OnboardingShell(
      bengali: bn,
      title: obStr(OnboardingStrings.titleBn, OnboardingStrings.titleEn, bn),
      subtitle: bn ? bengaliDigits(stepLabel) : stepLabel,
      progress: total <= 1 ? 1 : (safeIndex + 1) / total,
      progressSemantics: progressSemantics,
      onBack: safeIndex > 0 ? _back : null,
      headerAction: _HeaderAction(
        label: obStr(OnboardingStrings.laterBn, OnboardingStrings.laterEn, bn),
        onPressed: saving ? null : _laterFromQuestion,
      ),
      footer: _QuestionFooter(
        bengali: bn,
        showPrevious: safeIndex > 0,
        canContinue: canContinue,
        saving: saving,
        slowSave: slowSave,
        savedFlash: savedFlash,
        isLast: isLast,
        onPrevious: _back,
        onContinue: _continue,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          FocusTraversalGroup(
            child: Semantics(
              header: true,
              child: Text(
                onboardingLabel(step.label, bn),
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (help.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              help,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (step.type == 'multi_choice') ...[
            const SizedBox(height: 8),
            Text(
              obStr(
                OnboardingStrings.multiChoiceHintBn,
                OnboardingStrings.multiChoiceHintEn,
                bn,
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 20),
          for (final option in step.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AdaptiveChoiceCard(
                label: onboardingLabel(step.optionLabels[option], bn).isEmpty
                    ? option
                    : onboardingLabel(step.optionLabels[option], bn),
                selected: step.type == 'multi_choice'
                    ? ((selected as List?)?.contains(option) ?? false)
                    : selected == option,
                enabled: !saving,
                onTap: () => _choose(step, option),
              ),
            ),
          if (saveError != null) ...[
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: _SaveErrorNotice(
                title: obStr(
                  OnboardingStrings.saveErrorTitleBn,
                  OnboardingStrings.saveErrorTitleEn,
                  bn,
                ),
                message: saveError!,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// ── adaptive page shell ───────────────────────────────────────────────

/// Light/dark aware page frame for onboarding: header with title and progress,
/// scrollable body, sticky footer. Uses Material 3 semantic roles exclusively.
class _OnboardingShell extends StatelessWidget {
  const _OnboardingShell({
    required this.bengali,
    required this.title,
    required this.body,
    this.subtitle,
    this.onBack,
    this.headerAction,
    this.footer,
    this.progress,
    this.progressSemantics,
  });

  final bool bengali;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? headerAction;
  final Widget? body;
  final Widget? footer;
  final double? progress;
  final String? progressSemantics;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AdaptiveHeader(
              title: title,
              subtitle: subtitle,
              onBack: onBack,
              action: headerAction,
            ),
            if (progress != null)
              Semantics(
                label: progressSemantics,
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: scheme.primary,
                ),
              ),
            Expanded(
              child: ColoredBox(
                color: scheme.surface,
                child: body ?? const SizedBox.shrink(),
              ),
            ),
            if (footer != null) ?footer,
          ],
        ),
      ),
    );
  }
}

class _AdaptiveHeader extends StatelessWidget {
  const _AdaptiveHeader({
    required this.title,
    this.subtitle,
    this.onBack,
    this.action,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              if (onBack != null)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    onPressed: onBack,
                    tooltip: 'পূর্ববর্তী',
                    icon: const Icon(Icons.arrow_back_rounded, size: 24),
                    color: scheme.onSurface,
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
              if (action != null) ?action,
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}

/// ── question footer ───────────────────────────────────────────────────

class _QuestionFooter extends StatelessWidget {
  const _QuestionFooter({
    required this.bengali,
    required this.showPrevious,
    required this.canContinue,
    required this.saving,
    required this.slowSave,
    required this.savedFlash,
    required this.isLast,
    required this.onPrevious,
    required this.onContinue,
  });

  final bool bengali;
  final bool showPrevious;
  final bool canContinue;
  final bool saving;
  final bool slowSave;
  final bool savedFlash;
  final bool isLast;
  final VoidCallback onPrevious;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (slowSave) ...[
                PdBanner(
                  message: obStr(
                    OnboardingStrings.saveSlowBn,
                    OnboardingStrings.saveSlowEn,
                    bengali,
                  ),
                  tone: PdTone.info,
                ),
                const SizedBox(height: 10),
              ],
              if (savedFlash) ...[
                Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        obStr(
                          OnboardingStrings.savedBn,
                          OnboardingStrings.savedEn,
                          bengali,
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  if (showPrevious) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: saving ? null : onPrevious,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 52),
                          foregroundColor: scheme.primary,
                          side: BorderSide(color: scheme.outline),
                        ),
                        child: Text(
                          obStr(
                            OnboardingStrings.previousBn,
                            OnboardingStrings.previousEn,
                            bengali,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: showPrevious ? 2 : 1,
                    child: FilledButton(
                      onPressed: canContinue && !saving ? onContinue : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 52),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              isLast
                                  ? obStr(
                                      OnboardingStrings.finishBn,
                                      OnboardingStrings.finishEn,
                                      bengali,
                                    )
                                  : obStr(
                                      OnboardingStrings.continueBn,
                                      OnboardingStrings.continueEn,
                                      bengali,
                                    ),
                              textAlign: TextAlign.center,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ── choice card (adaptive) ────────────────────────────────────────────

class _AdaptiveChoiceCard extends StatelessWidget {
  const _AdaptiveChoiceCard({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected
        ? scheme.primaryContainer
        : scheme.surfaceContainerLow;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final borderColor = selected ? scheme.primary : scheme.outlineVariant;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor, width: selected ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 24,
                      color: selected ? scheme.primary : scheme.outline,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ── inline states (adaptive) ──────────────────────────────────────────

class _InlineError extends StatelessWidget {
  const _InlineError({
    required this.icon,
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: scheme.onErrorContainer),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onErrorContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
            child: Text(retryLabel),
          ),
        ],
      ),
    );
  }
}

class _SaveErrorNotice extends StatelessWidget {
  const _SaveErrorNotice({required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onErrorContainer,
                  ),
                ),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onErrorContainer),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.inbox_rounded, size: 40, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// ── completion confirmation ───────────────────────────────────────────

class _CompletionScreen extends StatelessWidget {
  const _CompletionScreen({required this.bengali, required this.onDone});
  final bool bengali;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 40,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                obStr(
                  OnboardingStrings.doneTitleBn,
                  OnboardingStrings.doneTitleEn,
                  bengali,
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                obStr(
                  OnboardingStrings.doneBodyBn,
                  OnboardingStrings.doneBodyEn,
                  bengali,
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: onDone,
                style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
                child: Text(
                  obStr(
                    OnboardingStrings.doneActionBn,
                    OnboardingStrings.doneActionEn,
                    bengali,
                  ),
                ),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}
