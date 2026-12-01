import 'package:flutter/gestures.dart';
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
  double _promotion = 0;
  bool _dismissed = false;

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    if (_motion.isAnimating) return;
    setState(() {
      _offset += details.delta;
      _promotion = (_offset.distance / 145).clamp(0.0, 1.0) * .65;
    });
  }

  Future<void> _release(Offset velocity, {bool cancelled = false}) async {
    if (_motion.isAnimating || (cancelled && _offset == Offset.zero)) return;
    final fast = velocity.distance > 700;
    final dismiss = !cancelled && (fast || _offset.distance > 88);
    final from = _offset;
    final initialPromotion = _promotion;
    final vector =
        fast &&
            (from.distance < 12 ||
                from.dx * velocity.dx + from.dy * velocity.dy < 0)
        ? velocity
        : from;
    final to = dismiss
        ? vector /
              vector.distance *
              (MediaQuery.sizeOf(context).longestSide + 240)
        : Offset.zero;

    _dismissed = dismiss;
    void tick() {
      final time = _motion.value;
      final movement = (dismiss ? Curves.easeInQuad : Curves.easeOutBack)
          .transform(time);
      final progress = Curves.easeOutCubic.transform(time);
      setState(() {
        _offset = Offset.lerp(from, to, movement)!;
        _promotion =
            initialPromotion +
            ((dismiss ? 1 : 0) - initialPromotion) * progress;
      });
    }

    _motion.addListener(tick);
    try {
      _motion.duration = Duration(milliseconds: dismiss ? 330 : 360);
      await _motion.forward(from: 0).orCancel;
      if (!mounted) return;
      if (dismiss) widget.onChanged((widget.index + 1) % widget.count);
      setState(() {
        _offset = Offset.zero;
        _promotion = 0;
        _dismissed = false;
      });
    } on TickerCanceled {
      // Leaving the library can interrupt the animation.
    } finally {
      if (mounted) _motion.removeListener(tick);
    }
  }

  Widget _layer(BuildContext context, int depth, {double opacity = 1}) {
    final position = depth - _promotion;
    final index = (widget.index + depth) % widget.count;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, 15 * position),
            child: Transform.scale(
              scale: 1 - .05 * position,
              child: _card(context, index),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, int index) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      boxShadow: const [
        BoxShadow(
          color: Color(0x240F2346),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: widget.buildCard(context, index),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.count == 1) return widget.buildCard(context, widget.index);
    final lastVisibleDepth = widget.count >= 3 ? 2 : 1;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: (details) =>
          _release(details.velocity.pixelsPerSecond),
      onHorizontalDragCancel: () => _release(Offset.zero, cancelled: true),
      onVerticalDragUpdate: _drag,
      onVerticalDragEnd: (details) =>
          _release(details.velocity.pixelsPerSecond),
      onVerticalDragCancel: () => _release(Offset.zero, cancelled: true),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          if (_dismissed)
            _layer(
              context,
              lastVisibleDepth + 1,
              opacity: ((_promotion - .35) / .65).clamp(0.0, 1.0),
            ),
          for (var depth = lastVisibleDepth; depth >= 1; depth--)
            _layer(context, depth),
          Transform.translate(
            offset: _offset,
            child: Transform.rotate(
              angle: ((_offset.dx + _offset.dy * .24) / 420).clamp(-.32, .32),
              child: IgnorePointer(
                ignoring: _motion.isAnimating,
                child: _card(context, widget.index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
