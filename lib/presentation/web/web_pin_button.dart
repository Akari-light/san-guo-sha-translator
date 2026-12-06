import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/pin_service.dart';
import 'web_language.dart';
import 'web_style.dart';

final _webPins = _WebPinSelections();

class _WebPinSelections {
  _WebPinSelections() {
    _service.changes.listen((type) => unawaited(_refresh(type)));
  }

  final _service = PinService.instance;
  final _ids = {
    for (final type in PinType.values) type: ValueNotifier<Set<String>?>(null),
  };
  final _reads = <PinType, Future<void>>{};

  ValueNotifier<Set<String>?> ids(PinType type) => _ids[type]!;

  void ensureLoaded(PinType type) {
    if (ids(type).value == null && !_reads.containsKey(type)) {
      unawaited(_refresh(type));
    }
  }

  Future<void> _refresh(PinType type) {
    final notifier = ids(type);
    late final Future<void> pending;
    pending = _service.getPinnedIds(type).then<void>((saved) {
      if (identical(_reads[type], pending)) notifier.value = saved.toSet();
    }, onError: (Object _) {
      if (identical(_reads[type], pending)) notifier.value ??= const {};
    }).whenComplete(() {
      if (identical(_reads[type], pending)) _reads.remove(type);
    });
    return _reads[type] = pending;
  }
}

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
  bool? _pinned;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(WebPinButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type) {
      _webPins.ids(oldWidget.type).removeListener(_refresh);
      _listen();
    } else if (oldWidget.id != widget.id) {
      _pinned = _webPins.ids(widget.type).value?.contains(widget.id);
    }
  }

  void _listen() {
    final ids = _webPins.ids(widget.type);
    _pinned = ids.value?.contains(widget.id);
    ids.addListener(_refresh);
    _webPins.ensureLoaded(widget.type);
  }

  @override
  void dispose() {
    _webPins.ids(widget.type).removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    final pinned = _webPins.ids(widget.type).value?.contains(widget.id);
    if (pinned != _pinned) setState(() => _pinned = pinned);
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

  Widget _icon(IconData icon, {bool filled = false}) {
    if (!filled && widget.artworkLabel == null) return Icon(icon);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: filled ? const Color(0xfff0bc62) : const Color(0x99191919),
        border: filled ? Border.all(color: Colors.black38) : null,
        borderRadius: BorderRadius.circular(6),
      ),
      child: SizedBox.square(
        dimension: 24,
        child: Center(
          child: Icon(
            icon,
            size: 15,
            color: filled ? const Color(0xff2e2115) : Colors.white,
          ),
        ),
      ),
    );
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
      icon: _icon(Icons.push_pin_outlined),
      selectedIcon: _icon(Icons.push_pin, filled: true),
      style: artworkLabel == null
          ? null
          : IconButton.styleFrom(
              backgroundColor: Colors.transparent,
              hoverColor: Colors.white12,
              focusColor: Colors.white30,
              highlightColor: Colors.white24,
              fixedSize: const Size.square(44),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.standard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
    );
  }
}
