part of '../../main.dart';

/// Tells the server which providers a signed-in customer saw, opened or tried to contact, so a partner can see how
/// many people reached their profile. Sent in small groups, and never allowed to disturb the screen it runs on.
class ProviderTraffic {
  ProviderTraffic._(this._api);

  static final _byApi = Expando<ProviderTraffic>();

  static ProviderTraffic of(AuthApi api) =>
      _byApi[api] ??= ProviderTraffic._(api);

  static const _wait = Duration(seconds: 4);
  static const _batch = 100;

  /// Scrolling up and down again is one look, not several.
  static const _sameLook = Duration(minutes: 30);

  final AuthApi _api;
  final _pending = <String, Map<String, String>>{};
  final _seenAt = <String, DateTime>{};
  bool _waiting = false;
  Timer? _timer;

  /// Cards on the open pages. When the last one goes, what is waiting is sent at once.
  int _cards = 0;

  void seen(String kind, String? id) {
    final key = '$kind:$id';
    final last = _seenAt[key];
    final now = DateTime.now();
    if (last != null && now.difference(last) < _sameLook) return;
    _seenAt[key] = now;
    _add(kind, id, 'SEEN');
  }

  void opened(String kind, String? id) => _add(kind, id, 'OPENED');

  void contacted(String kind, String? id) => _add(kind, id, 'CONTACTED');

  void _add(String kind, String? id, String type) {
    if (id == null || id.isEmpty) return;
    _pending['$kind:$id:$type'] = {'kind': kind, 'id': id, 'type': type};
    if (!_waiting) _schedule();
  }

  Future<void> _schedule() async {
    _waiting = true;
    // Guests are not counted, so nothing is kept or sent for them.
    final token = await _api.storage.readAccessToken().catchError((_) => null);
    if (token == null) {
      _pending.clear();
      _waiting = false;
    } else {
      _timer = Timer(_wait, _send);
    }
  }

  void _cardGone() {
    if (--_cards > 0 || _timer == null) return;
    _timer?.cancel();
    _send();
  }

  Future<void> _send() async {
    _timer = null;
    _waiting = false;
    final keys = _pending.keys.take(_batch).toList();
    final events = [for (final key in keys) _pending.remove(key)!];
    if (_pending.isNotEmpty) _schedule();
    try {
      await _api.recordProviderEvents(events);
    } catch (_) {
      // A lost count is not worth an error in front of the customer.
    }
  }
}

/// Counts a provider as seen once their card is really on the screen, not merely built below the fold.
class _SeenProvider extends StatefulWidget {
  const _SeenProvider({
    required this.api,
    required this.kind,
    required this.id,
    required this.child,
  });

  final AuthApi api;
  final String kind;
  final String? id;
  final Widget child;

  @override
  State<_SeenProvider> createState() => _SeenProviderState();
}

class _SeenProviderState extends State<_SeenProvider> {
  final _positions = <ScrollPosition>[];
  late final _traffic = ProviderTraffic.of(widget.api);
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _traffic._cards++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stopListening();
    if (_done) return;
    // A row can sit in a sideways list inside a page that scrolls down.
    var scrollable = Scrollable.maybeOf(context);
    while (scrollable != null) {
      _positions.add(scrollable.position..addListener(_check));
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didUpdateWidget(_SeenProvider old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id && old.kind == widget.kind) return;
    _done = false;
    didChangeDependencies();
  }

  void _check() {
    if (_done || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final middle = box.localToGlobal(box.size.center(Offset.zero));
    if (!(Offset.zero & MediaQuery.sizeOf(context)).contains(middle)) return;
    _done = true;
    _stopListening();
    _traffic.seen(widget.kind, widget.id);
  }

  void _stopListening() {
    for (final position in _positions) {
      position.removeListener(_check);
    }
    _positions.clear();
  }

  @override
  void dispose() {
    _stopListening();
    _traffic._cardGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
