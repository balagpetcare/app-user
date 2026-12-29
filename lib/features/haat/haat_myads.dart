part of '../../main.dart';

class HaatMyAdsPage extends StatefulWidget {
  const HaatMyAdsPage({required this.scope, super.key});
  final HaatScope scope;

  @override
  State<HaatMyAdsPage> createState() => _HaatMyAdsPageState();
}

class _HaatMyAdsPageState extends State<HaatMyAdsPage> {
  HaatCopy get copy => widget.scope.copy;
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  bool busy = false;
  Object? failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => failure = null);
    try {
      final data = await widget.scope.api.haatRequest('GET', '/listings/mine');
      if (!mounted) return;
      setState(() {
        rows = _haatMaps(data['items']);
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        failure = error;
        loading = false;
      });
    }
  }

  Future<bool> _act(String id, String action, String done) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      await widget.scope.api.haatRequest('POST', '/listings/$id/$action');
      if (mounted) _haatSnack(context, done);
      await _load();
      return true;
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    await _haatOpenForm(
      context,
      widget.scope,
      _haatMap(row['category']),
      editing: row,
    );
    if (mounted) await _load();
  }

  Future<void> _close(Map<String, dynamic> row) async {
    final sure = await _haatConfirm(
      context,
      copy,
      title: copy.tr('বিজ্ঞাপন বন্ধ করবেন?', 'Close this listing?'),
      body: copy.tr(
        'বন্ধ করলে ক্রেতারা আর দেখবেন না। আবার বিক্রি করতে নতুন পোস্ট দিতে হবে।',
        'Buyers will no longer see it. To sell again you need a new post.',
      ),
      action: copy.tr('বন্ধ করুন', 'Close'),
    );
    if (sure && mounted) {
      await _act(
        _haatText(row['id']),
        'close',
        copy.tr('বিজ্ঞাপন বন্ধ হয়েছে', 'Listing closed'),
      );
    }
  }

  Future<void> _sold(Map<String, dynamic> row) async {
    final sure = await _haatConfirm(
      context,
      copy,
      title: copy.tr('বিক্রি হয়েছে?', 'Is it sold?'),
      body: copy.tr(
        '"${_haatText(row['title'])}" হাট থেকে সরে যাবে।',
        '"${_haatText(row['title'])}" will leave the Haat.',
      ),
      action: copy.tr('হ্যাঁ, বিক্রি হয়েছে', 'Yes, sold'),
    );
    if (!sure || !mounted) return;
    final done = await _act(
      _haatText(row['id']),
      'sold',
      copy.tr('বিক্রি হয়েছে হিসেবে রাখা হলো', 'Marked as sold'),
    );
    final openAnimals = widget.scope.onAddAnimal;
    final animalId = _haatText(row['animalId']);
    if (!done || !mounted || openAnimals == null || animalId.isEmpty) return;
    // The farm's own accounts are never changed from here; the farmer decides.
    final go = await _haatConfirm(
      context,
      copy,
      title: copy.tr('খামারের হিসাবেও লিখবেন?', 'Record it in your farm too?'),
      body: copy.tr(
        'হাটে বিক্রি দেখালেও খামারের খাতায় প্রাণীটি এখনো আছে। চাইলে এখন বিক্রি লিখে রাখুন।',
        'The animal is still in your farm records. You can record the sale now.',
      ),
      action: copy.tr('খামারে যান', 'Go to my animals'),
      cancel: copy.tr('পরে', 'Later'),
    );
    if (go) await openAnimals(animalId);
  }

  Future<void> _pickSold() async {
    final active = rows.where((r) => r['status'] == 'ACTIVE').toList();
    if (active.isEmpty) {
      return _haatSnack(
        context,
        copy.tr('এখন কোনো চালু বিজ্ঞাপন নেই', 'You have no live listing'),
      );
    }
    final picked = active.length == 1
        ? active.first
        : await _haatSheet<Map<String, dynamic>>(
            context,
            copy.tr('কোনটি বিক্রি হয়েছে?', 'Which one is sold?'),
            (context) => [
              for (final row in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: HaatButton(
                    label: _haatText(row['title']),
                    outlined: true,
                    onPressed: () => Navigator.pop(context, row),
                  ),
                ),
            ],
          );
    if (picked != null && mounted) await _sold(picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('আমার বিজ্ঞাপন', 'My ads'),
      copy: copy,
    ),
    bottomNavigationBar: HaatBottomBar(
      children: [
        HaatButton(
          label: copy.tr('অনুরোধ দেখুন', 'View requests'),
          outlined: true,
          onPressed: () => _push(HaatRequestsPage(scope: widget.scope)),
        ),
        HaatButton(
          label: copy.tr('বিক্রি হয়েছে জানান', 'Mark as sold'),
          busy: busy,
          onPressed: _pickSold,
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          if (loading)
            const HaatLoading()
          else if (failure != null)
            HaatError(onRetry: _load, copy: copy, error: failure)
          else if (rows.isEmpty)
            HaatEmpty(
              title: copy.tr('কোনো বিজ্ঞাপন নেই', 'No ads yet'),
              body: copy.tr(
                'বিক্রি করতে চাইলে পোস্ট দিন।',
                'Post something to sell.',
              ),
              actionLabel: copy.tr('পোস্ট দিন', 'Create a post'),
              onAction: () => _push(HaatSellPage(scope: widget.scope)),
            )
          else
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _card(context, row),
              ),
        ],
      ),
    ),
  );

  (String, Color) _status(
    BuildContext context,
    String status,
  ) => switch (status) {
    'ACTIVE' => (copy.tr('চালু', 'Live'), HaatColors.green(context)),
    'PENDING' => (
      copy.tr('অনুমোদনের অপেক্ষায়', 'Waiting for approval'),
      HaatColors.pending(context),
    ),
    'REJECTED' => (copy.tr('ফেরত এসেছে', 'Returned'), HaatColors.warn(context)),
    'SUSPENDED' => (copy.tr('স্থগিত', 'Suspended'), HaatColors.warn(context)),
    'SOLD' => (copy.tr('বিক্রি হয়েছে', 'Sold'), HaatColors.muted(context)),
    'EXPIRED' => (copy.tr('মেয়াদ শেষ', 'Expired'), HaatColors.muted(context)),
    'CLOSED' => (copy.tr('বন্ধ', 'Closed'), HaatColors.muted(context)),
    _ => (copy.tr('খসড়া', 'Draft'), HaatColors.pending(context)),
  };

  String _line(Map<String, dynamic> row, String status) {
    final reason = _haatText(row['rejectReason']);
    switch (status) {
      case 'ACTIVE':
        final requests = _haatNum(row['requestCount'])?.toInt() ?? 0;
        final until = _haatDay(row['expiresAt']);
        final left = until?.difference(_haatToday()).inDays;
        return [
          requests == 0
              ? copy.tr('এখনো অনুরোধ আসেনি', 'No requests yet')
              : copy.tr(
                  '${copy.digits(requests)}টি অনুরোধ',
                  '$requests requests',
                ),
          if (left != null)
            left > 0
                ? copy.tr('${copy.digits(left)} দিন বাকি', '$left days left')
                : copy.tr('আজ শেষ দিন', 'last day today'),
        ].join(' · ');
      case 'PENDING':
        return copy.tr('টিম দেখছে', 'Our team is checking it');
      case 'REJECTED':
      case 'SUSPENDED':
        return reason.isEmpty
            ? ''
            : copy.tr('কারণ: $reason', 'Reason: $reason');
      case 'CLOSED':
        if (reason.isNotEmpty) return reason;
        return copy.date(_haatText(row['updatedAt']));
      case 'SOLD':
      case 'EXPIRED':
        return copy.date(_haatText(row['updatedAt']));
      default:
        return copy.tr(
          'এখনো অনুমোদনের জন্য পাঠানো হয়নি',
          'Not sent for approval yet',
        );
    }
  }

  Widget _card(BuildContext context, Map<String, dynamic> row) {
    final status = _haatText(row['status']);
    final price = _haatNum(row['priceBdt']);
    final line = _line(row, status);
    final (label, color) = _status(context, status);
    final green = HaatColors.green(context);
    return Material(
      color: HaatColors.card(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _push(HaatListingPage(scope: widget.scope, listing: row)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _haatText(row['title']),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: HaatColors.ink(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                price == null
                    ? copy.tr('দাম দেওয়া হয়নি', 'No price')
                    : copy.taka(price),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: green,
                ),
              ),
              if (line.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  line,
                  style: TextStyle(
                    fontSize: 13,
                    color: HaatColors.muted(context),
                  ),
                ),
              ],
              if (const [
                'DRAFT',
                'PENDING',
                'REJECTED',
                'ACTIVE',
              ].contains(status))
                Wrap(
                  children: [
                    HaatLink(
                      label: status == 'REJECTED' || status == 'DRAFT'
                          ? copy.tr('ঠিক করে পাঠান', 'Fix and send')
                          : copy.tr('সম্পাদনা', 'Edit'),
                      color: green,
                      onPressed: busy ? null : () => _edit(row),
                    ),
                    if (status == 'ACTIVE')
                      HaatLink(
                        label: copy.tr('বিক্রি হয়েছে', 'Sold'),
                        color: green,
                        onPressed: busy ? null : () => _sold(row),
                      ),
                    HaatLink(
                      label: copy.tr('বন্ধ করুন', 'Close'),
                      onPressed: busy ? null : () => _close(row),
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

// ---------------------------------------------------------------- requests

class HaatRequestsPage extends StatefulWidget {
  const HaatRequestsPage({required this.scope, super.key});
  final HaatScope scope;

  @override
  State<HaatRequestsPage> createState() => _HaatRequestsPageState();
}

class _HaatRequestsPageState extends State<HaatRequestsPage> {
  HaatCopy get copy => widget.scope.copy;
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  bool busy = false;
  Object? failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => failure = null);
    try {
      final data = await widget.scope.api.haatRequest('GET', '/contacts');
      if (!mounted) return;
      setState(() {
        rows = _haatMaps(data['items']);
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        failure = error;
        loading = false;
      });
    }
  }

  Future<void> _send(
    String method,
    String route, {
    Map<String, dynamic>? body,
    String? done,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.scope.api.haatRequest(method, route, body: body);
      if (mounted && done != null) _haatSnack(context, done);
      await _load();
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _reveal(Map<String, dynamic> row) async {
    final sure = await _haatConfirm(
      context,
      copy,
      title: copy.tr('নিজের নম্বর দেখাবেন?', 'Show your number?'),
      body: copy.tr(
        'শুধু ${_name(row)} আপনার মোবাইল নম্বর দেখবেন। পরে আর লুকানো যাবে না।',
        'Only ${_name(row)} will see your mobile number. You cannot hide it later.',
      ),
      action: copy.tr('দেখান', 'Show'),
    );
    if (sure && mounted) {
      await _send('POST', '/contacts/${row['id']}/reveal');
    }
  }

  Future<void> _block(Map<String, dynamic> row, bool block) async {
    final id = _haatText(row['otherUserId']);
    if (block) {
      final sure = await _haatConfirm(
        context,
        copy,
        title: copy.tr('${_name(row)}-কে ব্লক করবেন?', 'Block ${_name(row)}?'),
        body: copy.tr(
          'আপনারা একে অপরের বিজ্ঞাপন দেখবেন না, বার্তাও পাঠাতে পারবেন না।',
          'You will not see each other\'s ads or exchange messages.',
        ),
        action: copy.tr('ব্লক করুন', 'Block'),
      );
      if (!sure || !mounted) return;
    }
    await _send(
      block ? 'POST' : 'DELETE',
      block ? '/blocks' : '/blocks/$id',
      body: block ? {'blockedId': id} : null,
      done: block
          ? copy.tr('ব্লক করা হয়েছে', 'Blocked')
          : copy.tr('ব্লক তুলে নেওয়া হয়েছে', 'Unblocked'),
    );
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  bool _selling(Map<String, dynamic> row) =>
      _haatText(row['role']) == 'SELLER' ||
      (widget.scope.userId != null &&
          _haatText(_haatMap(row['listing'])['sellerId']) ==
              widget.scope.userId);

  String _name(Map<String, dynamic> row) {
    final name = _haatText(row['otherName']);
    if (name.isNotEmpty) return name;
    return _selling(row)
        ? copy.tr('ক্রেতা', 'Buyer')
        : copy.tr('বিক্রেতা', 'Seller');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('অনুরোধ ও বার্তা', 'Requests & messages'),
      copy: copy,
      actions: [
        IconButton(
          tooltip: copy.tr('ব্লক করা তালিকা', 'Blocked people'),
          onPressed: () => _push(HaatBlocksPage(scope: widget.scope)),
          icon: const Icon(Icons.block, color: Colors.white, size: 20),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (loading)
            const HaatLoading()
          else if (failure != null)
            HaatError(onRetry: _load, copy: copy, error: failure)
          else if (rows.isEmpty)
            HaatEmpty(
              title: copy.tr('কোনো অনুরোধ নেই', 'No requests'),
              body: copy.tr(
                'আপনার পাঠানো ও পাওয়া অনুরোধ এখানে থাকবে।',
                'Requests you send and receive will be here.',
              ),
            )
          else ...[
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _card(context, row),
              ),
            Text(
              copy.tr(
                'অগ্রিম টাকার লেনদেন করবেন না।',
                'Do not send or take money in advance.',
              ),
              style: TextStyle(fontSize: 12, color: HaatColors.warn(context)),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _card(BuildContext context, Map<String, dynamic> row) {
    final id = _haatText(row['id']);
    final status = _haatText(row['status']);
    final selling = _selling(row);
    final km = _haatNum(row['distanceKm']);
    final title = _haatText(_haatMap(row['listing'])['title']);
    final last = _haatText(_haatMap(row['lastMessage'])['body']);
    final phone = _haatText(row['phone']);
    final blocked = row['otherBlocked'] == true;
    final small = TextStyle(fontSize: 13, color: HaatColors.muted(context));
    return HaatSection(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                [_name(row), if (km != null) copy.km(km)].join(' · '),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: HaatColors.ink(context),
                ),
              ),
            ),
            HaatLink(
              label: blocked
                  ? copy.tr('ব্লক তুলুন', 'Unblock')
                  : copy.tr('ব্লক', 'Block'),
              onPressed: busy ? null : () => _block(row, !blocked),
            ),
          ],
        ),
        Text(
          selling
              ? title
              : copy.tr('$title · আপনি ক্রেতা', '$title · you are the buyer'),
          style: small,
        ),
        if (last.isNotEmpty)
          Text(
            last,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: HaatColors.ink(context)),
          ),
        if (blocked)
          Text(copy.tr('ব্লক করা আছে', 'Blocked'), style: small)
        else if (status == 'PENDING' && selling)
          Row(
            children: [
              Expanded(
                child: HaatButton(
                  label: copy.tr('গ্রহণ করুন', 'Accept'),
                  onPressed: busy
                      ? null
                      : () => _send('POST', '/contacts/$id/accept'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HaatButton(
                  label: copy.tr('না', 'Decline'),
                  outlined: true,
                  onPressed: busy
                      ? null
                      : () => _send('POST', '/contacts/$id/decline'),
                ),
              ),
            ],
          )
        else if (status == 'PENDING')
          Text(
            copy.tr('বিক্রেতার উত্তরের অপেক্ষায়', 'Waiting for the seller'),
            style: small,
          )
        else if (status == 'ACCEPTED') ...[
          if (phone.isNotEmpty)
            SelectableText(
              copy.tr('বিক্রেতার নম্বর: $phone', 'Seller\'s number: $phone'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: HaatColors.green(context),
              ),
            ),
          HaatButton(
            label: copy.tr('বার্তা', 'Messages'),
            onPressed: () => _push(
              HaatMessagesPage(
                scope: widget.scope,
                requestId: id,
                title: _name(row),
              ),
            ),
          ),
          if (selling && row['revealPhone'] == true)
            Text(
              copy.tr(
                'এই ক্রেতা আপনার নম্বর দেখতে পাচ্ছেন।',
                'This buyer can see your number.',
              ),
              style: small,
            )
          else if (selling && row['canReveal'] == true) ...[
            HaatButton(
              label: copy.tr(
                'আমার নম্বর এই ক্রেতাকে দেখান',
                'Show my number to this buyer',
              ),
              outlined: true,
              onPressed: busy ? null : () => _reveal(row),
            ),
            Text(
              copy.tr('শুধু এই ক্রেতা দেখবেন।', 'Only this buyer will see it.'),
              style: TextStyle(fontSize: 12, color: HaatColors.muted(context)),
            ),
          ],
        ] else
          Text(copy.tr('গ্রহণ করা হয়নি', 'Not accepted'), style: small),
      ],
    );
  }
}

// ---------------------------------------------------------------- messages

class HaatMessagesPage extends StatefulWidget {
  const HaatMessagesPage({
    required this.scope,
    required this.requestId,
    this.title,
    super.key,
  });
  final HaatScope scope;
  final String requestId;
  final String? title;

  @override
  State<HaatMessagesPage> createState() => _HaatMessagesPageState();
}

class _HaatMessagesPageState extends State<HaatMessagesPage> {
  HaatCopy get copy => widget.scope.copy;
  final composer = TextEditingController();
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  bool sending = false;
  bool canSend = true;
  Object? failure;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _refresh = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    composer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await widget.scope.api.haatRequest(
        'GET',
        '/contacts/${widget.requestId}/messages',
      );
      if (!mounted) return;
      setState(() {
        rows = _haatMaps(data['items']);
        canSend = data['canSend'] != false;
        failure = null;
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        // A failed background refresh keeps the messages already shown.
        if (rows.isEmpty) failure = error;
        loading = false;
      });
    }
  }

  Future<void> _send() async {
    final body = composer.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await widget.scope.api.haatRequest(
        'POST',
        '/contacts/${widget.requestId}/messages',
        body: {'body': body},
      );
      composer.clear();
      await _load();
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: widget.title ?? copy.tr('বার্তা', 'Messages'),
      copy: copy,
    ),
    body: Column(
      children: [
        Expanded(child: _messages(context)),
        if (canSend)
          _composer(context)
        else if (!loading && failure == null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                copy.tr(
                  'এখন বার্তা পাঠানো যাবে না।',
                  'Messages cannot be sent now.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: HaatColors.muted(context)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _messages(BuildContext context) {
    if (loading) return const HaatLoading();
    if (failure != null) {
      return SingleChildScrollView(
        child: HaatError(onRetry: _load, copy: copy, error: failure),
      );
    }
    if (rows.isEmpty) {
      return SingleChildScrollView(
        child: HaatEmpty(
          title: copy.tr('কোনো বার্তা নেই', 'No messages yet'),
          body: copy.tr(
            'কখন দেখতে আসবেন, তা লিখে শুরু করুন।',
            'Start by writing when you want to visit.',
          ),
        ),
      );
    }
    return ListView.builder(
      // Newest at the bottom, and the list opens there.
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[rows.length - 1 - i];
        final mine =
            widget.scope.userId != null &&
            _haatText(row['senderId']) == widget.scope.userId;
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            ),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: mine
                    ? HaatColors.bubbleOut(context)
                    : HaatColors.bubbleIn(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _haatText(row['body']),
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: HaatColors.ink(context),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _composer(BuildContext context) => Material(
    color: HaatColors.card(context),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: composer,
                minLines: 1,
                maxLines: 4,
                inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                style: TextStyle(fontSize: 15, color: HaatColors.ink(context)),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: copy.tr('বার্তা লিখুন', 'Write a message'),
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: HaatColors.muted(context),
                  ),
                  filled: true,
                  fillColor: HaatColors.bg(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: copy.tr('পাঠান', 'Send'),
              onPressed: sending ? null : _send,
              icon: Icon(Icons.send_rounded, color: HaatColors.green(context)),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- blocked people

class HaatBlocksPage extends StatefulWidget {
  const HaatBlocksPage({required this.scope, super.key});
  final HaatScope scope;

  @override
  State<HaatBlocksPage> createState() => _HaatBlocksPageState();
}

class _HaatBlocksPageState extends State<HaatBlocksPage> {
  HaatCopy get copy => widget.scope.copy;
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  Object? failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => failure = null);
    try {
      final data = await widget.scope.api.haatRequest('GET', '/blocks');
      if (!mounted) return;
      setState(() {
        rows = _haatMaps(data['items']);
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        failure = error;
        loading = false;
      });
    }
  }

  Future<void> _unblock(String id) async {
    try {
      await widget.scope.api.haatRequest('DELETE', '/blocks/$id');
      if (!mounted) return;
      _haatSnack(context, copy.tr('ব্লক তুলে নেওয়া হয়েছে', 'Unblocked'));
      await _load();
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('ব্লক করা তালিকা', 'Blocked people'),
      copy: copy,
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (loading)
          const HaatLoading()
        else if (failure != null)
          HaatError(onRetry: _load, copy: copy, error: failure)
        else if (rows.isEmpty)
          HaatEmpty(title: copy.tr('কাউকে ব্লক করা নেই', 'Nobody is blocked'))
        else
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HaatSection(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _haatText(row['name']).isEmpty
                              ? copy.tr('নাম নেই', 'No name')
                              : _haatText(row['name']),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: HaatColors.ink(context),
                          ),
                        ),
                      ),
                      HaatLink(
                        label: copy.tr('ব্লক তুলুন', 'Unblock'),
                        color: HaatColors.green(context),
                        onPressed: () => _unblock(_haatText(row['blockedId'])),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}
