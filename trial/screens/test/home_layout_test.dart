import 'dart:convert';

import 'package:aio_home_screens/home_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rows as letters: a dot is a free slot and brackets are a folder. Free slots at the end are left out.
String show(HomeLayout layout) => [
  for (final item in layout.slots)
    switch (item) {
      null => '.',
      AppItem(:final app) => app,
      Folder(:final apps) => '[${apps.join()}]',
    },
].join().replaceFirst(RegExp(r'\.+$'), '');

HomeLayout rows(String apps) => HomeLayout(
  slots: [for (final app in apps.padRight(homeRows * homeColumns, '.').split('')) app == '.' ? null : AppItem(app)],
  library: const [],
);

/// The app list in the same way.
String showLibrary(HomeLayout layout) => show(HomeLayout(slots: layout.library, library: const []));

void main() {
  const x = AppItem('x');

  test('an item takes a free slot, and pushes others towards the nearest free one', () {
    expect(show(rows('ab').place(x, 5)!), 'ab...x');
    expect(show(rows('ab').place(x, 0)!), 'xab');
    expect(show(rows('.abcdefg').place(x, 3)!), 'abcxdefg');
    expect(show(rows('abc').place(const AppItem('a'), 1)!), 'bac');
    expect(rows('abcdefgh').place(x, 0), isNull);
    expect(rows('abcdefgh').placeAnywhere(x), isNull);
    expect(show(rows('abcdefgh').place(const AppItem('a'), 7)!), 'bcdefgha');
  });

  test('apps make a folder together, and a folder of one is that app again', () {
    final made = rows('abc').combine(const AppItem('a'), 1, newId: '1')!;
    expect(show(made), '.[ba]c');
    final more = made.combine(const AppItem('c'), 1, newId: '2')!;
    expect(show(more), '.[bac]');
    expect(show(more.place(const AppItem('a'), 0)!), 'a[bc]');
    expect(show(made.place(const AppItem('b'), 7)!), '.ac....b');
    expect(show(made.removeFromHome(made.slots[1]!)), '..c');
    expect(show(made.place(made.slots[1]!, 6)!), '..c...[ba]');
  });

  test('folders in the app list take apps and give them back', () {
    final made = HomeLayout.empty.gather('a', const AppItem('b'), newId: '1');
    expect(showLibrary(made), '[ba]');
    final more = made.gather('c', made.library.single, newId: '2');
    expect(showLibrary(more), '[bac]');
    expect(showLibrary(more.release('b')), '[ac]');
    expect(showLibrary(made.release('b')), '', reason: 'the other one is between A and Z again');
    expect(showLibrary(more.gather('c', const AppItem('d'), newId: '3')), '[ba][dc]');
  });

  test('sorting by hand keeps every place, also of folders', () {
    const order = [AppItem('c'), AppItem('a'), AppItem('b'), AppItem('d')];
    final sorted = HomeLayout.empty.arrange(const AppItem('c'), order);
    expect(showLibrary(sorted), 'cabd');
    final folder = sorted.gather('d', const AppItem('a'), newId: '1');
    expect(showLibrary(folder), 'c[ad]b', reason: 'a folder comes where the app was');
    expect(showLibrary(folder.release('a')), 'cdb', reason: 'one that is taken out has no place yet');
    expect(showLibrary(folder.arrange(const AppItem('a'), [const AppItem('a'), ...folder.library])), 'acdb');
  });

  test('an app is at home or in the app list, and a folder moves as a whole', () {
    final listed = HomeLayout.empty.gather('b', const AppItem('a'), newId: '1');
    final atHome = listed.place(listed.library.single, 5)!;
    expect((show(atHome), showLibrary(atHome)), ('.....[ab]', ''));
    final back = atHome.removeFromHome(atHome.slots[5]!);
    expect((show(back), showLibrary(back)), ('', '[ab]'));
    final split = listed.place(const AppItem('a'), 0)!;
    expect((show(split), showLibrary(split)), ('a', ''));
  });

  test('a saved layout comes back the same, and without apps that are gone', () {
    final layout = rows('ab')
        .combine(const AppItem('a'), 1, newId: '1')!
        .place(x, 4)!
        .rename('1', 'Work')
        .gather('p', const AppItem('q'), newId: '2');
    final read = HomeLayout.fromJson(layout.toJson());
    expect(read.toJson(), layout.toJson());
    expect(read.folder('1', isAtHome: true)!.name, 'Work');
    expect(show(read.only({'b', 'q'})), '.b');
    expect(read.only({'b', 'q'}).library, isEmpty);
  });

  test('a layout of three rows keeps its apps and folders, and an app only once', () {
    final before = jsonEncode({
      'slots': [
        for (final app in 'abcd'.split('')) {'app': app}, null, {'app': 'f'}, {'app': 'g'}, {'app': 'h'}, //
        {'app': 'i'}, {'app': 'j'}, null, {'id': '1', 'name': 'Work', 'apps': ['k', 'l']},
      ],
      'folders': [{'id': '2', 'name': 'Play', 'apps': ['a', 'm', 'n']}],
    });
    final read = HomeLayout.fromJson(before);
    expect((show(read), showLibrary(read)), ('abcdifgh', '[kl][mn]'));

    const folder = {'id': '1', 'name': 'Work', 'apps': ['k', 'l']};
    final full = jsonEncode({
      'slots': [for (final app in 'abcdefgh'.split('')) {'app': app}, folder],
      'folders': [folder, {'id': '2', 'name': 'Play', 'apps': ['l', 'm', 'n']}],
    });
    expect(showLibrary(HomeLayout.fromJson(full)), '[kl][mn]', reason: 'the list had the same folder');

    for (final homeSlots in [
      [folder],
      [for (final app in 'abcdefgh'.split('')) {'app': app}, folder],
    ]) {
      final read = HomeLayout.fromJson(jsonEncode({
        'slots': homeSlots,
        'folders': [{'id': '1', 'name': 'Work', 'apps': ['k', 'l', 'm', 'n']}],
      }));
      final all = HomeLayout.fromJson(read.removeFromHome(read.slots.first!).toJson());
      final folders = all.library.whereType<Folder>();
      expect(folders.map((each) => each.apps.join()), unorderedEquals(['kl', 'mn']));
      expect(folders.map((each) => each.id).toSet(), hasLength(2), reason: 'each can be opened');
    }
  });
}
