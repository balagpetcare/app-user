import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:telemed_mobile/telemed_mobile.dart';

import '../auth/auth_api.dart';
import '../pd_ui/pd_ui.dart';
import 'free_zone_api.dart';

export 'free_zone_api.dart';

/// Free Zone — direct free treatment by doctors who have opened their Free Zone.
///
/// Screens: the list of live doctors, joining a doctor's queue with an intake, the customer's place in
/// the queue / connected treatment / rating, and the credits page. Chat and calls run on the existing
/// telemedicine pages (the backend opens a fee-free consultation when the doctor connects).

String _fzText(bool english, String bn, String en) => english ? en : bn;

String _fzNum(bool english, Object n) => pdDigits('$n', bengali: !english);

String _fzMinutes(bool english, int minutes) {
  if (minutes < 60)
    return '${_fzNum(english, minutes)} ${_fzText(english, 'মিনিট', 'min')}';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  final hours = '${_fzNum(english, h)} ${_fzText(english, 'ঘণ্টা', 'h')}';
  return m == 0
      ? hours
      : '$hours ${_fzNum(english, m)} ${_fzText(english, 'মিনিট', 'min')}';
}

int _fzMinutesUntil(String? iso) {
  final at = iso == null ? null : DateTime.tryParse(iso);
  if (at == null) return 0;
  final diff = at.difference(DateTime.now()).inMinutes;
  return diff < 0 ? 0 : diff;
}

String _fzError(Object e, bool english) {
  if (e is ApiException && e.message.isNotEmpty) return e.message;
  return _fzText(
    english,
    'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
    'Check the connection and try again.',
  );
}

int _fzInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
FzJson _fzMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<FzJson> _fzList(Object? v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <FzJson>[];

/// The device photo picker the rest of the app uses.
Future<({Uint8List bytes, String mime})?> _fzPickPhoto() async {
  final result = await const MethodChannel('pranidoctor/photo')
      .invokeMapMethod<String, dynamic>('pick');
  if (result == null) return null;
  final bytes = result['bytes'];
  final mime = result['mime'];
  if (bytes is! Uint8List || mime is! String || bytes.isEmpty) return null;
  return (bytes: bytes, mime: mime);
}

class _FzAvatar extends StatelessWidget {
  const _FzAvatar({
    required this.api,
    required this.url,
    required this.name,
    this.size = 52,
  });
  final FreeZoneLiveApi api;
  final String? url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final src = api.absolute(url);
    final initial = Text(
      name.trim().isEmpty ? '?' : String.fromCharCode(name.trim().runes.first),
      style: TextStyle(
        fontSize: size * 0.38,
        fontWeight: FontWeight.w700,
        color: PdColors.primary,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Container(
        width: size,
        height: size,
        color: PdColors.light,
        alignment: Alignment.center,
        child: src.isEmpty
            ? initial
            : Image.network(
                src,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initial,
              ),
      ),
    );
  }
}

class _FzStat extends StatelessWidget {
  const _FzStat({required this.label, required this.value, this.icon});
  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: PdColors.softBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: PdColors.muted),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: PdColors.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: PdColors.ink,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- home card

/// Small entry card for the customer home: live doctors and credits.
class FreeZoneHomeCard extends StatefulWidget {
  const FreeZoneHomeCard({required this.api, required this.english, super.key});
  final AuthApi api;
  final bool english;

  @override
  State<FreeZoneHomeCard> createState() => _FreeZoneHomeCardState();
}

class _FreeZoneHomeCardState extends State<FreeZoneHomeCard> {
  late final FreeZoneLiveApi _api = FreeZoneLiveApi(widget.api);
  int? _live;
  int? _credits;
  bool _open = false;

  bool get en => widget.english;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([_api.doctors(), _api.me()]);
      if (!mounted) return;
      final me = results[1];
      setState(() {
        _live = _fzList(results[0]['items']).length;
        _credits = _fzInt(_fzMap(me['credits'])['available']);
        _open = _fzList(me['open']).isNotEmpty;
      });
    } catch (_) {
      if (mounted) setState(() => _live = _live ?? 0);
    }
  }

  @override
  Widget build(BuildContext context) => PdCard(
    onTap: () async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FreeZoneLivePage(api: widget.api, english: en),
        ),
      );
      _load();
    },
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: PdColors.light,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.volunteer_activism_rounded,
            color: PdColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _fzText(
                  en,
                  'ফ্রি জোন — ফ্রি চিকিৎসা',
                  'Free Zone — free treatment',
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _open
                    ? _fzText(
                        en,
                        'আপনার একটি চিকিৎসা চলছে — দেখুন',
                        'You have a treatment in progress',
                      )
                    : _live == null
                    ? _fzText(
                        en,
                        'লাইভ ডাক্তার দেখা হচ্ছে…',
                        'Checking live doctors…',
                      )
                    : _fzText(
                        en,
                        'এখন ${_fzNum(en, _live!)} জন ডাক্তার লাইভ • ক্রেডিট ${_fzNum(en, _credits ?? 0)}',
                        '${_live!} doctors live • ${_credits ?? 0} credits',
                      ),
                style: const TextStyle(fontSize: 12.5, color: PdColors.muted),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: PdColors.muted),
      ],
    ),
  );
}

// ---------------------------------------------------------------- live list

class FreeZoneLivePage extends StatefulWidget {
  const FreeZoneLivePage({required this.api, required this.english, super.key});
  final AuthApi api;
  final bool english;

  @override
  State<FreeZoneLivePage> createState() => _FreeZoneLivePageState();
}

class _FreeZoneLivePageState extends State<FreeZoneLivePage> {
  late final FreeZoneLiveApi _api = FreeZoneLiveApi(widget.api);
  List<FzJson>? _doctors;
  FzJson? _me;
  bool _enabled = true;
  Object? _error;
  Timer? _timer;

  bool get en => widget.english;
  String t(String bn, String e) => _fzText(en, bn, e);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(quiet: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      final results = await Future.wait([_api.doctors(), _api.me()]);
      if (!mounted) return;
      setState(() {
        _enabled = results[0]['enabled'] != false;
        _doctors = _fzList(results[0]['items']);
        _me = results[1];
        _error = null;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() => _error = e);
    }
  }

  Future<void> _openEntry(String entryId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FreeZoneEntryPage(api: widget.api, english: en, entryId: entryId),
      ),
    );
    _load();
  }

  Future<void> _openJoin(FzJson item) async {
    final entryId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => FreeZoneJoinPage(
          api: widget.api,
          english: en,
          sessionId: item['sessionId'].toString(),
          preview: item,
        ),
      ),
    );
    if (entryId != null && mounted) {
      await _openEntry(entryId);
    } else {
      _load();
    }
  }

  Future<void> _openCredits() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FreeZoneCreditsPage(api: widget.api, english: en),
      ),
    );
    _load();
  }

  Widget _creditCard() {
    final c = _fzMap(_me?['credits']);
    final available = _fzInt(c['available']);
    return PdCard(
      onTap: _openCredits,
      color: PdColors.light,
      border: PdColors.outlineBorder,
      child: Row(
        children: [
          const Icon(
            Icons.confirmation_number_outlined,
            color: PdColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(
                    'আপনার ফ্রি ক্রেডিট: ${_fzNum(en, available)}',
                    'Your free credits: $available',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: PdColors.primaryDark,
                  ),
                ),
                Text(
                  t(
                    'সপ্তাহে ${_fzNum(en, _fzInt(c['weeklyBase']))}টি • মাসে সর্বোচ্চ ${_fzNum(en, _fzInt(c['monthlyCap']))}টি • সক্রিয় থাকলে বোনাস',
                    '${_fzInt(c['weeklyBase'])} a week • up to ${_fzInt(c['monthlyCap'])} a month • bonus for activity',
                  ),
                  style: const TextStyle(fontSize: 12, color: PdColors.softInk),
                ),
              ],
            ),
          ),
          Text(
            t('বিস্তারিত', 'Details'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: PdColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _openBanner(FzJson entry) {
    final status = entry['status']?.toString();
    final doctor = _fzMap(entry['doctor']);
    final waiting = status == 'WAITING';
    return PdCard(
      onTap: () => _openEntry(entry['id'].toString()),
      color: waiting ? PdColors.warnBg : PdColors.infoBg,
      border: waiting ? const Color(0xFFF1D9A6) : const Color(0xFFC7D8EE),
      child: Row(
        children: [
          Icon(
            waiting
                ? Icons.hourglass_top_rounded
                : Icons.medical_services_outlined,
            color: waiting ? PdColors.warnInk : PdColors.infoInk,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              waiting
                  ? t(
                      'আপনি ${doctor['name']}-এর লাইনে ${_fzNum(en, _fzInt(entry['position']))} নম্বরে আছেন',
                      'You are #${_fzInt(entry['position'])} in ${doctor['name']}\u2019s queue',
                    )
                  : t(
                      '${doctor['name']}-এর সাথে আপনার চিকিৎসা চলছে',
                      'Your treatment with ${doctor['name']} is open',
                    ),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: waiting ? PdColors.warnInk : PdColors.infoInk,
              ),
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }

  Widget _doctorCard(FzJson item, bool blocked) {
    final d = _fzMap(item['doctor']);
    final rating = (d['ratingAvg'] is num)
        ? (d['ratingAvg'] as num).toDouble()
        : 0.0;
    final ratingCount = _fzInt(d['ratingCount']);
    final waiting = _fzInt(item['waiting']);
    final minutesLeft = _fzInt(item['minutesLeft']);
    final estimate = _fzInt(item['estimatedWaitMinutes']);
    return PdCard(
      onTap: blocked ? null : () => _openJoin(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _FzAvatar(
                api: _api,
                url: d['photoUrl']?.toString(),
                name: d['name']?.toString() ?? '',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d['name']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    if ((d['specialization'] ?? d['degree']) != null)
                      Text(
                        '${d['specialization'] ?? d['degree']}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: PdColors.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (ratingCount > 0)
                      Text(
                        '★ ${_fzNum(en, rating.toStringAsFixed(1))} (${_fzNum(en, ratingCount)})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: PdColors.warnInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              PdStatusChip(
                item['onCall'] == true
                    ? t('কলে আছেন', 'On a call')
                    : t('লাইভ', 'Live'),
                tone: item['onCall'] == true ? PdTone.warn : PdTone.ok,
                icon: Icons.circle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _FzStat(
                label: t('বাকি সময়', 'Time left'),
                value: _fzMinutes(en, minutesLeft),
                icon: Icons.timer_outlined,
              ),
              const SizedBox(width: 8),
              _FzStat(
                label: t('লাইনে', 'In queue'),
                value: t('${_fzNum(en, waiting)} জন', '$waiting'),
                icon: Icons.people_outline,
              ),
              const SizedBox(width: 8),
              _FzStat(
                label: t('আনুমানিক অপেক্ষা', 'Est. wait'),
                value: _fzMinutes(en, estimate),
                icon: Icons.hourglass_empty_rounded,
              ),
            ],
          ),
          const SizedBox(height: 12),
          PdButton(
            label: blocked
                ? t(
                    'আগের চিকিৎসা শেষ হলে যোগ দিতে পারবেন',
                    'Finish your open treatment first',
                  )
                : t('লাইনে যোগ দিন', 'Join the queue'),
            icon: Icons.login_rounded,
            onPressed: blocked ? null : () => _openJoin(item),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = _fzList(_me?['open']);
    final children = <Widget>[];
    if (_error != null && _doctors == null) {
      children.add(PdError(message: _fzError(_error!, en), onRetry: _load));
    } else if (_doctors == null) {
      children.add(
        PdLoading(
          label: t('লাইভ ডাক্তার খোঁজা হচ্ছে…', 'Finding live doctors…'),
        ),
      );
    } else if (!_enabled) {
      children.add(
        PdEmpty(
          title: t('ফ্রি জোন এখন বন্ধ', 'Free Zone is closed'),
          body: t('কিছুক্ষণ পরে আবার দেখুন।', 'Please check again later.'),
          icon: Icons.lock_clock,
        ),
      );
    } else {
      children.add(_creditCard());
      for (final e in open) {
        children
          ..add(const SizedBox(height: 10))
          ..add(_openBanner(e));
      }
      children
        ..add(const SizedBox(height: 18))
        ..add(PdSectionTitle(t('এখন লাইভ ডাক্তার', 'Doctors live now')));
      if (_doctors!.isEmpty) {
        children.add(
          PdEmpty(
            title: t(
              'এই মুহূর্তে কোনো ডাক্তার লাইভ নেই',
              'No doctor is live right now',
            ),
            body: t(
              'ডাক্তাররা ফ্রি জোন চালু করলেই এখানে দেখাবে। একটু পরে আবার দেখুন।',
              'Doctors appear here as soon as they open their Free Zone.',
            ),
            icon: Icons.medical_services_outlined,
            actionLabel: t('আবার দেখুন', 'Refresh'),
            onAction: _load,
          ),
        );
      } else {
        for (final item in _doctors!) {
          children
            ..add(_doctorCard(item, open.isNotEmpty))
            ..add(const SizedBox(height: 12));
        }
      }
      children
        ..add(const SizedBox(height: 6))
        ..add(
          PdBanner(
            tone: PdTone.info,
            icon: Icons.info_outline,
            message: t(
              'ফ্রি জোনে একবারে একজনের সাথে কল হয়, বাকিরা লাইনে থাকেন। জরুরি অবস্থায় নিকটস্থ ডাক্তার বা জরুরি সেবা নিন।',
              'The doctor takes one caller at a time; others wait in line. In an emergency, see a doctor in person.',
            ),
          ),
        );
    }
    return PdPage(
      title: t('ফ্রি জোন', 'Free Zone'),
      subtitle: t(
        'যোগ্য ডাক্তারদের কাছ থেকে ফ্রি চিকিৎসা',
        'Free treatment from verified doctors',
      ),
      actionsOnHeader: [
        IconButton(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: t('রিফ্রেশ', 'Refresh'),
        ),
      ],
      children: children,
    );
  }
}

// ---------------------------------------------------------------- join

class FreeZoneJoinPage extends StatefulWidget {
  const FreeZoneJoinPage({
    required this.api,
    required this.english,
    required this.sessionId,
    this.preview,
    super.key,
  });
  final AuthApi api;
  final bool english;
  final String sessionId;
  final FzJson? preview;

  @override
  State<FreeZoneJoinPage> createState() => _FreeZoneJoinPageState();
}

class _FreeZoneJoinPageState extends State<FreeZoneJoinPage> {
  late final FreeZoneLiveApi _api = FreeZoneLiveApi(widget.api);
  final _text = TextEditingController();
  final List<String> _photoIds = [];
  final List<Uint8List> _photoBytes = [];
  FzJson? _detail;
  Object? _error;
  bool _busy = false;
  bool _uploading = false;

  bool get en => widget.english;
  String t(String bn, String e) => _fzText(en, bn, e);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _api.doctor(widget.sessionId);
      if (mounted) setState(() => _detail = d);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _addPhoto() async {
    if (_photoIds.length >= 4 || _uploading) return;
    try {
      final picked = await _fzPickPhoto();
      if (picked == null) return;
      setState(() => _uploading = true);
      final id = await widget.api.uploadAnimalPhoto(picked.bytes, picked.mime);
      if (!mounted) return;
      setState(() {
        _photoIds.add(id);
        _photoBytes.add(picked.bytes);
      });
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_fzError(e, en))));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _join() async {
    if (_text.text.trim().isEmpty && _photoIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'সমস্যাটি সংক্ষেপে লিখুন বা ছবি দিন।',
              'Describe the problem or add a photo.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _api.join(
        sessionId: widget.sessionId,
        text: _text.text,
        photoIds: _photoIds,
      );
      if (!mounted) return;
      Navigator.of(context).pop(r['entryId']?.toString());
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_fzError(e, en))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _detail ?? widget.preview ?? <String, dynamic>{};
    final d = _fzMap(item['doctor']);
    final credits = _fzMap(_detail?['credits']);
    final available = _fzInt(credits['available']);
    final noCredit = _detail != null && available <= 0;
    final source = credits['nextSource']?.toString();
    return PdPage(
      title: t('ফ্রি জোনে যোগ দিন', 'Join the Free Zone'),
      actions: [
        PdButton(
          label: noCredit
              ? t('এখন কোনো ক্রেডিট নেই', 'No credit left')
              : t('লাইনে যোগ দিন', 'Join the queue'),
          icon: Icons.login_rounded,
          busy: _busy,
          onPressed: _busy || noCredit || _detail == null ? null : _join,
        ),
      ],
      children: [
        if (_error != null)
          PdError(message: _fzError(_error!, en), onRetry: _load),
        Row(
          children: [
            _FzAvatar(
              api: _api,
              url: d['photoUrl']?.toString(),
              name: d['name']?.toString() ?? '',
              size: 60,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  if ((d['specialization'] ?? d['degree']) != null)
                    Text(
                      '${d['specialization'] ?? d['degree']}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PdColors.muted,
                      ),
                    ),
                  Text(
                    t('✓ যাচাইকৃত ডাক্তার', '✓ Verified doctor'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: PdColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _FzStat(
              label: t('সেশন শেষ হবে', 'Ends in'),
              value: _fzMinutes(en, _fzInt(item['minutesLeft'])),
            ),
            const SizedBox(width: 8),
            _FzStat(
              label: t('এখন লাইনে', 'In queue'),
              value: t(
                '${_fzNum(en, _fzInt(item['waiting']))} জন',
                '${_fzInt(item['waiting'])}',
              ),
            ),
            const SizedBox(width: 8),
            _FzStat(
              label: t('যোগাযোগ', 'Contact'),
              value: t('কল + চ্যাট', 'Call + chat'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        PdSectionTitle(
          t('আপনার সমস্যা আগে থেকে জানান', 'Tell the doctor in advance'),
        ),
        Text(
          t(
            'কল শুরুর আগেই ডাক্তার এগুলো দেখে প্রস্তুত থাকবেন। লাইনে থাকা অবস্থাতেও আরও তথ্য যোগ করতে পারবেন।',
            'The doctor reads this before the call. You can add more while you wait.',
          ),
          style: const TextStyle(fontSize: 12.5, color: PdColors.muted),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _text,
          maxLines: 5,
          minLines: 3,
          maxLength: 1500,
          decoration: InputDecoration(
            labelText: t('সমস্যার বিবরণ', 'Describe the problem'),
            hintText: t(
              'যেমন: গরুর ৩ দিন ধরে জ্বর, খাওয়া কমে গেছে…',
              'e.g. the cow has had a fever for 3 days…',
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _photoBytes.length; i++)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _photoBytes[i],
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: InkWell(
                      onTap: () => setState(() {
                        _photoBytes.removeAt(i);
                        _photoIds.removeAt(i);
                      }),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(3),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (_photoBytes.length < 4)
              InkWell(
                onTap: _addPhoto,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    border: Border.all(color: PdColors.fieldBorder),
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.white,
                  ),
                  child: _uploading
                      ? const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.add_a_photo_outlined,
                              color: PdColors.muted,
                            ),
                            Text(
                              t('ছবি', 'Photo'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: PdColors.muted,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_detail != null)
          PdNotice(
            tone: noCredit ? PdTone.error : PdTone.warn,
            icon: Icons.confirmation_number_outlined,
            title: noCredit
                ? t('এখন কোনো ফ্রি ক্রেডিট নেই', 'No free credit now')
                : t('একটি ক্রেডিট ব্যবহার হবে', 'One credit will be used'),
            body: noCredit
                ? t(
                    'পরের সপ্তাহে নতুন ক্রেডিট পাবেন। কমিউনিটিতে সক্রিয় থাকলে বোনাস ক্রেডিটও পাওয়া যায়।',
                    'A new credit comes next week. Being active in the community earns bonus credits.',
                  )
                : t(
                    'যোগ দিলে আপনার ${source == 'BONUS' ? 'একটি বোনাস' : 'এই সপ্তাহের'} ক্রেডিট আটকে রাখা হবে। ডাক্তার চিকিৎসা সম্পন্ন করলে তা খরচ হবে; সার্ভিস না পেলে ফেরত পাবেন।',
                    'Joining holds ${source == 'BONUS' ? 'a bonus' : 'this week\u2019s'} credit. It is used when the doctor completes the treatment and returned if you are not served.',
                  ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- one entry

class FreeZoneEntryPage extends StatefulWidget {
  const FreeZoneEntryPage({
    required this.api,
    required this.english,
    required this.entryId,
    super.key,
  });
  final AuthApi api;
  final bool english;
  final String entryId;

  @override
  State<FreeZoneEntryPage> createState() => _FreeZoneEntryPageState();
}

class _FreeZoneEntryPageState extends State<FreeZoneEntryPage> {
  late final FreeZoneLiveApi _api = FreeZoneLiveApi(widget.api);
  FzJson? _entry;
  Object? _error;
  Timer? _timer;
  bool _busy = false;
  int _stars = 0;
  final _comment = TextEditingController();

  bool get en => widget.english;
  String t(String bn, String e) => _fzText(en, bn, e);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(quiet: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      final me = await _api.me();
      final all = [..._fzList(me['open']), ..._fzList(me['history'])];
      final found = all.where((e) => e['id'] == widget.entryId).toList();
      if (!mounted) return;
      setState(() {
        _entry = found.isEmpty
            ? <String, dynamic>{'status': 'UNKNOWN'}
            : found.first;
        _error = null;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() => _error = e);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_fzError(e, en))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openChat() async {
    final id = _entry?['consultationId']?.toString();
    if (id == null || id.isEmpty) return;
    await _run(
      () => openConsultationChat(
        context,
        request: widget.api.telemedRequest,
        download: widget.api.telemedDownload,
        english: en,
        consultationId: id,
      ),
    );
  }

  Future<void> _leave() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('লাইন থেকে বের হবেন?', 'Leave the queue?')),
        content: Text(
          t(
            'বের হলে আপনার ক্রেডিট ফেরত দেওয়া হবে।',
            'Your credit will be returned.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('না', 'No')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('বের হব', 'Leave')),
          ),
        ],
      ),
    );
    if (yes == true) await _run(() => _api.leave(widget.entryId));
  }

  Future<void> _addInfo() async {
    final ctl = TextEditingController(
      text: _entry?['intakeText']?.toString() ?? '',
    );
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewInsetsOf(c).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('সমস্যার বিবরণ হালনাগাদ করুন', 'Update the description'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              maxLines: 6,
              minLines: 3,
              maxLength: 1500,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            PdButton(
              label: t('সংরক্ষণ করুন', 'Save'),
              onPressed: () => Navigator.pop(c, ctl.text),
            ),
          ],
        ),
      ),
    );
    ctl.dispose();
    if (text != null)
      await _run(() => _api.updateIntake(widget.entryId, text: text));
  }

  Future<void> _rate() async {
    if (_stars < 1) return;
    await _run(() => _api.rate(widget.entryId, _stars, comment: _comment.text));
  }

  Widget _intake(FzJson e) {
    final photos = (e['intakePhotoUrls'] is List)
        ? (e['intakePhotoUrls'] as List).map((x) => x.toString()).toList()
        : <String>[];
    final text = e['intakeText']?.toString();
    return PdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('আপনার জমা দেওয়া তথ্য', 'What you sent'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (text != null && text.isNotEmpty)
            Text(
              text,
              style: const TextStyle(fontSize: 13, color: PdColors.softInk),
            ),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in photos)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      _api.absolute(p),
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const SizedBox(width: 64, height: 64),
                    ),
                  ),
              ],
            ),
          ],
          if (e['status'] == 'WAITING' || e['status'] == 'CONNECTED')
            TextButton.icon(
              onPressed: _busy ? null : _addInfo,
              icon: const Icon(Icons.edit_note_rounded),
              label: Text(t('তথ্য হালনাগাদ করুন', 'Update the details')),
            ),
        ],
      ),
    );
  }

  List<Widget> _body(FzJson e) {
    final status = e['status']?.toString() ?? 'UNKNOWN';
    final doctor = _fzMap(e['doctor']);
    final name = doctor['name']?.toString() ?? '';
    final head = Row(
      children: [
        _FzAvatar(api: _api, url: doctor['photoUrl']?.toString(), name: name),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: PdColors.ink,
            ),
          ),
        ),
      ],
    );
    switch (status) {
      case 'WAITING':
        final pos = _fzInt(e['position']);
        return [
          head,
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: PdColors.light,
                shape: BoxShape.circle,
                border: Border.all(color: PdColors.outlineBorder, width: 6),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    t('আপনার পজিশন', 'Your place'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: PdColors.softInk,
                    ),
                  ),
                  Text(
                    _fzNum(en, pos),
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      color: PdColors.primary,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            t(
              'আনুমানিক অপেক্ষা: প্রায় ${_fzMinutes(en, _fzInt(e['waitMinutes']))}',
              'Estimated wait: about ${_fzMinutes(en, _fzInt(e['waitMinutes']))}',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Text(
            t(
              'প্রথম এলে প্রথম সেবা • সেশন শেষ হবে ${_fzMinutes(en, _fzMinutesUntil(e['sessionEndsAt']?.toString()))} পরে',
              'First come, first served • session ends in ${_fzMinutes(en, _fzMinutesUntil(e['sessionEndsAt']?.toString()))}',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: PdColors.muted),
          ),
          const SizedBox(height: 14),
          _intake(e),
          const SizedBox(height: 12),
          PdBanner(
            tone: PdTone.warn,
            icon: Icons.notifications_active_outlined,
            message: t(
              'আপনার পালা এলে নোটিফিকেশন পাবেন। সেশনের সময় শেষ হওয়ার আগে ডাক না পেলে ক্রেডিট ফেরত যাবে।',
              'You will be notified when it is your turn. If the session ends first, your credit is returned.',
            ),
          ),
          const SizedBox(height: 16),
          PdButton(
            label: t('লাইন থেকে বের হয়ে যান', 'Leave the queue'),
            kind: PdButtonKind.outline,
            tint: PdColors.errorInk,
            onPressed: _busy ? null : _leave,
          ),
        ];
      case 'CONNECTED':
        final live = e['onCall'] == true && e['sessionActive'] == true;
        final left = _fzMinutesUntil(e['expiresAt']?.toString());
        return [
          head,
          const SizedBox(height: 16),
          PdNotice(
            tone: live ? PdTone.ok : PdTone.warn,
            icon: live ? Icons.videocam_outlined : Icons.schedule_rounded,
            title: live
                ? t(
                    'ডাক্তার আপনাকে কানেক্ট করেছেন',
                    'The doctor has connected you',
                  )
                : t('চিকিৎসা এখনো সম্পন্ন হয়নি', 'Treatment not finished yet'),
            body: live
                ? t(
                    'ডাক্তার যেকোনো মুহূর্তে ভিডিও কল দেবেন। চ্যাটে ছবি ও তথ্যও পাঠাতে পারেন।',
                    'The doctor will call any moment. You can also send photos and details in the chat.',
                  )
                : t(
                    'ডাক্তারকে শুধু টেক্সটে মেসেজ করতে পারবেন। ${_fzMinutes(en, left)}-এর মধ্যে সম্পন্ন না হলে ক্রেডিট ফেরত পাবেন।',
                    'You can message the doctor by text. If it is not completed within ${_fzMinutes(en, left)}, your credit is returned.',
                  ),
          ),
          const SizedBox(height: 14),
          PdButton(
            label: live
                ? t('চ্যাট খুলুন', 'Open the chat')
                : t('টেক্সটে যোগাযোগ করুন', 'Message by text'),
            icon: Icons.chat_bubble_outline,
            busy: _busy,
            onPressed: _busy ? null : _openChat,
          ),
          const SizedBox(height: 14),
          _intake(e),
        ];
      case 'COMPLETED':
        final rated = e['rating'];
        return [
          head,
          const SizedBox(height: 16),
          PdNotice(
            tone: PdTone.ok,
            icon: Icons.check_circle_outline,
            title: t('চিকিৎসা সম্পন্ন হয়েছে', 'Treatment completed'),
            body: t(
              'ডাক্তারের পরামর্শ ও প্রেসক্রিপশন চ্যাটে দেখা যাবে।',
              'The advice and prescription are in the chat.',
            ),
          ),
          const SizedBox(height: 10),
          if (e['consultationId'] != null)
            PdButton(
              label: t(
                'চ্যাট ও প্রেসক্রিপশন দেখুন',
                'View chat and prescription',
              ),
              kind: PdButtonKind.outline,
              icon: Icons.receipt_long_outlined,
              onPressed: _busy ? null : _openChat,
            ),
          const SizedBox(height: 18),
          if (rated is num)
            PdCard(
              child: Text(
                t(
                  'আপনি ${_fzNum(en, rated.toInt())} তারা রেটিং দিয়েছেন। ধন্যবাদ!',
                  'You rated ${rated.toInt()} stars. Thank you!',
                ),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          else
            PdCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('অভিজ্ঞতা কেমন ছিল?', 'How was it?'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          tooltip: '$i',
                          onPressed: () => setState(() => _stars = i),
                          icon: Icon(
                            i <= _stars
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 34,
                            color: const Color(0xFFE3A008),
                          ),
                        ),
                    ],
                  ),
                  TextField(
                    controller: _comment,
                    maxLength: 1000,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      hintText: t('মন্তব্য (ঐচ্ছিক)', 'Comment (optional)'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  PdButton(
                    label: t('রেটিং দিন', 'Submit rating'),
                    busy: _busy,
                    onPressed: _stars < 1 || _busy ? null : _rate,
                  ),
                ],
              ),
            ),
        ];
      default:
        final message = switch (status) {
          'CANCELLED' => t(
            'আপনি লাইন থেকে বের হয়েছেন। ক্রেডিট ফেরত দেওয়া হয়েছে।',
            'You left the queue. Your credit was returned.',
          ),
          'EXPIRED_UNSERVED' => t(
            'ডাক আসার আগেই সেশন শেষ হয়েছে। ক্রেডিট ফেরত দেওয়া হয়েছে।',
            'The session ended before your turn. Your credit was returned.',
          ),
          'EXPIRED' => t(
            'ডাক্তার সময়ের মধ্যে চিকিৎসা সম্পন্ন করেননি। ক্রেডিট ফেরত দেওয়া হয়েছে।',
            'The doctor did not finish in time. Your credit was returned.',
          ),
          'NO_SHOW' => t(
            'আপনার পালা এলেও সাড়া পাওয়া যায়নি, তাই চিকিৎসাটি বন্ধ হয়েছে।',
            'You did not answer when it was your turn.',
          ),
          _ => t(
            'এই চিকিৎসার তথ্য পাওয়া যায়নি।',
            'This treatment was not found.',
          ),
        };
        return [
          head,
          const SizedBox(height: 16),
          PdNotice(
            tone: PdTone.neutral,
            icon: Icons.info_outline,
            title: t('চিকিৎসা বন্ধ', 'Closed'),
            body: message,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _entry;
    return PdPage(
      title: t('ফ্রি জোন চিকিৎসা', 'Free Zone treatment'),
      loading: _busy,
      actionsOnHeader: [
        IconButton(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: t('রিফ্রেশ', 'Refresh'),
        ),
      ],
      children: [
        if (_error != null && e == null)
          PdError(message: _fzError(_error!, en), onRetry: _load)
        else if (e == null)
          const PdLoading()
        else
          ..._body(e),
      ],
    );
  }
}

// ---------------------------------------------------------------- credits

class FreeZoneCreditsPage extends StatefulWidget {
  const FreeZoneCreditsPage({
    required this.api,
    required this.english,
    super.key,
  });
  final AuthApi api;
  final bool english;

  @override
  State<FreeZoneCreditsPage> createState() => _FreeZoneCreditsPageState();
}

class _FreeZoneCreditsPageState extends State<FreeZoneCreditsPage> {
  late final FreeZoneLiveApi _api = FreeZoneLiveApi(widget.api);
  FzJson? _me;
  Object? _error;

  bool get en => widget.english;
  String t(String bn, String e) => _fzText(en, bn, e);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await _api.me();
      if (mounted) setState(() => _me = me);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FreeZoneEntryPage(api: widget.api, english: en, entryId: id),
      ),
    );
    _load();
  }

  Widget _bar(String label, int used, int total, Color color) {
    final value = total <= 0 ? 0.0 : (used / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: PdColors.softInk),
              ),
            ),
            Text(
              t(
                '${_fzNum(en, used)} / ${_fzNum(en, total)} ব্যবহৃত',
                '$used / $total used',
              ),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 7,
            backgroundColor: PdColors.barBg,
            color: color,
          ),
        ),
      ],
    );
  }

  String _statusLabel(String s) => switch (s) {
    'WAITING' => t('লাইনে', 'Waiting'),
    'CONNECTED' => t('চলমান', 'Open'),
    'COMPLETED' => t('সম্পন্ন', 'Completed'),
    'CANCELLED' => t('বাতিল', 'Cancelled'),
    'EXPIRED_UNSERVED' => t('সেশন শেষ', 'Session ended'),
    'EXPIRED' => t('মেয়াদ শেষ', 'Expired'),
    'NO_SHOW' => t('সাড়া দেননি', 'No show'),
    _ => s,
  };

  @override
  Widget build(BuildContext context) {
    final c = _fzMap(_me?['credits']);
    final bonus = _fzMap(c['bonus']);
    final counts = _fzMap(bonus['activityCounts']);
    final nextAt = DateTime.tryParse(c['nextBaseAt']?.toString() ?? '');
    final open = _fzList(_me?['open']);
    final history = _fzList(_me?['history']);
    return PdPage(
      title: t('আমার ফ্রি ক্রেডিট', 'My free credits'),
      children: [
        if (_error != null && _me == null)
          PdError(message: _fzError(_error!, en), onRetry: _load)
        else if (_me == null)
          const PdLoading()
        else ...[
          PdCard(
            color: PdColors.primary,
            border: PdColors.primary,
            child: Row(
              children: [
                const Icon(
                  Icons.confirmation_number_outlined,
                  color: Colors.white,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(
                          'এখন ব্যবহারযোগ্য ক্রেডিট',
                          'Credits you can use now',
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.white70,
                        ),
                      ),
                      Text(
                        _fzNum(en, _fzInt(c['available'])),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PdCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _bar(
                  t('এই সপ্তাহে', 'This week'),
                  _fzInt(c['baseUsedThisWeek']),
                  _fzInt(c['weeklyBase']),
                  PdColors.accent,
                ),
                const SizedBox(height: 12),
                _bar(
                  t('এই মাসে', 'This month'),
                  _fzInt(c['baseUsedThisMonth']),
                  _fzInt(c['monthlyCap']),
                  PdColors.primary,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PdColors.light,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    t(
                      'বোনাস ক্রেডিট: ${_fzNum(en, _fzInt(c['bonusAvailable']))}টি বাকি (সক্রিয়তা ${_fzNum(en, _fzInt(bonus['activity']))} + বিশেষ ${_fzNum(en, _fzInt(bonus['admin']))})\n'
                          'এই মাসে পোস্ট ${_fzNum(en, _fzInt(counts['posts']))}, মন্তব্য ${_fzNum(en, _fzInt(counts['comments']))}, ফলোয়ার ${_fzNum(en, _fzInt(counts['followers']))}',
                      'Bonus credits left: ${_fzInt(c['bonusAvailable'])} (activity ${_fzInt(bonus['activity'])} + special ${_fzInt(bonus['admin'])})\n'
                          'This month: ${_fzInt(counts['posts'])} posts, ${_fzInt(counts['comments'])} comments, ${_fzInt(counts['followers'])} followers',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      color: PdColors.primaryDark,
                      height: 1.5,
                    ),
                  ),
                ),
                if (nextAt != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'পরের ক্রেডিট: ${pdDate(nextAt.toLocal().toIso8601String())}',
                      'Next credit: ${pdDate(nextAt.toLocal().toIso8601String(), bengali: false)}',
                    ),
                    style: const TextStyle(fontSize: 12, color: PdColors.muted),
                  ),
                ],
              ],
            ),
          ),
          if (open.isNotEmpty) ...[
            const SizedBox(height: 18),
            PdSectionTitle(t('চলমান', 'In progress')),
            for (final e in open) _row(e),
          ],
          const SizedBox(height: 18),
          PdSectionTitle(t('আগের ফ্রি চিকিৎসা', 'Past free treatments')),
          if (history.isEmpty)
            Text(
              t('এখনো কোনো ফ্রি চিকিৎসা নেই।', 'No free treatments yet.'),
              style: const TextStyle(color: PdColors.muted),
            )
          else
            for (final e in history) _row(e),
        ],
      ],
    );
  }

  Widget _row(FzJson e) {
    final d = _fzMap(e['doctor']);
    final status = e['status']?.toString() ?? '';
    final rating = e['rating'];
    final pendingLeft = status == 'CONNECTED'
        ? _fzMinutesUntil(e['expiresAt']?.toString())
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PdCard(
        onTap: () => _open(e['id'].toString()),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    pdDate(e['joinedAt']?.toString() ?? '', bengali: !en),
                    style: const TextStyle(fontSize: 12, color: PdColors.muted),
                  ),
                ],
              ),
            ),
            if (pendingLeft != null)
              PdStatusChip(
                t(
                  'বাকি ${_fzMinutes(en, pendingLeft)}',
                  '${_fzMinutes(en, pendingLeft)} left',
                ),
                tone: PdTone.warn,
              )
            else if (rating is num)
              Text(
                '★ ${_fzNum(en, rating.toInt())}',
                style: const TextStyle(
                  color: PdColors.warnInk,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              PdStatusChip(
                _statusLabel(status),
                tone: status == 'COMPLETED' ? PdTone.ok : PdTone.neutral,
              ),
          ],
        ),
      ),
    );
  }
}
