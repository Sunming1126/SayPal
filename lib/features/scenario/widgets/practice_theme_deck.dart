import 'package:flutter/material.dart';

class PracticeThemeDeck extends StatefulWidget {
  const PracticeThemeDeck({
    required this.count,
    required this.index,
    required this.buildCard,
    required this.onChanged,
    super.key,
  });

  final int count, index;
  final IndexedWidgetBuilder buildCard;
  final ValueChanged<int> onChanged;

  @override
  State<PracticeThemeDeck> createState() => _PracticeThemeDeckState();
}

class _PracticeThemeDeckState extends State<PracticeThemeDeck>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this);
  Offset _offset = Offset.zero;
  int _direction = 1;
  double _flight = 0;

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    if (_motion.isAnimating) return;
    setState(() {
      _offset += details.delta;
      if (_offset.dy.abs() > 6) _direction = _offset.dy < 0 ? 1 : -1;
    });
  }

  Future<void> _release(Offset velocity, {bool cancelled = false}) async {
    if (_motion.isAnimating) return;
    final fast = velocity.distance > 700;
    final dismiss = !cancelled && (fast || _offset.distance > 88);
    final vector = fast ? velocity : _offset;
    final from = _offset;
    final initialLift = (from.distance / 145).clamp(0.0, 1.0) * .75;
    final to = dismiss
        ? vector /
              vector.distance *
              (MediaQuery.sizeOf(context).longestSide + 240)
        : Offset.zero;
    if (dismiss && vector.dy.abs() > 10) _direction = vector.dy < 0 ? 1 : -1;
    final next = (widget.index + _direction) % widget.count;
    void tick() {
      final t = _motion.value;
      setState(() {
        _offset = Offset.lerp(
          from,
          to,
          (dismiss ? Curves.easeInCubic : Curves.easeOutBack).transform(t),
        )!;
        _flight = dismiss ? initialLift + (1 - initialLift) * t : 0;
      });
    }

    _motion.addListener(tick);
    try {
      _motion.duration = Duration(milliseconds: dismiss ? 240 : 360);
      await _motion.forward(from: 0).orCancel;
      if (!mounted) return;
      if (dismiss) widget.onChanged(next);
      setState(() {
        _offset = Offset.zero;
        _flight = 0;
      });
    } on TickerCanceled {
      // Leaving the library can interrupt the animation.
    } finally {
      if (mounted) _motion.removeListener(tick);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count == 1) return widget.buildCard(context, widget.index);
    final progress = (_offset.distance / 145).clamp(0.0, 1.0);
    final lift = _motion.isAnimating && _flight > 0 ? _flight : progress * .75;
    return GestureDetector(
      onVerticalDragUpdate: _drag,
      onVerticalDragEnd: (details) =>
          _release(details.velocity.pixelsPerSecond),
      onVerticalDragCancel: () => _release(Offset.zero, cancelled: true),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: ExcludeSemantics(
              child: Transform.translate(
                offset: Offset(0, 11 * (1 - lift)),
                child: Transform.scale(
                  scale: .95 + .05 * lift,
                  child: widget.buildCard(
                    context,
                    (widget.index + _direction) % widget.count,
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: _offset,
            child: Transform.rotate(
              angle: ((_offset.dx + _offset.dy * .24) / 420).clamp(-.32, .32),
              child: IgnorePointer(
                ignoring: _motion.isAnimating,
                child: widget.buildCard(context, widget.index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
