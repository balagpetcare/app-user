import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../main.dart';
import '../../auth/auth_models.dart';
import '../data/shop_api.dart';
import '../data/shop_errors.dart';
import '../models/shop_models.dart';
import '../widgets/shop_ui.dart';

/// The cart lives on the phone: only the variant id and a quantity are kept, never a price. The
/// server's quote is the only thing that says what the basket costs.
class ShopCart extends ChangeNotifier {
  ShopCart(this._preferences);

  static const _key = 'shop.cart.v1';
  static const int maxQuantity = 20;

  final SharedPreferences _preferences;
  List<ShopCartLine> _lines = const [];

  List<ShopCartLine> get lines => List.unmodifiable(_lines);
  int get count => _lines.fold(0, (sum, line) => sum + line.quantity);
  bool get isEmpty => _lines.isEmpty;

  Future<void> load() async {
    final raw = _preferences.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecodeObject(raw) as List? ?? const [];
      _lines = decoded
          .whereType<Map>()
          .map((row) => ShopCartLine.fromJson(Map<String, dynamic>.from(row)))
          .where((line) => line.variantId.isNotEmpty && line.quantity > 0)
          .toList(growable: false);
      notifyListeners();
    } catch (_) {
      // A cart written by an older build is dropped rather than crashing the shop.
      await _preferences.remove(_key);
    }
  }

  int quantityOf(String kind, String variantId) {
    for (final line in _lines) {
      if (line.kind == kind && line.variantId == variantId) {
        return line.quantity;
      }
    }
    return 0;
  }

  bool has(String kind, String variantId) => quantityOf(kind, variantId) > 0;

  Future<void> put({
    required String kind,
    required String variantId,
    required int quantity,
    String? name,
    String? pack,
    String? photo,
  }) async {
    final next = <ShopCartLine>[];
    var placed = false;
    for (final line in _lines) {
      if (line.kind == kind && line.variantId == variantId) {
        placed = true;
        if (quantity > 0) {
          next.add(
            line
                .copyWith(quantity: quantity.clamp(1, maxQuantity))
                .withDetails(name: name, pack: pack, photo: photo),
          );
        }
      } else {
        next.add(line);
      }
    }
    if (!placed && quantity > 0) {
      next.add(
        ShopCartLine(
          kind: kind,
          variantId: variantId,
          quantity: quantity.clamp(1, maxQuantity),
          name: name,
          pack: pack,
          photo: photo,
        ),
      );
    }
    _lines = next;
    await _persist();
  }

  Future<void> add(ShopCartLine line, {int quantity = 1}) => put(
    kind: line.kind,
    variantId: line.variantId,
    quantity: quantityOf(line.kind, line.variantId) + quantity,
    name: line.name,
    pack: line.pack,
    photo: line.photo,
  );

  Future<void> setQuantity(ShopCartLine line, int quantity) => put(
    kind: line.kind,
    variantId: line.variantId,
    quantity: quantity,
    name: line.name,
    pack: line.pack,
    photo: line.photo,
  );

  /// Removing returns the line so the screen can offer undo with the same quantity.
  Future<ShopCartLine?> remove(ShopCartLine line) async {
    ShopCartLine? removed;
    final next = <ShopCartLine>[];
    for (final row in _lines) {
      if (row.kind == line.kind && row.variantId == line.variantId) {
        removed = row;
      } else {
        next.add(row);
      }
    }
    _lines = next;
    await _persist();
    return removed;
  }

  Future<void> restore(ShopCartLine line) async {
    await put(
      kind: line.kind,
      variantId: line.variantId,
      quantity: line.quantity,
      name: line.name,
      pack: line.pack,
      photo: line.photo,
    );
  }

  Future<void> clear() async {
    _lines = const [];
    await _persist();
  }

  Future<void> _persist() async {
    notifyListeners();
    await _preferences.setString(
      _key,
      jsonEncodeObject(_lines.map((line) => line.toJson()).toList()),
    );
  }
}

/// JSON without pulling `dart:convert` into every screen.
String jsonEncodeObject(Object? value) => jsonEncode(value);

Object? jsonDecodeObject(String source) => jsonDecode(source);

extension ShopCartLineDetails on ShopCartLine {
  ShopCartLine withDetails({String? name, String? pack, String? photo}) =>
      ShopCartLine(
        kind: kind,
        variantId: variantId,
        quantity: quantity,
        name: name ?? this.name,
        pack: pack ?? this.pack,
        photo: photo ?? this.photo,
      );
}

/// One asynchronous read a screen renders: loading, data, empty or a readable failure. `refresh`
/// keeps the old data on screen while the new call runs, so a pull-to-refresh never blanks a page.
class ShopLoad<V> extends ChangeNotifier {
  ShopLoad(this._run, {V? initial}) : _value = initial;

  final Future<V> Function() _run;
  V? _value;
  ShopFailure? _failure;
  bool _busy = false;
  bool _loadedOnce = false;
  Future<void>? _inflight;

  V? get value => _value;
  ShopFailure? get failure => _failure;
  bool get busy => _busy;

  /// True only for the first call: later calls show the previous value instead of a skeleton.
  bool get showsSkeleton => _busy && !_loadedOnce && _value == null;

  Future<void> run() {
    final pending = _inflight;
    if (pending != null) return pending;
    final future = _execute();
    _inflight = future;
    return future;
  }

  /// Runs again as soon as the call already in flight has finished. Used when the page learns
  /// mid-flight that the customer is signed in and the first reply came back without their data.
  Future<void> runAfterBusy() async {
    await _inflight;
    await run();
  }

  Future<void> _execute() async {
    _busy = true;
    _failure = null;
    notifyListeners();
    try {
      _value = await _run();
    } catch (error) {
      _failure = ShopFailure.from(error);
    } finally {
      _busy = false;
      _loadedOnce = true;
      _inflight = null;
      notifyListeners();
    }
  }

  void set(V value) {
    _value = value;
    _failure = null;
    _loadedOnce = true;
    notifyListeners();
  }
}

/// The saved items and the "এলে জানাবেন" requests, held once per shop session so every card's heart
/// and every "জানানো হবে" agree the moment one of them is tapped (C5, C6). A change is applied at
/// once and put back if the server refuses.
class ShopWishlist extends ChangeNotifier {
  ShopWishlist(this._source);

  final ShopSource _source;
  final Set<String> _saved = <String>{};
  final Set<String> _alerts = <String>{};
  bool _loaded = false;
  bool _attempted = false;
  Future<void>? _inflight;

  bool get loaded => _loaded;

  static String _key(String kind, String variantId) => '$kind:$variantId';

  bool isSaved(String kind, String variantId) =>
      _saved.contains(_key(kind, variantId));

  bool isAlerted(String kind, String variantId) =>
      _alerts.contains(_key(kind, variantId));

  /// Reads what the server already holds. Called once when the customer is signed in; a guest has
  /// nothing saved, so nothing is asked of the server.
  ///
  /// A card asks on its first build, and there are dozens of cards: the first ask is the only one,
  /// so an offline answer does not turn every rebuild into another request. `force` is for a pull
  /// to refresh.
  Future<void> load({bool force = false}) {
    final pending = _inflight;
    if (pending != null) return pending;
    if (_loaded || (_attempted && !force)) return Future<void>.value();
    _attempted = true;
    final future = _load();
    _inflight = future;
    return future;
  }

  Future<void> _load() async {
    try {
      final items = await _source.wishlist();
      _saved
        ..clear()
        ..addAll(items.map((item) => _key(item.kind, item.variantId)));
      _alerts
        ..clear()
        ..addAll(
          items
              .where((item) => item.alertOn)
              .map((item) => _key(item.kind, item.variantId)),
        );
      _loaded = true;
    } catch (_) {
      // Offline or refused: the hearts start empty and the next tap tries again.
    } finally {
      _inflight = null;
      notifyListeners();
    }
  }

  Future<void> toggleSaved(String kind, String variantId) async {
    final key = _key(kind, variantId);
    final was = _saved.contains(key);
    was ? _saved.remove(key) : _saved.add(key);
    notifyListeners();
    try {
      if (was) {
        await _source.removeWishlist(kind, variantId);
      } else {
        await _source.addWishlist(kind, variantId);
      }
    } catch (_) {
      was ? _saved.add(key) : _saved.remove(key);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setAlert(String kind, String variantId) async {
    final key = _key(kind, variantId);
    if (_alerts.contains(key)) return;
    _alerts.add(key);
    notifyListeners();
    try {
      await _source.addStockAlert(kind, variantId);
    } catch (_) {
      _alerts.remove(key);
      notifyListeners();
      rethrow;
    }
  }
}

/// What every shop screen needs, handed down once by [ShopScope].
class ShopSession {
  ShopSession({
    required this.source,
    required this.app,
    required this.cart,
    this.showOtherSiteNames = true,
  });

  final ShopSource source;
  final AppController app;
  final ShopCart cart;

  /// One wishlist per session: created with the session, so all cards share it.
  late final ShopWishlist wishlist = ShopWishlist(source);

  /// For the row of eight animals the front page always draws.
  static const List<ShopAnimal> fallbackAnimals = [
    ShopAnimal(key: 'cattle', nameBn: 'গরু', nameEn: 'Cattle'),
    ShopAnimal(key: 'goat', nameBn: 'ছাগল', nameEn: 'Goat'),
    ShopAnimal(key: 'chicken', nameBn: 'মুরগি', nameEn: 'Chicken'),
    ShopAnimal(key: 'duck', nameBn: 'হাঁস', nameEn: 'Duck'),
    ShopAnimal(key: 'cat', nameBn: 'বিড়াল', nameEn: 'Cat'),
    ShopAnimal(key: 'dog', nameBn: 'কুকুর', nameEn: 'Dog'),
    ShopAnimal(key: 'rabbit', nameBn: 'খরগোশ', nameEn: 'Rabbit'),
    ShopAnimal(key: 'other', nameBn: 'অন্যান্য', nameEn: 'Other'),
  ];

  /// From the `shop.showOtherSiteNames` setting; the server hides the names when it is off and
  /// this mirrors that so the comparison section is drawn the same way in both.
  final bool showOtherSiteNames;

  bool get bengali => app.language == AppLanguage.bengali;

  ShopText get text => ShopText(bengali);

  AuthUser? get user => app.user;

  bool get signedIn => app.user != null;
}

class ShopScope extends InheritedWidget {
  const ShopScope({required this.session, required super.child, super.key});

  final ShopSession session;

  /// ponytail: a bottom sheet or dialog is built in the root navigator's overlay, which sits above
  /// the shop tab and therefore outside this scope. The last session seen is remembered so those
  /// builders still resolve instead of crashing. Ceiling: one shop session per app (true today); if
  /// two ever run at once, wrap each overlay's content in its own `ShopScope` instead.
  static ShopSession? _last;

  static ShopSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ShopScope>();
    if (scope != null) {
      return _last = scope.session;
    }
    final fallback = _last;
    assert(fallback != null, 'No ShopScope above this shop screen.');
    return fallback!;
  }

  /// For a callback that runs after this build (a button's onPressed), where an inherited lookup
  /// would be unsafe.
  static ShopSession read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<ShopScope>();
    final widget = element?.widget as ShopScope?;
    if (widget != null) {
      return _last = widget.session;
    }
    final fallback = _last;
    assert(fallback != null, 'No ShopScope above this shop screen.');
    return fallback!;
  }

  @override
  bool updateShouldNotify(ShopScope oldWidget) =>
      session != oldWidget.session ||
      session.app.language != oldWidget.session.app.language;
}

/// Draws a [ShopLoad]: a skeleton the first time, the previous data while refreshing, and a
/// readable failure with a retry when nothing arrived. One place, so no screen forgets a state.
class ShopLoadView<V> extends StatelessWidget {
  const ShopLoadView({
    required this.load,
    required this.builder,
    this.text = const ShopText(true),
    this.skeleton,
    this.onRefresh,
    super.key,
  });

  final ShopLoad<V> load;
  final Widget Function(BuildContext context, V value) builder;
  final ShopText text;
  final Widget? skeleton;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: load,
      builder: (context, _) {
        final value = load.value;
        if (load.showsSkeleton) return skeleton ?? ShopSkeletonPage(text: text);
        if (value == null) {
          final failure = load.failure;
          final offline = failure?.recovery == ShopRecovery.offline;
          return ShopErrorView(
            message: failure == null
                ? text('কিছু পাওয়া যায়নি।', 'Nothing to show.')
                : (text.bengali ? failure.bn : failure.en),
            offline: offline,
            onRetry: () => load.run(),
            retryLabel: text('আবার চেষ্টা করুন', 'Try again'),
          );
        }
        final content = builder(context, value);
        if (onRefresh == null) return content;
        return RefreshIndicator(onRefresh: onRefresh!, child: content);
      },
    );
  }
}

/// Runs [action], reports a failure the customer can read, and says whether it went through.
Future<bool> shopGuard(
  BuildContext context,
  Future<void> Function() action, {
  bool popOnSuccess = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final bengali = ShopScope.read(context).bengali;
  try {
    await action();
    return true;
  } catch (error) {
    final failure = ShopFailure.from(error);
    if (!context.mounted) return false;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(bengali ? failure.bn : failure.en),
          behavior: SnackBarBehavior.floating,
        ),
      );
    return false;
  }
}
