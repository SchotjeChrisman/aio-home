import 'phone.dart';

/// The apps of which a word starts with [text], then the ones that only contain it.
List<PhoneApp> findApps(List<PhoneApp> apps, String text) {
  final wanted = text.trim().toLowerCase();
  if (wanted.isEmpty) return const [];
  final starting = <PhoneApp>[];
  final containing = <PhoneApp>[];
  for (final app in apps) {
    final name = app.name.toLowerCase();
    if (name.split(' ').any((word) => word.startsWith(wanted)) || name.startsWith(wanted)) {
      starting.add(app);
    } else if (name.contains(wanted)) {
      containing.add(app);
    }
  }
  return [...starting, ...containing];
}
