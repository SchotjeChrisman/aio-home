import 'dart:convert';
import 'dart:math';

/// How fast a habit fades: after this time without use it counts half.
const _halfLife = Duration(days: 14);

/// Weaker than this it is forgotten; one use lasts about three months.
const _weakest = 0.01;

/// How often, and how lately, each app or contact was opened from here. It stays on the phone.
class Habits {
  const Habits(this._uses);

  factory Habits.fromJson(String text) => Habits({
    for (final MapEntry(:key, :value) in (jsonDecode(text) as Map<String, Object?>).entries)
      if (value case [final num strength, final int time])
        key: (strength: strength.toDouble(), time: DateTime.fromMillisecondsSinceEpoch(time)),
  });

  static const none = Habits({});

  /// By the name of an app or contact: its strength at the time it was last used.
  final Map<String, ({double strength, DateTime time})> _uses;

  String toJson() => jsonEncode({
    for (final MapEntry(:key, :value) in _uses.entries) key: [value.strength, value.time.millisecondsSinceEpoch],
  });

  double strength(String id, DateTime now) {
    final use = _uses[id];
    if (use == null) return 0;
    // A clock can be set back.
    final passed = max(0, now.difference(use.time).inMinutes);
    return use.strength * pow(0.5, passed / _halfLife.inMinutes);
  }

  Habits after(String id, DateTime now) => Habits({
    for (final MapEntry(:key, :value) in _uses.entries)
      if (strength(key, now) >= _weakest) key: value,
    id: (strength: strength(id, now) + 1, time: now),
  });

  /// The strongest first; equals keep their order.
  List<String> strongestFirst(Iterable<String> ids, DateTime now) {
    final ranked = [for (final (place, id) in ids.indexed) (id: id, place: place, strength: strength(id, now))]
      ..sort((a, b) => a.strength == b.strength ? a.place.compareTo(b.place) : b.strength.compareTo(a.strength));
    return [for (final each in ranked) each.id];
  }

  /// Everything that has a habit, the strongest first.
  List<String> ids(DateTime now) => strongestFirst(_uses.keys, now);
}
