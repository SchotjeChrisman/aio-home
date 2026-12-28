import 'package:flutter/widgets.dart';

import 'aio/components/inputs/search_field.dart';
import 'aio/components/pressable.dart';
import 'aio/design/icons.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'aio/protocol/catalog.g.dart' show SearchFieldProps;
import 'app_icon.dart';
import 'find.dart';
import 'home_layout.dart';
import 'item_tile.dart';
import 'motion.dart';
import 'phone.dart';
import 'stage.dart';

const _iconSize = 40.0;

/// More than this is not found by looking but by typing on.
const _mostApps = 8;

/// Suggests apps and contacts, and finds them once something is typed. What matches nothing is a question for the tiger.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.sheet, required this.onAsked});

  /// Typing starts when it opens.
  final Sheet sheet;

  /// The tiger got a question, and answers on the home screen.
  final VoidCallback onAsked;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _model = HomeScope.readFrom(context);
  final _field = FocusScopeNode();
  late final _scrolling = SheetScrollController(widget.sheet);
  final _icons = <String, GlobalKey>{};
  var _text = '';
  var _apps = const <PhoneApp>[];
  var _contacts = const <PhoneContact>[];

  @override
  void initState() {
    super.initState();
    widget.sheet.addListener(_startTyping);
  }

  void _startTyping() {
    if (!widget.sheet.isOpen) return;
    // AIO's field keeps its focus to itself, so the first thing in here that can be typed in gets it.
    _field.requestFocus();
    _field.nextFocus();
  }

  @override
  void dispose() {
    widget.sheet.removeListener(_startTyping);
    _scrolling.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    setState(() {
      _text = text;
      _apps = findApps(_model.apps.toList(), text);
    });
    final contacts = text.trim().isEmpty ? const <PhoneContact>[] : await _model.phone.contacts(text.trim());
    // An answer to what was typed before comes too late.
    if (mounted && text == _text) setState(() => _contacts = contacts);
  }

  Future<void> _openFirst() async {
    final text = _text.trim();
    if (text.isEmpty) return;
    if (_apps.isNotEmpty) return _openApp(_apps.first);
    final contacts = await _model.phone.contacts(text);
    if (contacts.isNotEmpty) return _model.openContact(contacts.first);
    _ask(text);
  }

  void _ask(String question) {
    _model.phone.askTiger(question);
    widget.onAsked();
  }

  /// Enter can come before the app is drawn; then it opens out of the whole screen.
  Future<void> _openApp(PhoneApp app) =>
      _model.openApp(app, from: placeOf(_icons[app.id]?.currentContext ?? context));

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    final model = HomeScope.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AioSpace.s16),
          child: FocusScope(
            node: _field,
            child: AioSearchField(
              SearchFieldProps(placeholder: 'Search, or ask the tiger', value: _text),
              onChange: _search,
              onSubmit: _openFirst,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scrolling,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (_text.trim().isEmpty) ...[
                _Suggestions(
                  title: 'Suggested apps',
                  tiles: [
                    for (final app in model.suggestedApps(homeColumns))
                      ItemTile(item: AppItem(app.id), onOpen: (place) => _model.openApp(app, from: place)),
                  ],
                ),
                _Suggestions(
                  title: 'Suggested contacts',
                  tiles: [
                    for (final contact in model.suggestedContacts.take(homeColumns))
                      NamedTile(
                        icon: ContactIcon(contact: contact, size: iconSize),
                        name: contact.name,
                        onPress: () => _model.openContact(contact),
                      ),
                  ],
                ),
              ],
              for (final app in _apps.take(_mostApps))
                _Row(
                  leading: PhoneAppIcon(key: _icons.putIfAbsent(app.id, GlobalKey.new), app: app, size: _iconSize),
                  title: app.name,
                  onPress: () => _openApp(app),
                ),
              for (final contact in _contacts)
                _Row(
                  leading: Center(
                    child: AioIcon('person', size: AioSpace.s20, colour: colours.muted),
                  ),
                  title: contact.name,
                  onPress: () => _model.openContact(contact),
                ),
              if (_text.trim().isNotEmpty && _apps.isEmpty && _contacts.isEmpty)
                _Row(
                  leading: Center(
                    child: AioIcon('send', size: AioSpace.s20, colour: colours.muted),
                  ),
                  title: 'Ask the tiger: ${_text.trim()}',
                  onPress: () => _ask(_text.trim()),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One row of tiles, as wide as the rows on the home screen.
class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.title, required this.tiles});

  final String title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AioSpace.s20, AioSpace.s8, AioSpace.s20, 0),
          child: Text(title, style: AioType.s13Regular.copyWith(color: AioTheme.of(context).muted)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AioSpace.s8),
          child: Row(
            children: [
              for (var column = 0; column < homeColumns; column++)
                Expanded(child: SizedBox(height: tileHeight, child: tiles.elementAtOrNull(column))),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, required this.onPress});

  final Widget leading;
  final String title;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return Pressable(
      onPress: onPress,
      semanticLabel: title,
      builder: (context, states) => ColoredBox(
        color: states.contains(WidgetState.pressed) ? colours.tint : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AioSpace.s16, vertical: AioSpace.s10),
          child: Row(
            spacing: AioSpace.s12,
            children: [
              SizedBox.square(dimension: _iconSize, child: leading),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AioType.s14Regular.copyWith(color: colours.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
