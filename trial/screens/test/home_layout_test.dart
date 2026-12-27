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
  folders: const [],
);

void main() {
  const x = AppItem('x');

  test('an item takes a free slot, and pushes others towards the nearest free one', () {
    expect(show(rows('ab').place(x, 5)!), 'ab...x');
    expect(show(rows('ab').place(x, 0)!), 'xab');
    expect(show(rows('.abcdefg').place(x, 3)!), 'abcxdefg');
    expect(show(rows('abc').place(const AppItem('a'), 1)!), 'bac');
    expect(rows('abcdefghijkl').place(x, 0), isNull);
    expect(rows('abcdefghijkl').placeAnywhere(x), isNull);
    expect(show(rows('abcdefghijkl').place(const AppItem('a'), 11)!), 'bcdefghijkla');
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
    expect(made.folders.single.apps, ['b', 'a']);
    final more = made.gather('c', made.folders.single, newId: '2');
    expect(more.folders.single.apps, ['b', 'a', 'c']);
    expect(more.release('b').folders.single.apps, ['a', 'c']);
    expect(made.release('b').folders, isEmpty);
    expect(more.gather('c', const AppItem('d'), newId: '3').folders.map((folder) => folder.apps), [
      ['b', 'a'],
      ['d', 'c'],
    ]);
  });

  test('a folder of the app list is in the rows once, also after it changed there', () {
    final listed = HomeLayout.empty.gather('b', const AppItem('a'), newId: '1');
    final folder = listed.folders.single;
    final changed = listed
        .place(folder, 0)!
        .combine(const AppItem('c'), 0, newId: '2')!
        .combine(const AppItem('d'), 0, newId: '3')!;
    expect(show(changed), '[abcd]');
    expect(show(changed.place(folder, 0)!), '[ab]');
    expect(show(changed.place(folder, 5)!), '.....[ab]');
    expect(show(changed.placeAnywhere(folder)!), '[ab]');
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
    expect(HomeLayout.fromJson('{"slots":[null,{"app":"a"}],"folders":[]}').slots, hasLength(12), reason: 'it was saved with fewer rows');
    expect(show(read.only({'b', 'q'})), '.b');
    expect(read.only({'b', 'q'}).folders, isEmpty);
  });
}
