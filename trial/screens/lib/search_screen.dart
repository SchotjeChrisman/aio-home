import 'package:flutter/widgets.dart';

import 'aio/components/inputs/search_field.dart';
import 'aio/components/pressable.dart';
import 'aio/design/icons.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'aio/protocol/catalog.g.dart' show SearchFieldProps;
import 'app_icon.dart';
import 'find.dart';
import 'phone.dart';

const _iconSize = 32.0;

/// Finds apps, then contacts. What matches nothing is a question for the tiger.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.phone, required this.apps});

  final Phone phone;
  final List<PhoneApp> apps;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _field = FocusScopeNode();
  var _text = '';
  var _apps = const <PhoneApp>[];
  var _contacts = const <PhoneContact>[];

  @override
  void initState() {
    super.initState();
    // AIO's field keeps its focus to itself, so the first thing in here that can be typed in gets it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _field.requestFocus();
      _field.nextFocus();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    setState(() {
      _text = text;
      _apps = findApps(widget.apps, text);
    });
    final contacts = text.trim().isEmpty ? const <PhoneContact>[] : await widget.phone.contacts(text.trim());
    // An answer to what was typed before comes too late.
    if (mounted && text == _text) setState(() => _contacts = contacts);
  }

  Future<void> _openFirst() async {
    final text = _text.trim();
    if (text.isEmpty) return;
    if (_apps.isNotEmpty) return widget.phone.openApp(_apps.first);
    final contacts = await widget.phone.contacts(text);
    if (contacts.isNotEmpty) return widget.phone.openContact(contacts.first);
    await widget.phone.askTiger(text);
  }

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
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
            padding: EdgeInsets.zero,
            children: [
              for (final app in _apps)
                _Row(
                  leading: PhoneAppIcon(key: ValueKey(app.id), phone: widget.phone, app: app, size: _iconSize),
                  title: app.name,
                  onPress: () => widget.phone.openApp(app),
                ),
              for (final contact in _contacts)
                _Row(
                  leading: Center(
                    child: AioIcon('person', size: AioSpace.s20, colour: colours.muted),
                  ),
                  title: contact.name,
                  onPress: () => widget.phone.openContact(contact),
                ),
              if (_text.trim().isNotEmpty && _apps.isEmpty && _contacts.isEmpty)
                _Row(
                  leading: Center(
                    child: AioIcon('send', size: AioSpace.s20, colour: colours.muted),
                  ),
                  title: 'Ask the tiger: ${_text.trim()}',
                  onPress: () => widget.phone.askTiger(_text.trim()),
                ),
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
