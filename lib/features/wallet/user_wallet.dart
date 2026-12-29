part of '../../main.dart';

class UserWalletScreen extends StatefulWidget {
  const UserWalletScreen({
    super.key,
    required this.api,
    required this.language,
  });
  final AuthApi api;
  final AppLanguage language;
  @override
  State<UserWalletScreen> createState() => _UserWalletScreenState();
}

class _UserWalletScreenState extends State<UserWalletScreen> {
  final List<Map<String, dynamic>> rows = [];
  String balance = '0.00';
  String? cursor, topUpId, error;
  bool loading = true, busy = false, loaded = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool more = false}) async {
    if (more && (busy || cursor == null)) return;
    if (mounted) {
      setState(() {
        if (more) {
          busy = true;
        } else {
          loading = true;
        }
        error = null;
      });
    }
    try {
      final path =
          '/api/telemed/wallet/transactions${more ? '?cursor=${Uri.encodeQueryComponent(cursor!)}' : ''}';
      final data = await widget.api.telemedRequest('GET', path);
      final items = (data['transactions'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      if (!mounted) return;
      setState(() {
        if (!more) rows.clear();
        rows.addAll(items);
        balance = data['balanceBdt']?.toString() ?? '0.00';
        cursor = data['nextCursor'] as String?;
        loaded = true;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t('ওয়ালেট লোড করা যায়নি।', 'Could not load wallet.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          busy = false;
        });
      }
    }
  }

  Future<void> recharge() async {
    if (busy) return;
    if (topUpId == null) {
      final amount = await showDialog<String>(
        context: context,
        builder: (_) => _WalletTopUpDialog(language: widget.language),
      );
      if (!mounted || amount == null) return;
      setState(() {
        busy = true;
        error = null;
      });
      try {
        final result = await widget.api.telemedRequest(
          'POST',
          '/api/telemed/wallet/topups',
          {'amountBdt': amount},
        );
        if (!mounted) return;
        final url = Uri.tryParse(result['redirectUrl']?.toString() ?? '');
        final ret = Uri.tryParse(result['returnUrl']?.toString() ?? '');
        if (url == null ||
            url.scheme != 'https' ||
            url.host.isEmpty ||
            url.userInfo.isNotEmpty ||
            ret == null ||
            ret.scheme != 'https' ||
            ret.host.isEmpty ||
            ret.userInfo.isNotEmpty) {
          throw const FormatException('Invalid checkout URL');
        }
        setState(() => topUpId = result['id'] as String);
        await const MethodChannel('pranidoctor/payment')
            .invokeMethod<String>('checkout', {
              'url': url.toString(),
              'apiOrigin': ret.toString(),
              'title': t('পেমেন্ট', 'Payment'),
              'allowedHosts':
                  const String.fromEnvironment('EPS_CHECKOUT_ALLOWED_HOSTS')
                      .split(',')
                      .map((h) => h.trim().toLowerCase())
                      .where((h) => h.isNotEmpty)
                      .toList(),
            });
      } catch (_) {
        if (mounted) {
          setState(
            () => error = t(
              'রিচার্জ সম্পন্ন করা যায়নি। পেমেন্ট যাচাই করুন।',
              'Recharge could not finish. Check payment status.',
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
    final id = topUpId;
    if (!mounted || id == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.telemedRequest(
        'POST',
        '/api/telemed/wallet/topups/$id/verify',
      );
      if (!mounted) return;
      if (result['status'] == 'CREDITED') {
        setState(() {
          topUpId = null;
          busy = false;
        });
        await load();
      } else {
        setState(() {
          if (result['status'] == 'FAILED') topUpId = null;
          error = result['status'] == 'FAILED'
              ? t('পেমেন্ট ব্যর্থ হয়েছে।', 'Payment failed.')
              : t(
                  'পেমেন্ট যাচাইয়ের অপেক্ষায় আছে।',
                  'Payment is awaiting verification.',
                );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'পেমেন্ট যাচাই করা যায়নি।',
            'Could not verify payment.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String reason(Object? value) => switch (value) {
    'TOPUP' => t('রিচার্জ', 'Recharge'),
    'REFUND' => t('টাকা ফেরত', 'Refund'),
    'PAYMENT' => t('পেমেন্ট', 'Payment'),
    'ADMIN_ADJUST' => t('অ্যাকাউন্ট সমন্বয়', 'Account adjustment'),
    _ => t('লেনদেন', 'Transaction'),
  };
  String dateLabel(Object? value) {
    final d = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (d == null) return '—';
    return '${d.day}/${d.month}/${d.year} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  void details(Map<String, dynamic> row) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t('লেনদেনের বিস্তারিত', 'Transaction details'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Text(reason(row['reason'])),
            Text('${row['kind'] == 'CREDIT' ? '+' : '−'}৳${row['amountBdt']}'),
            Text(dateLabel(row['createdAt'])),
            const SizedBox(height: 8),
            Text(t('রেফারেন্স', 'Reference')),
            SelectableText(row['id']?.toString() ?? '—'),
            Text(
              '${t('পরবর্তী ব্যালান্স', 'Balance after transaction')} ৳${row['balanceAfterBdt']}',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t('আমার ওয়ালেট', 'My wallet'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: () => load(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (loading || busy) const LinearProgressIndicator(),
                  if (loaded) ...[
                    Card(
                      color: colors.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('ব্যবহারযোগ্য ব্যালান্স', 'Available balance'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '৳$balance',
                              style: theme.textTheme.headlineLarge?.copyWith(
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: busy ? null : recharge,
                              icon: const Icon(Icons.add),
                              label: Text(
                                topUpId == null
                                    ? t('টাকা যোগ করুন', 'Add money')
                                    : t('পেমেন্ট যাচাই করুন', 'Verify payment'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        t(
                          'এই ব্যালান্স প্ল্যাটফর্মের সেবা ও পণ্য কেনার জন্য। ওয়ালেট থেকে ক্যাশ আউট করা যায় না।',
                          'This balance is for platform services and products. Wallet cash out is unavailable.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t('লেনদেনের ইতিহাস', 'Transaction history'),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (rows.isEmpty)
                      Text(t('এখনো কোনো লেনদেন নেই।', 'No transactions yet.')),
                    for (final row in rows)
                      Card(
                        child: ListTile(
                          leading: Icon(
                            row['kind'] == 'CREDIT'
                                ? Icons.south_west
                                : Icons.north_east,
                            color: colors.primary,
                          ),
                          title: Text(reason(row['reason'])),
                          subtitle: Text(dateLabel(row['createdAt'])),
                          trailing: Text(
                            '${row['kind'] == 'CREDIT' ? '+' : '−'}৳${row['amountBdt']}',
                          ),
                          onTap: () => details(row),
                        ),
                      ),
                    if (cursor != null)
                      TextButton(
                        onPressed: busy ? null : () => load(more: true),
                        child: Text(t('আরও দেখুন', 'Load more')),
                      ),
                  ],
                  if (error != null) ...[
                    Text(error!, style: TextStyle(color: colors.error)),
                    TextButton(
                      onPressed: busy ? null : () => load(),
                      child: Text(t('আবার চেষ্টা করুন', 'Retry')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void openUserNoticeAction(
  BuildContext context,
  AuthApi api,
  AppLanguage language,
  PraniNotification item,
) {
  final reference = item.metadata['reference'];
  if (item.metadata['kind'] == 'consultation_accepted' &&
      reference is String &&
      reference.isNotEmpty) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            InstantWaitingScreen(api: api, id: reference, language: language),
      ),
    );
  } else if (item.metadata['kind'] == 'consultation_accepted') {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelemedAppointmentsPage(
          request: api.telemedRequest,
          download: api.telemedDownload,
          english: language == AppLanguage.english,
        ),
      ),
    );
  } else {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UserWalletScreen(api: api, language: language),
      ),
    );
  }
}
