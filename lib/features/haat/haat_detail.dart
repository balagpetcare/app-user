part of '../../main.dart';

class HaatListingPage extends StatefulWidget {
  const HaatListingPage({
    required this.scope,
    required this.listing,
    super.key,
  });
  final HaatScope scope;

  /// The row from a list; shown details always come fresh from the server.
  final Map<String, dynamic> listing;

  @override
  State<HaatListingPage> createState() => _HaatListingPageState();
}

class _HaatListingPageState extends State<HaatListingPage> {
  HaatCopy get copy => widget.scope.copy;
  String get id => _haatText(widget.listing['id']);
  Map<String, dynamic>? detail;
  Map<String, dynamic> guide = const {};
  Object? failure;
  bool busy = false;
  int photo = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => failure = null);
    try {
      final data = await widget.scope.api.haatRequest(
        'GET',
        '/listings/$id',
        query: _haatPointQuery(),
      );
      if (!mounted) return;
      setState(() => detail = data);
      if (_haatType(_haatMap(data['category'])) == 'ANIMAL') await _loadGuide();
    } catch (error) {
      if (mounted) setState(() => failure = error);
    }
  }

  Future<void> _loadGuide() async {
    try {
      final data = await widget.scope.api.haatRequest(
        'GET',
        '/price-help',
        query: {'listingId': id},
      );
      if (mounted) setState(() => guide = data);
    } catch (_) {
      // A price guide is an extra; the ad is complete without it.
    }
  }

  Future<void> _do(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) _haatSnack(context, _haatErrorText(copy, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _contact() async {
    final message = await _haatAskText(
      context,
      copy,
      title: copy.tr(
        'বিক্রেতাকে কী জানাবেন?',
        'What will you tell the seller?',
      ),
      label: copy.tr('বার্তা (ঐচ্ছিক)', 'Message (optional)'),
      hint: copy.tr(
        'যেমন: কাল বিকালে দেখতে চাই। ফোন নম্বর লিখবেন না।',
        'e.g. I want to see it tomorrow. Do not write a phone number.',
      ),
      action: copy.tr('অনুরোধ পাঠান', 'Send request'),
      mustAnswer: false,
    );
    if (message == null || !mounted) return;
    await _do(() async {
      await widget.scope.api.haatRequest(
        'POST',
        '/listings/$id/contact',
        body: {if (message.isNotEmpty) 'message': message},
      );
      if (!mounted) return;
      _haatSnack(
        context,
        copy.tr(
          'অনুরোধ পাঠানো হয়েছে। বিক্রেতা গ্রহণ করলে জানানো হবে।',
          'Request sent. You will be told when the seller accepts.',
        ),
      );
      await _load();
    });
  }

  Future<void> _report() async {
    final reason = await _haatAskText(
      context,
      copy,
      title: copy.tr('কী সমস্যা?', 'What is wrong?'),
      label: copy.tr('আরও কিছু লিখতে চাইলে', 'Anything to add'),
      action: copy.tr('রিপোর্ট পাঠান', 'Send report'),
      choices: [
        copy.tr('ভুল তথ্য বা ছবি', 'Wrong details or photo'),
        copy.tr('অগ্রিম টাকা চাইছে', 'Asking for advance money'),
        copy.tr('প্রাণী অসুস্থ', 'The animal is sick'),
        copy.tr('চুরির সন্দেহ', 'Possibly stolen'),
        copy.tr('নিষিদ্ধ জিনিস', 'Forbidden item'),
        copy.tr('অন্য কারণ', 'Another reason'),
      ],
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    await _do(() async {
      await widget.scope.api.haatRequest(
        'POST',
        '/listings/$id/report',
        body: {'reason': reason},
      );
      if (mounted) {
        _haatSnack(
          context,
          copy.tr(
            'রিপোর্ট পাঠানো হয়েছে। আমাদের টিম দেখবে।',
            'Report sent. Our team will look at it.',
          ),
        );
      }
    });
  }

  Future<void> _setBlocked(bool block) async {
    final sellerId = _haatText(detail?['sellerId']);
    if (sellerId.isEmpty) return;
    if (block &&
        !await _haatConfirm(
          context,
          copy,
          title: copy.tr('বিক্রেতাকে ব্লক করবেন?', 'Block this seller?'),
          body: copy.tr(
            'তাঁর বিজ্ঞাপন আর দেখবেন না, বার্তাও আদান-প্রদান হবে না।',
            'You will not see their ads or exchange messages.',
          ),
          action: copy.tr('ব্লক করুন', 'Block'),
        )) {
      return;
    }
    if (!mounted) return;
    await _do(() async {
      await widget.scope.api.haatRequest(
        block ? 'POST' : 'DELETE',
        block ? '/blocks' : '/blocks/$sellerId',
        body: block ? {'blockedId': sellerId} : null,
      );
      if (!mounted) return;
      _haatSnack(
        context,
        block
            ? copy.tr('ব্লক করা হয়েছে', 'Blocked')
            : copy.tr('ব্লক তুলে নেওয়া হয়েছে', 'Unblocked'),
      );
      await _load();
    });
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  bool get _mine {
    final data = detail;
    if (data == null) return false;
    return data['isOwner'] == true ||
        (widget.scope.userId != null &&
            _haatText(data['sellerId']) == widget.scope.userId);
  }

  @override
  Widget build(BuildContext context) {
    final data = detail;
    return Scaffold(
      backgroundColor: HaatColors.bg(context),
      appBar: HaatHeaderBar(title: copy.tr('বিজ্ঞাপন', 'Listing'), copy: copy),
      body: data == null
          ? failure == null
                ? const HaatLoading()
                : HaatError(onRetry: _load, copy: copy, error: failure)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: _body(context, data),
            ),
      bottomNavigationBar: data == null ? null : _bottom(context, data),
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> data) {
    final type = _haatType(_haatMap(data['category']));
    final standing = _haatText(data['produceForm']) == 'STANDING';
    final price = _haatNum(data['priceBdt']);
    final description = _haatText(data['description']).trim();
    final warning = _withdrawal(data);
    final note = standing
        ? copy.tr('পুরো ক্ষেত', 'Whole field')
        : data['negotiable'] == true
        ? copy.tr('দরদাম চলবে', 'Negotiable')
        : '';
    return [
      _hero(context, _haatMaps(data['photos']), type),
      const SizedBox(height: 10),
      Text(
        _haatText(data['title']),
        style: TextStyle(
          fontSize: 19,
          height: 1.35,
          fontWeight: FontWeight.w700,
          color: HaatColors.ink(context),
        ),
      ),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            price == null
                ? copy.tr('দাম জানতে যোগাযোগ করুন', 'Ask for the price')
                : copy.taka(price),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: HaatColors.green(context),
            ),
          ),
          if (note.isNotEmpty)
            Text(
              note,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: HaatColors.muted(context),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      if (warning.isNotEmpty) ...[
        _warningCard(context, warning),
        const SizedBox(height: 8),
      ],
      HaatSection(
        children: [
          for (final (label, value) in _rows(data, type))
            HaatInfoRow(label: label, value: value),
        ],
      ),
      if (description.isNotEmpty) ...[
        const SizedBox(height: 8),
        HaatSection(
          children: [
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: HaatColors.ink(context),
              ),
            ),
          ],
        ),
      ],
      if (_haatNum(guide['min']) != null) ...[
        const SizedBox(height: 8),
        HaatPriceGuide(copy: copy, data: guide, forBuyer: true),
      ],
      const SizedBox(height: 10),
      Text(switch (type) {
        'ANIMAL' => copy.tr(
          'অগ্রিম টাকা পাঠাবেন না। প্রাণী নিজে দেখে কিনুন।',
          'Never send money in advance. See the animal yourself first.',
        ),
        'PRODUCE' when standing => copy.tr(
          'ফলন আনুমানিক। ক্ষেত নিজে দেখে দাম ঠিক করুন।',
          'The yield is an estimate. See the field before agreeing a price.',
        ),
        _ => copy.tr(
          'অগ্রিম টাকা পাঠাবেন না। নিজে দেখে কিনুন।',
          'Never send money in advance. See it yourself first.',
        ),
      }, style: TextStyle(fontSize: 12, color: HaatColors.warn(context))),
    ];
  }

  Widget _hero(
    BuildContext context,
    List<Map<String, dynamic>> photos,
    String type,
  ) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SizedBox(
      height: photos.isEmpty ? 176 : 240,
      child: photos.isEmpty
          ? HaatNoPhoto(type: type, size: 44)
          : Stack(
              children: [
                PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => photo = i),
                  itemBuilder: (_, i) => HaatPhotoView(
                    api: widget.scope.api,
                    assetId: _haatText(photos[i]['assetId']),
                    decodeWidth: 1080,
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        copy.digits('${photo + 1}/${photos.length}'),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );

  List<(String, String)> _rows(Map<String, dynamic> data, String type) {
    final rows = <(String, String)>[];
    void add(String bn, String en, String value) {
      if (value.trim().isNotEmpty) rows.add((copy.tr(bn, en), value));
    }

    final age = _haatNum(data['ageDays']);
    final weight = _haatNum(data['weightKg']);
    final quantity = _haatNum(data['quantity']);
    final land = _haatNum(data['landDecimal']);
    final count = _haatNum(data['count']);
    final average = _haatNum(data['avgWeightKg']);
    final sex = _haatText(data['sex']);
    final health = _haatMap(data['health']);
    final standing = _haatText(data['produceForm']) == 'STANDING';

    if (type == 'ANIMAL') {
      add('জাত', 'Breed', _haatLabel(copy, data['breed']));
      if (sex == 'MALE') add('লিঙ্গ', 'Sex', copy.tr('পুরুষ', 'Male'));
      if (sex == 'FEMALE') add('লিঙ্গ', 'Sex', copy.tr('স্ত্রী', 'Female'));
      if (age != null && age > 0) add('বয়স', 'Age', copy.age(age.toInt()));
      if (weight != null) {
        add(
          'ওজন',
          'Weight',
          copy.tr(
            '${copy.digits(weight.round())} কেজি',
            '${weight.round()} kg',
          ),
        );
      }
      add('ওজন মাপা', 'Weighed', copy.ago(data['weightMeasuredAt']));
      if (health.isNotEmpty) {
        final vaccines = _haatNum(health['vaccineCount'])?.toInt() ?? 0;
        final dewormed = copy.ago(health['lastDewormedOn']);
        add(
          'টিকার রেকর্ড',
          'Vaccine records',
          vaccines == 0
              ? copy.tr('অ্যাপে নেই', 'None in the app')
              : copy.tr(
                  '${copy.digits(vaccines)}টি, অ্যাপে আছে',
                  '$vaccines in the app',
                ),
        );
        add(
          'শেষ কৃমিনাশক',
          'Last dewormed',
          dewormed.isEmpty ? copy.tr('অ্যাপে নেই', 'Not in the app') : dewormed,
        );
      }
    } else if (type == 'PRODUCE') {
      final unit = _haatProduceUnitLabel(copy, _haatText(data['unit']));
      add(
        'পণ্য',
        'Product',
        _haatProduceKindLabel(copy, _haatText(data['produceKind'])),
      );
      if (land != null) {
        add(
          'জমি',
          'Land',
          copy.tr('${copy.number(land)} শতক', '${copy.number(land)} decimal'),
        );
      }
      if (quantity != null) {
        add(
          standing ? 'আনুমানিক ফলন' : 'পরিমাণ',
          standing ? 'Estimated yield' : 'Quantity',
          '${copy.number(quantity)} $unit',
        );
      }
      if (data['harvestDate'] != null) {
        add(
          'কাটার সম্ভাব্য তারিখ',
          'Expected harvest',
          copy.date(_haatText(data['harvestDate'])),
        );
      }
      add(
        'কে কাটবে',
        'Who harvests',
        _haatHarvestByLabel(copy, _haatText(data['harvestBy'])),
      );
      add('পরিবহন', 'Transport', _haatText(data['transport']));
    } else if (type == 'POULTRY_LOT') {
      if (count != null) add('সংখ্যা', 'Count', copy.number(count));
      if (age != null && age > 0) add('বয়স', 'Age', copy.age(age.toInt()));
      if (average != null) {
        add(
          'গড় ওজন',
          'Average weight',
          copy.tr('${copy.number(average)} কেজি', '${copy.number(average)} kg'),
        );
      }
    }
    final area = _haatArea(copy, data['area']);
    final km = _haatNum(data['distanceKm']);
    add(
      km == null ? 'এলাকা' : 'দূরত্ব',
      km == null ? 'Area' : 'Distance',
      [if (km != null) copy.km(km), if (area.isNotEmpty) area].join(', '),
    );
    add('বিক্রেতা', 'Seller', _haatText(data['sellerName']));
    return rows;
  }

  /// Only dates that have not passed: after them the meat and milk are no longer held back.
  List<String> _withdrawal(Map<String, dynamic> data) {
    if (data['medicineGivenRecently'] != true) return const [];
    String? line(dynamic until, String bn, String en) {
      final day = _haatDay(until);
      if (day == null || day.isBefore(_haatToday())) return null;
      final date = copy.date(_haatIsoDay(day));
      return copy.tr(
        '$date পর্যন্ত $bn খাওয়া যাবে না।',
        'Do not use the $en until $date.',
      );
    }

    final meat = line(data['withdrawalMeatUntil'], 'মাংস', 'meat');
    final milk = line(data['withdrawalMilkUntil'], 'দুধ', 'milk');
    return [if (meat != null) meat, if (milk != null) milk];
  }

  Widget _warningCard(BuildContext context, List<String> lines) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: HaatColors.card(context),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: HaatColors.warn(context)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.warning_amber_rounded,
          size: 20,
          color: HaatColors.warn(context),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy.tr(
                  'সম্প্রতি ওষুধ দেওয়া হয়েছে',
                  'Medicine was given recently',
                ),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: HaatColors.warn(context),
                ),
              ),
              for (final line in lines)
                Text(
                  line,
                  style: TextStyle(
                    fontSize: 14,
                    color: HaatColors.warn(context),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _bottom(BuildContext context, Map<String, dynamic> data) {
    if (_mine) {
      return HaatBottomBar(
        children: [
          HaatButton(
            label: copy.tr('আমার বিজ্ঞাপনে যান', 'Go to my ads'),
            onPressed: () => _push(HaatMyAdsPage(scope: widget.scope)),
          ),
        ],
      );
    }
    if (data['sellerBlocked'] == true) {
      return HaatBottomBar(
        children: [
          HaatButton(
            label: copy.tr('বিক্রেতার ব্লক তুলে নিন', 'Unblock this seller'),
            outlined: true,
            busy: busy,
            onPressed: () => _setBlocked(false),
          ),
        ],
      );
    }
    final request = _haatMap(data['myRequest']);
    final status = _haatText(request['status']);
    return HaatBottomBar(
      children: [
        switch (status) {
          'ACCEPTED' => HaatButton(
            label: copy.tr('বার্তা দেখুন', 'Open messages'),
            onPressed: () => _push(
              HaatMessagesPage(
                scope: widget.scope,
                requestId: _haatText(request['id']),
                title: _haatText(data['title']),
              ),
            ),
          ),
          'PENDING' => HaatButton(
            label: copy.tr(
              'অনুরোধ গেছে, উত্তরের অপেক্ষায়',
              'Request sent, waiting for a reply',
            ),
          ),
          'DECLINED' || 'BLOCKED' => HaatButton(
            label: copy.tr(
              'বিক্রেতা অনুরোধ গ্রহণ করেননি',
              'The seller did not accept',
            ),
          ),
          _ => HaatButton(
            label: copy.tr('যোগাযোগের অনুরোধ পাঠান', 'Send contact request'),
            busy: busy,
            onPressed: _contact,
          ),
        },
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            HaatLink(
              label: copy.tr('বিজ্ঞাপন রিপোর্ট করুন', 'Report listing'),
              underline: true,
              onPressed: busy ? null : _report,
            ),
            HaatLink(
              label: copy.tr('বিক্রেতাকে ব্লক করুন', 'Block seller'),
              underline: true,
              onPressed: busy ? null : () => _setBlocked(true),
            ),
          ],
        ),
      ],
    );
  }
}

/// The pale green price box, for buyers on an ad and for sellers while pricing.
class HaatPriceGuide extends StatelessWidget {
  const HaatPriceGuide({
    required this.copy,
    required this.data,
    this.forBuyer = false,
    this.subject = '',
    super.key,
  });
  final HaatCopy copy;
  final Map<String, dynamic> data;
  final bool forBuyer;

  /// "২৮৫ কেজি শাহিওয়াল গরু"
  final String subject;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12, color: HaatColors.muted(context));
    final asked = _haatText(data['basis']) == 'ASKING_90_DAYS';
    final updated = _haatText(data['effectiveDate']);
    return HaatSection(
      soft: true,
      children: [
        Text(
          forBuyer
              ? copy.tr('একই ধরনের প্রাণীর দাম', 'Price of similar animals')
              : copy.tr('দাম সহায়ক', 'Price guide'),
          style: TextStyle(fontSize: 13, color: HaatColors.muted(context)),
        ),
        Text(
          copy.tr(
            '${copy.taka(_haatNum(data['min']) ?? 0)} থেকে ${copy.taka(_haatNum(data['max']) ?? 0)}',
            '${copy.taka(_haatNum(data['min']) ?? 0)} to ${copy.taka(_haatNum(data['max']) ?? 0)}',
          ),
          style: TextStyle(
            fontSize: forBuyer ? 16 : 20,
            fontWeight: FontWeight.w700,
            color: HaatColors.ink(context),
          ),
        ),
        if (subject.isNotEmpty)
          Text(
            copy.tr('$subject, আনুমানিক পরিসর', '$subject, estimated range'),
            style: TextStyle(fontSize: 13, color: HaatColors.ink(context)),
          ),
        Text(
          asked
              ? copy.tr(
                  'ভিত্তি: গত ৯০ দিনে বিক্রেতাদের চাওয়া দাম',
                  'Based on asking prices of the last 90 days',
                )
              : copy.tr(
                  'ভিত্তি: অ্যাডমিনের রেফারেন্স দর${updated.isEmpty ? '' : ', হালনাগাদ ${copy.date(updated)}'}',
                  'Based on admin reference prices${updated.isEmpty ? '' : ', updated ${copy.date(updated)}'}',
                ),
          style: muted,
        ),
        if (forBuyer)
          Text(
            copy.tr(
              'আনুমানিক। চূড়ান্ত দাম ক্রেতা ও বিক্রেতা ঠিক করবেন।',
              'An estimate. Buyer and seller decide the final price.',
            ),
            style: muted,
          ),
      ],
    );
  }
}
