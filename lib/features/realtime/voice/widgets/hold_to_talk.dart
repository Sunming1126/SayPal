import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class HoldToTalk extends StatefulWidget {
  const HoldToTalk({
    required this.enabled,
    required this.onStart,
    required this.onRelease,
    required this.onCancel,
    required this.child,
    this.onTap,
    this.recording = false,
    this.holdingChild,
    this.cancelBySlidingUp = false,
    super.key,
  });

  final bool enabled;
  final VoidCallback onStart;
  final VoidCallback onRelease;
  final VoidCallback onCancel;
  final Widget child;
  final VoidCallback? onTap;
  final bool recording;
  final Widget? holdingChild;
  final bool cancelBySlidingUp;

  @override
  State<HoldToTalk> createState() => _HoldToTalkState();
}

class _HoldToTalkState extends State<HoldToTalk> {
  bool _holding = false;
  int _tapGeneration = 0;

  @override
  void didUpdateWidget(HoldToTalk oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The recording limit or an interruption may finish the turn while the
    // finger is still down. Its eventual release belongs to that old turn.
    if (oldWidget.recording && !widget.recording) {
      _holding = false;
      // A tap to stop may still be pending when the time limit is reached.
      // Retire that recognizer before its tap callback becomes "start".
      if (oldWidget.onTap != null) _tapGeneration++;
    }
  }

  void _finish(VoidCallback callback) {
    if (!mounted || !_holding) return;
    setState(() => _holding = false);
    callback();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      child: Listener(
        onPointerCancel: (_) => _finish(widget.onCancel),
        child: RawGestureDetector(
          key: ValueKey(_tapGeneration),
          behavior: HitTestBehavior.opaque,
          gestures: {
            if (widget.enabled && widget.onTap != null)
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (tap) => tap.onTap = widget.onTap,
                  ),
            if (widget.enabled)
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: Duration(
                        milliseconds: widget.onTap == null ? 80 : 300,
                      ),
                    ),
                    (hold) => hold
                      ..onLongPressStart = (_) {
                        setState(() => _holding = true);
                        if (!widget.recording) widget.onStart();
                      }
                      ..onLongPressEnd = (_) {
                        _finish(widget.onRelease);
                      }
                      ..onLongPressMoveUpdate = (details) {
                        if (widget.cancelBySlidingUp &&
                            details.offsetFromOrigin.dy <= -52) {
                          _finish(widget.onCancel);
                        }
                      },
                  ),
          },
          child: _holding ? widget.holdingChild ?? widget.child : widget.child,
        ),
      ),
    );
  }
}
