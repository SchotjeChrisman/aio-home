import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'phone.dart';

/// The app's own icon, fetched once and kept.
class PhoneAppIcon extends StatefulWidget {
  const PhoneAppIcon({super.key, required this.phone, required this.app, required this.size});

  final Phone phone;
  final PhoneApp app;
  final double size;

  @override
  State<PhoneAppIcon> createState() => _PhoneAppIconState();
}

class _PhoneAppIconState extends State<PhoneAppIcon> {
  static final _kept = <String, Future<Uint8List?>>{};

  late final _icon = _kept.putIfAbsent(widget.app.id, () => widget.phone.icon(widget.app));

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: FutureBuilder(
      future: _icon,
      builder: (context, icon) =>
          icon.data == null ? const SizedBox() : Image.memory(icon.data!, gaplessPlayback: true),
    ),
  );
}
