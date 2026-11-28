import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'common.dart';
import 'types.dart';

enum StarSize { sm, lg }

/// Accessible star selector (radio-group semantics, arrow-key support).
/// Read-only when [onChanged] is null (then [value] may be fractional, e.g. an average).
class StarRating extends StatefulWidget {
  const StarRating({
    super.key,
    required this.value,
    this.onChanged,
    this.size = StarSize.lg,
    this.enabled = true,
  });

  final num value;
  final ValueChanged<int>? onChanged;
  final StarSize size;
  final bool enabled;

  @override
  State<StarRating> createState() => _StarRatingState();
}

class _StarRatingState extends State<StarRating> {
  final List<FocusNode> _nodes =
      List<FocusNode>.generate(5, (i) => FocusNode(debugLabel: 'star-${i + 1}'));

  @override
  void dispose() {
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  int get _current => math.min(5, math.max(0, widget.value.round()));

  void _move(int to) {
    final int n = math.min(5, math.max(1, to));
    widget.onChanged?.call(n);
    _nodes[n - 1].requestFocus();
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final int v = _current;
    final LogicalKeyboardKey k = event.logicalKey;
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowUp) {
      _move(v + 1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowDown) {
      _move((v == 0 ? 2 : v) - 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _button(int n, int v, double px) {
    return Focus(
      focusNode: _nodes[n - 1],
      canRequestFocus: widget.enabled,
      onKeyEvent: (node, event) => _onKey(event),
      child: Semantics(
        button: true,
        checked: v == n,
        inMutuallyExclusiveGroup: true,
        enabled: widget.enabled,
        label: '$n স্টার — ${ratingLabelsBn[n]}',
        excludeSemantics: true,
        child: InkResponse(
          key: Key('star-$n'),
          canRequestFocus: false,
          radius: 24,
          onTap: widget.enabled
              ? () {
                  widget.onChanged?.call(n);
                  _nodes[n - 1].requestFocus();
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: _StarIcon(filled: n <= v, size: px),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double px = widget.size == StarSize.lg ? 36 : 16;
    final int v = _current;

    // read-only
    if (widget.onChanged == null) {
      return Semantics(
        label: '৫ এর মধ্যে ${widget.value} স্টার',
        image: true,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var n = 1; n <= 5; n++) _StarIcon(filled: n <= v, size: px),
          ],
        ),
      );
    }

    return Opacity(
      opacity: widget.enabled ? 1 : 0.5,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            container: true,
            label: 'রেটিং',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var n = 1; n <= 5; n++) _button(n, v, px),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 20,
            child: Semantics(
              liveRegion: true,
              child: Text(
                v > 0 ? '$v স্টার — ${ratingLabelsBn[v]}' : 'স্টার বেছে নিন',
                style: const TextStyle(fontSize: 13, color: SafetyColors.grey),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StarIcon extends StatelessWidget {
  const _StarIcon({required this.filled, required this.size});

  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      filled ? Icons.star_rounded : Icons.star_border_rounded,
      size: size,
      color: filled ? SafetyColors.amber : SafetyColors.grey300,
    );
  }
}
