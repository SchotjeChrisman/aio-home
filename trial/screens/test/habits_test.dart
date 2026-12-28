import 'package:aio_home_screens/habits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2027);

  test('what is used often and lately comes first, the rest keeps its order', () {
    var habits = Habits.none;
    for (var time = 0; time < 3; time++) {
      habits = habits.after('old', start);
    }
    habits = habits.after('new', start.add(const Duration(days: 28)));
    expect(habits.strongestFirst(['a', 'old', 'b', 'new'], start), ['old', 'new', 'a', 'b']);
    expect(habits.strongestFirst(['a', 'old', 'b', 'new'], start.add(const Duration(days: 28))), ['new', 'old', 'a', 'b']);
  });

  test('habits come back the same, and old ones are forgotten', () {
    final habits = Habits.none.after('a', start).after('b', start.add(const Duration(days: 1)));
    expect(Habits.fromJson(habits.toJson()).toJson(), habits.toJson());
    final later = start.add(const Duration(days: 120));
    expect(habits.after('c', later).ids(later), ['c']);
  });
}
