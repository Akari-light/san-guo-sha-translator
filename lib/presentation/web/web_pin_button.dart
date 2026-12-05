import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/pin_service.dart';
import 'web_language.dart';
import 'web_style.dart';

class WebPinButton extends StatefulWidget {
  const WebPinButton({
    super.key,
    required this.id,
    required this.type,
    this.artworkLabel,
  });

  final String id;
  final PinType type;

  /// A localized item name for the pin control over gallery artwork.
  final String? artworkLabel;

  @override
  State<WebPinButton> createState() => _WebPinButtonState();
}

class _WebPinButtonState extends State<WebPinButton> {
  final _pins = PinService.instance;
  late final StreamSubscription<PinType> _updates;
  bool? _pinned;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _updates = _pins.changes.listen((type) {
      if (type == widget.type) unawaited(_refresh());
    });
    unawaited(_refresh());
  }

  @override
  void dispose() {
    unawaited(_updates.cancel());
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final pinned = await _pins.isPinned(widget.id, widget.type);
      if (mounted && pinned != _pinned) setState(() => _pinned = pinned);
    } catch (_) {
      if (mounted && _pinned == null) setState(() => _pinned = false);
    }
  }

  Future<void> _toggle() async {
    setState(() => _saving = true);
    try {
      await _pins.toggle(widget.id, widget.type);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: WebLabel('Could not update the pin.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinned = _pinned == true;
    final action = context.tr(pinned ? 'Unpin' : 'Pin to Home');
    final artworkLabel = widget.artworkLabel;
    return IconButton(
      tooltip: artworkLabel == null ? action : '$action · $artworkLabel',
      onPressed: _saving || _pinned == null ? null : _toggle,
      isSelected: pinned,
      icon: const Icon(Icons.push_pin_outlined),
      selectedIcon: const Icon(Icons.push_pin),
      style: artworkLabel == null
          ? null
          : IconButton.styleFrom(
              backgroundColor: const Color(0xe6191919),
              foregroundColor: pinned
                  ? const Color(0xffa8d3f4)
                  : Colors.white,
              side: const BorderSide(color: Colors.white38),
              minimumSize: const Size.square(40),
              visualDensity: VisualDensity.standard,
              padding: const EdgeInsets.all(8),
              iconSize: 19,
            ),
    );
  }
}
