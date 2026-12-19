import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../realtime/voice/widgets/hold_to_talk.dart';

enum _ChatComposerMode { voice, text }

class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.ready,
    required this.recording,
    required this.onMicStart,
    required this.onMicRelease,
    required this.onMicCancel,
    required this.onSendText,
    required this.input,
    required this.maxTextLength,
    this.onInputIntent,
    this.onHint,
    this.voiceHeader,
    this.messageScroll,
    this.onCall,
    this.inCall = false,
    this.tapToRecord = false,
    this.cancelBySlidingUp = false,
    this.canOpenKeyboard = true,
    this.placeholder = '输入英语或中文',
  });

  final bool ready;
  final bool recording;
  final VoidCallback onMicStart;
  final VoidCallback onMicRelease;
  final VoidCallback onMicCancel;
  final ValueChanged<String> onSendText;
  final TextEditingController input;
  final int maxTextLength;
  final VoidCallback? onInputIntent;
  final VoidCallback? onHint;
  final Widget? voiceHeader;
  final ScrollController? messageScroll;
  final VoidCallback? onCall;
  final bool inCall;
  final bool tapToRecord;
  final bool cancelBySlidingUp;
  final bool canOpenKeyboard;
  final String placeholder;

  @override
  ChatComposerState createState() => ChatComposerState();
}

class ChatComposerState extends State<ChatComposer>
    with WidgetsBindingObserver {
  _ChatComposerMode _mode = _ChatComposerMode.voice;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.input.addListener(_refresh);
  }

  @override
  void didUpdateWidget(ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_keyboardRequested &&
        !widget.inCall &&
        !widget.recording &&
        widget.canOpenKeyboard) {
      _keyboardRequested = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => openKeyboard());
    }
    if (oldWidget.input != widget.input) {
      oldWidget.input.removeListener(_refresh);
      widget.input.addListener(_refresh);
    }
  }

  bool _keyboardRequested = false;
  double _keyboardHeight = 0;

  @override
  void didChangeMetrics() {
    // Scaffold consumes the keyboard inset before it reaches its body.
    final height = View.of(context).viewInsets.bottom;
    if (height > _keyboardHeight && _mode == _ChatComposerMode.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final scroll = widget.messageScroll;
        if (scroll != null && scroll.hasClients) {
          scroll.jumpTo(scroll.position.maxScrollExtent);
        }
      });
    }
    _keyboardHeight = height;
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void openKeyboard() {
    if (!mounted || !widget.canOpenKeyboard || widget.recording) return;
    widget.onInputIntent?.call();
    setState(() => _mode = _ChatComposerMode.text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _send() {
    final String text = widget.input.text.trim();
    if (!widget.ready || text.isEmpty) return;
    widget.onSendText(text);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.input.removeListener(_refresh);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      // A fading-out timer must not remain over the newly focused text field.
      layoutBuilder: (current, outgoing) =>
          AnimatedSwitcher.defaultLayoutBuilder(
            current,
            widget.voiceHeader != null && _mode == _ChatComposerMode.text
                ? const []
                : outgoing,
          ),
      child: _mode == _ChatComposerMode.text
          ? _buildTextMode()
          : _buildVoiceMode(),
    ),
  );

  Widget _buildVoiceMode() {
    final bool enabled = widget.ready || widget.recording;
    Widget mic({bool holding = false}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: !enabled
                ? AppColors.surfaceMuted
                : widget.recording
                ? AppColors.coral
                : AppColors.primary,
            boxShadow: AppColors.softShadow,
          ),
          child: Icon(
            widget.recording ? Icons.stop_rounded : Icons.mic_rounded,
            size: 34,
            color: enabled ? Colors.white : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          holding
              ? '松手发送'
              : widget.tapToRecord
              ? (widget.recording ? '点击结束陈述' : '点击开始陈述')
              : (widget.recording ? '松手发送' : '按住说英语'),
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
    return Container(
      key: const ValueKey<String>('chat-voice-composer'),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.voiceHeader case final header?) ...[
            Center(child: header),
            const SizedBox(height: 4),
          ],
          if (widget.inCall)
            Column(
              children: [
                Text(
                  widget.recording ? '正在听 · 停顿后自动发送' : '通话中',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ComposerRoundAction(
                      buttonKey: const ValueKey('call-keyboard'),
                      icon: Icons.keyboard_alt_outlined,
                      label: '键盘',
                      onPressed: () {
                        _keyboardRequested = true;
                        widget.onCall?.call();
                      },
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.coral,
                        minimumSize: const Size(96, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: widget.onCall,
                      icon: const Icon(Icons.call_end_rounded),
                      label: const Text('挂断'),
                    ),
                    _ComposerRoundAction(
                      buttonKey: const ValueKey('call-manual'),
                      icon: Icons.mic_none_rounded,
                      label: '按住说话',
                      onPressed: widget.onCall,
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Center(
                    child: _ComposerRoundAction(
                      buttonKey: const ValueKey<String>(
                        'voice-switch-text-button',
                      ),
                      icon: Icons.keyboard_alt_outlined,
                      label: '键盘',
                      onPressed: widget.recording || !widget.canOpenKeyboard
                          ? null
                          : openKeyboard,
                    ),
                  ),
                ),
                HoldToTalk(
                  key: const ValueKey<String>('voice-mic-button'),
                  enabled: enabled,
                  recording: widget.recording,
                  cancelBySlidingUp: widget.cancelBySlidingUp,
                  onStart: widget.onMicStart,
                  onRelease: widget.onMicRelease,
                  onCancel: widget.onMicCancel,
                  onTap: !widget.tapToRecord
                      ? null
                      : widget.recording
                      ? widget.onMicRelease
                      : widget.onMicStart,
                  holdingChild: widget.tapToRecord ? mic(holding: true) : null,
                  child: mic(),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (widget.onCall != null)
                          _ComposerRoundAction(
                            buttonKey: const ValueKey('voice-call-button'),
                            icon: Icons.call_rounded,
                            label: '通话',
                            onPressed: !widget.ready || widget.recording
                                ? null
                                : widget.onCall,
                          ),
                        _ComposerRoundAction(
                          buttonKey: const ValueKey<String>('chat-hint-button'),
                          icon: Icons.lightbulb_outline_rounded,
                          label: '提示',
                          onPressed: widget.recording ? null : widget.onHint,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTextMode() => Container(
    key: const ValueKey<String>('chat-text-composer'),
    padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: AppColors.outline),
      boxShadow: AppColors.softShadow,
    ),
    child: Row(
      children: <Widget>[
        IconButton(
          key: const ValueKey<String>('voice-switch-mic-button'),
          tooltip: '切换到语音输入',
          onPressed: () {
            _focusNode.unfocus();
            setState(() => _mode = _ChatComposerMode.voice);
          },
          icon: const Icon(Icons.mic_none_rounded),
        ),
        Expanded(
          child: TextField(
            controller: widget.input,
            focusNode: _focusNode,
            enabled: widget.ready,
            onTap: widget.onInputIntent,
            maxLength: widget.maxTextLength,
            minLines: 1,
            maxLines: MediaQuery.sizeOf(context).height < 680 ? 2 : 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: widget.placeholder,
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
          ),
        ),
        IconButton(
          tooltip: 'AI 提示',
          onPressed: widget.onHint,
          icon: const Icon(Icons.lightbulb_outline_rounded),
        ),
        IconButton.filled(
          key: const ValueKey<String>('voice-send-button'),
          tooltip: '发送',
          onPressed: widget.ready && widget.input.text.trim().isNotEmpty
              ? _send
              : null,
          icon: const Icon(Icons.arrow_upward_rounded),
        ),
      ],
    ),
  );
}

class _ComposerRoundAction extends StatelessWidget {
  const _ComposerRoundAction({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      IconButton.filledTonal(
        key: buttonKey,
        onPressed: onPressed,
        icon: Icon(icon),
        style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
      ),
      const SizedBox(height: 4),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}
