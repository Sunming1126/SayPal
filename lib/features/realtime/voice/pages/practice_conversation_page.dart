import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../learning_mode/models/learning_mode.dart';
import '../../../chat/data/practice_hint_repository.dart';
import '../../../chat/widgets/chat_composer.dart';
import '../../../chat/widgets/practice_hint_sheet.dart';
import '../../../scenario/data/roleplay_hint_context.dart';
import '../../../scenario/providers/practice_providers.dart';
import '../../../scenario/providers/recent_practice_provider.dart';
import '../../../vocabulary/widgets/word_lookup_text.dart';

import '../../../../app/voice_chat_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adventure_widgets.dart';
import '../conversation_context.dart';
import '../reply_translations.dart';
import '../voice_conversation_controller.dart';
import '../voice_conversation_providers.dart';
import '../voice_message_player.dart';
import '../widgets/hold_to_talk.dart';
import '../widgets/voice_feedback_widgets.dart';

class PracticeConversationPage extends ConsumerStatefulWidget {
  const PracticeConversationPage({
    required this.context,
    required this.welcome,
    this.beginnerWelcome,
    required this.objectives,
    required this.finishedLabel,
    this.nextRoute,
    this.onCompleted,
    this.showFavorite = true,
    super.key,
  });

  final ConversationContext context;
  final String welcome;
  final String? beginnerWelcome;
  final List<String> objectives;
  final String finishedLabel;
  final String? nextRoute;
  final Future<void> Function()? onCompleted;
  final bool showFavorite;

  @override
  ConsumerState<PracticeConversationPage> createState() =>
      _PracticeConversationPageState();
}

class _PracticeConversationPageState
    extends ConsumerState<PracticeConversationPage>
    with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final _messagePlayer = VoiceMessagePlayer();
  late final _translations = ReplyTranslations(
    translate: (text) => ref.read(rtcVoiceSessionApiProvider).translateReply(text),
    onChanged: () => setState(() {}),
  );
  final _roleplayComposer = GlobalKey<ChatComposerState>();
  bool _allowPop = false;

  bool get _isRoleplay => widget.context.kind == ConversationKind.roleplay ||
      widget.context.kind == ConversationKind.customRoleplay;

  bool get _tracksGoals => !_isRoleplay || widget.context.goalCriteria != null;

  String get _displayTitle {
    final level = widget.context.roleplayLevel;
    return level == null
        ? widget.context.title
        : '${widget.context.title} · ${level.label}';
  }
  Timer? _preparingTimer;
  bool _showPreparing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final practice = widget.context;
      final id = practice.catalogId;
      if (_isRoleplay && id != null && !id.startsWith('video-')) {
        final route = practice.kind == ConversationKind.customRoleplay
            ? '/scenario/roleplay/custom/saved?scene=${Uri.encodeComponent(id)}'
            : practice.roleplayRoute;
        unawaited(ref.read(recentPracticeProvider.notifier).record((
          title: _displayTitle,
          route: route,
          tutoring: false,
        )));
      }
      _connectSilently();
      if (_isRoleplay && ref.read(autoCallProvider)) {
        final controller = ref.read(voiceConversationProvider(widget.context).notifier);
        unawaited(controller.activate(keepConnected: true));
        unawaited(controller.startRecording(continuous: true));
      }
    });
  }

  void _connectSilently() {
    if (!mounted) return;
    setState(() => _showPreparing = false);
    _preparingTimer?.cancel();
    _preparingTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final VoiceChatState state =
          ref.read(voiceConversationProvider(widget.context));
      if (state.phase == VoicePhase.connecting) {
        setState(() => _showPreparing = true);
      }
    });
    unawaited(
      ref.read(voiceConversationProvider(widget.context).notifier).connect(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _messagePlayer.stop();
      unawaited(
        ref.read(voiceConversationProvider(widget.context).notifier).pause(),
      );
    } else if (state == AppLifecycleState.resumed &&
        ref.read(voiceConversationProvider(widget.context)).phase ==
            VoicePhase.offline) {
      _connectSilently();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _translations.clear();
    _messagePlayer.stop(clearCache: true);
    _preparingTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VoiceChatState state =
        ref.watch(voiceConversationProvider(widget.context));
    final VoiceConversationController controller =
        ref.read(voiceConversationProvider(widget.context).notifier);
    ref.listen(
      voiceConversationProvider(widget.context).select(
        (VoiceChatState value) =>
            (value.messages.length, value.isAwaitingFirstReply),
      ),
      (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          if (MediaQuery.disableAnimationsOf(context)) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
            return;
          }
          unawaited(
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            ),
          );
        }
      }),
    );
    ref.listen(
      voiceConversationProvider(widget.context).select(
        (VoiceChatState value) => value.phase,
      ),
      (_, VoicePhase next) {
        if (next == VoicePhase.recording || next == VoicePhase.waiting ||
            next == VoicePhase.offline || next == VoicePhase.playing) {
          _messagePlayer.stop();
        }
        if (next != VoicePhase.connecting && _showPreparing) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _showPreparing = false);
          });
        }
      },
    );
    final bool ready = state.phase == VoicePhase.ready;
    final bool recording =
        state.capturePhase == VoiceCapturePhase.recording ||
        state.capturePhase == VoiceCapturePhase.paused;
    final bool offline = state.phase == VoicePhase.offline;
    final List<VoiceMessage> messages = <VoiceMessage>[
      VoiceMessage(
        id: 'welcome-${widget.context.title}',
        text: controller.sessionContext.learningMode == LearningMode.beginner
            ? widget.beginnerWelcome ?? widget.welcome
            : widget.welcome,
        child: false,
      ),
      ...state.displayMessages,
    ];

    if (_isRoleplay) {
      return _buildRoleplay(
        state: state, controller: controller,
        messages: messages, recording: recording,
        canStart: state.canStartTurn,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.context.title),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => _finish(controller, state),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('结束'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _Goals(
              objectives: widget.objectives,
              completed: state.completedObjectives,
              label: state.progressLabel,
            ),
            if (_showPreparing && state.phase == VoicePhase.connecting)
              const VoiceNoticePill(message: '正在准备对话…'),
            if (state.error.isNotEmpty)
              ChildFriendlyErrorCard(
                message: state.error.contains('麦克风')
                    ? '麦克风还没有打开，请允许后再试一次'
                    : '小蓝暂时没准备好，点这里再试一次',
                onRetry: () => unawaited(_reconnect(controller)),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount:
                    messages.length + (state.isAwaitingFirstReply ? 1 : 0),
                itemBuilder: (BuildContext context, int index) {
                  if (index == messages.length) {
                    return const XiaolanThinkingBubble(
                      key: ValueKey<String>('practice-xiaolan-thinking'),
                    );
                  }
                  final message = messages[index];
                  return _MessageBubble(
                    message: message,
                    ready: ready,
                    translation: _translations.forMessage(message),
                    onReplay: () => controller.replay(message),
                    onTranslation: () => _translations.toggle(message, controller),
                  );
                },
              ),
            ),
            if (recording && state.partial.isNotEmpty)
              VoiceLiveTranscript(text: state.partial),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(
                children: <Widget>[
                  if (!offline)
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: HoldToTalk(
                            key: const ValueKey<String>('voice-mic-button'),
                            enabled: state.canStartTurn || recording,
                            onStart: () =>
                                unawaited(controller.startRecording()),
                            onRelease: () =>
                                unawaited(controller.endRecording()),
                            onCancel: () =>
                                unawaited(controller.cancelRecording()),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: recording
                                    ? AppColors.coral
                                    : AppColors.primary,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  recording ? '松手发送' : '按住说英语',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _input,
                          enabled: ready,
                          maxLength: 300,
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText: '也可以输入英语',
                          ),
                          onSubmitted: ready ? (_) => _send(controller) : null,
                        ),
                      ),
                      IconButton(
                        onPressed: ready ? () => _send(controller) : null,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleplay({
    required VoiceChatState state,
    required VoiceConversationController controller,
    required List<VoiceMessage> messages,
    required bool recording,
    required bool canStart,
  }) {
    final Set<String> favorites =
        ref.watch(roleplayFavoritesProvider).valueOrNull ?? const <String>{};
    final bool custom = widget.context.kind == ConversationKind.customRoleplay;
    final bool favorite = favorites.contains(widget.context.catalogId);
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) unawaited(_confirmExit(controller, state));
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: const Color(0xFFF6F8FC),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              _RoleplayHeader(
                title: _displayTitle,
                muted: state.isMuted,
                onBack: () => unawaited(_confirmExit(controller, state)),
                onMute: () {
                  _messagePlayer.stop();
                  unawaited(controller.toggleMute());
                },
                onFinish: () => unawaited(_finish(controller, state)),
              ),
              if (state.error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChildFriendlyErrorCard(
                    message: friendlyVoiceError(state.error),
                    onRetry: () => unawaited(_reconnect(controller)),
                  ),
                ),
              if (state.error.isEmpty && state.notice.isNotEmpty)
                VoiceNoticePill(message: state.notice),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                  itemCount:
                      messages.length + (state.isAwaitingFirstReply ? 1 : 0),
                  itemBuilder: (BuildContext context, int index) {
                    if (index == messages.length) {
                      return _RoleplayThinkingBubble(
                        onCancel: controller.cancelPendingTurn,
                      );
                    }
                    final VoiceMessage message = messages[index];
                    return _RoleplayMessageBubble(
                      message: message,
                      canReplay: state.canStartTurn && !state.isMuted,
                      translation: _translations.forMessage(message),
                      onReplay: () => unawaited(
                        _messagePlayer.play(context, ref, controller, message),
                      ),
                      onTranslation: () => _translations.toggle(message, controller),
                    );
                  },
                ),
              ),
              if (recording && state.partial.isNotEmpty)
                VoiceLiveTranscript(text: state.partial),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _GlassPill(
                      key: const ValueKey<String>('roleplay-goals-button'),
                      icon: Icons.flag_outlined,
                      label: _tracksGoals
                          ? '目标 ${state.completedObjectives}/${widget.objectives.length}'
                          : '练习目标',
                      onTap: state.continuous ? null : () => _showGoals(state),
                    ),
                    if (widget.showFavorite) ...[
                      const SizedBox(width: 10),
                      _GlassPill(
                        key: const ValueKey<String>('roleplay-favorite-button'),
                        icon: custom || favorite
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: custom
                            ? '已保存'
                            : favorite
                                ? '已收藏'
                                : '收藏',
                        onTap: custom || widget.context.catalogId == null
                            ? null
                            : () => ref
                                .read(roleplayFavoritesProvider.notifier)
                                .toggle(widget.context.catalogId!),
                      ),
                    ],
                  ],
                ),
              ),
              ChatComposer(
                key: _roleplayComposer,
                ready: canStart,
                messageScroll: _scroll,
                inCall: state.continuous,
                onCall: () {
                  _messagePlayer.stop();
                  unawaited(controller.toggleCall());
                },
                recording: recording,
                input: _input,
                onInputIntent: controller.warmUp,
                maxTextLength: 300,
                onHint: state.canStartTurn
                    ? () => _showHint(controller, state, messages)
                    : null,
                onMicStart: () => unawaited(controller.startRecording()),
                onMicRelease: () => unawaited(controller.endRecording()),
                onMicCancel: () => unawaited(controller.cancelRecording()),
                onSendText: (_) => _send(controller),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHint(
    VoiceConversationController controller,
    VoiceChatState state,
    List<VoiceMessage> messages,
  ) {
    _messagePlayer.stop();
    FocusScope.of(context).unfocus();
    final payload = roleplayHintContext(
      controller.sessionContext,
      messages,
      completed: state.completedObjectives,
    );
    unawaited(showPracticeHint(
      context,
      load: ref.read(practiceHintRepositoryProvider).loader(payload),
      input: _input,
      composerKey: _roleplayComposer,
    ));
  }

  Future<void> _showGoals(VoiceChatState state) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (BuildContext context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(widget.context.title,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text('${widget.context.learnerRole} · ${widget.context.aiRole}',
                    style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                Text(widget.context.situation),
                const SizedBox(height: 18),
                if (!_tracksGoals)
                  const Text('下面的目标供你练习后自查。',
                      style: TextStyle(color: AppColors.textSecondary)),
                ...List<Widget>.generate(
                  widget.objectives.length,
                  (int index) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: !_tracksGoals
                        ? Text('${index + 1}.')
                        : Icon(
                            index < state.completedObjectives
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: index < state.completedObjectives
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                    title: Text(widget.objectives[index]),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _confirmExit(
    VoiceConversationController controller,
    VoiceChatState state,
  ) async {
    _messagePlayer.stop();
    final bool active = state.botReady || state.messages.isNotEmpty;
    if (active) {
      final bool? leave = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialog) => AlertDialog(
          title: const Text('结束这次练习？'),
          content: const Text('已完成的练习记录会保留。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('继续练习'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('结束并返回'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    await controller.pause();
    await _leavePage();
  }

  Future<void> _leavePage() async {
    if (!mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  void _send(VoiceConversationController controller) {
    controller.sendText(_input.text);
    _input.clear();
  }

  Future<void> _reconnect(VoiceConversationController controller) async {
    await controller.pause();
    _connectSilently();
  }

  Future<void> _finish(
    VoiceConversationController controller,
    VoiceChatState state,
  ) async {
    _messagePlayer.stop();
    await controller.pause();
    if (!mounted) return;
    final bool? next = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        title: Text(widget.finishedLabel),
        content: Text(
          [
            '这次你开口或发送了 ${state.spokenTurns} 次。',
            if (_tracksGoals)
              '完成目标：${state.completedObjectives}/${widget.objectives.length}',
            '继续保持开口练习吧！',
          ].join('\n'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('完成'),
          ),
          if (widget.nextRoute != null)
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('进入下一步'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (_tracksGoals &&
        state.completedObjectives >= widget.objectives.length &&
        widget.onCompleted != null) {
      await widget.onCompleted!();
      if (!mounted) return;
    }
    if (next == true && widget.nextRoute != null) {
      context.pushReplacement(widget.nextRoute!);
    } else {
      if (_isRoleplay) {
        await _leavePage();
      } else {
        Navigator.of(context).pop();
      }
    }
  }
}

class _RoleplayHeader extends StatelessWidget {
  const _RoleplayHeader({
    required this.title,
    required this.muted,
    required this.onBack,
    required this.onMute,
    required this.onFinish,
  });
  final String title;
  final bool muted;
  final VoidCallback onBack;
  final VoidCallback onMute;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
        child: SizedBox(
          height: 54,
          child: Row(
            children: <Widget>[
              GlassIconButton(
                key: const ValueKey<String>('roleplay-back-button'),
                size: 46,
                iconSize: 23,
                useOwnLayer: true,
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      key: const ValueKey<String>('roleplay-avatar-placeholder'),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: AppColors.outline),
                        boxShadow: AppColors.softShadow,
                      ),
                      child: const Icon(Icons.person_outline_rounded,
                          size: 21, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        title,
                        key: const ValueKey<String>('roleplay-scene-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              GlassIconButton(
                key: const ValueKey<String>('roleplay-mute-button'),
                size: 46,
                iconSize: 23,
                useOwnLayer: true,
                onPressed: onMute,
                icon: Icon(muted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded),
              ),
              const SizedBox(width: 6),
              GlassIconButton(
                key: const ValueKey<String>('roleplay-finish-button'),
                size: 46,
                iconSize: 23,
                useOwnLayer: true,
                onPressed: onFinish,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      );
}

class _RoleplayMessageBubble extends StatelessWidget {
  const _RoleplayMessageBubble({
    required this.message,
    required this.canReplay,
    required this.translation,
    required this.onReplay,
    required this.onTranslation,
  });
  final VoiceMessage message;
  final bool canReplay;
  final ReplyTranslation translation;
  final VoidCallback onReplay;
  final VoidCallback onTranslation;

  @override
  Widget build(BuildContext context) => Align(
        alignment: message.child ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          key: ValueKey<String>('practice-message-${message.displayId}'),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width *
                (message.child ? .78 : .76),
          ),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: message.child ? Colors.white : const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(22),
              topRight: const Radius.circular(22),
              bottomLeft: Radius.circular(message.child ? 22 : 7),
              bottomRight: Radius.circular(message.child ? 7 : 22),
            ),
            border: Border.all(color: AppColors.outline),
            boxShadow: AppColors.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (message.isProvisional) const VoiceTranscribingLabel(),
              WordLookupText(
                message.text,
                source: '情景扮演',
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.35,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (translation.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(translation.text,
                      style: const TextStyle(color: AppColors.textSecondary)),
                ),
              if (!message.child)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton.filled(
                        key: ValueKey<String>(
                            'practice-translation-${message.id}'),
                        tooltip: translation.tooltip,
                        onPressed: onTranslation,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(40, 40),
                        ),
                        icon: const Icon(Icons.translate_rounded, size: 20),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        key: ValueKey<String>('practice-replay-${message.id}'),
                        tooltip: '再听一次',
                        onPressed: canReplay ? onReplay : null,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.textPrimary,
                          minimumSize: const Size(40, 40),
                        ),
                        icon: const Icon(Icons.volume_up_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

class _RoleplayThinkingBubble extends StatelessWidget {
  const _RoleplayThinkingBubble({required this.onCancel});
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey<String>('practice-roleplay-thinking'),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              const Text('正在回复…'),
              TextButton(onPressed: onCancel, child: const Text('取消')),
            ],
          ),
        ),
      );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white),
              boxShadow: AppColors.softShadow,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 19, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.ready,
    required this.translation,
    required this.onReplay,
    required this.onTranslation,
  });
  final VoiceMessage message;
  final bool ready;
  final ReplyTranslation translation;
  final VoidCallback onReplay, onTranslation;

  @override
  Widget build(BuildContext context) => Align(
        alignment: message.child ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            if (!message.child) ...<Widget>[
              const XiaolanAvatar(size: 36),
              const SizedBox(width: 8),
            ],
            Flexible(
                child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              constraints: const BoxConstraints(maxWidth: 520),
              decoration: BoxDecoration(
                color: message.child ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE0E5F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (message.isProvisional)
                    const VoiceTranscribingLabel(color: Colors.white70),
                  Text(
                    message.text,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.35,
                      color:
                          message.child ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  if (translation.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(translation.text,
                          style:
                              const TextStyle(color: AppColors.textSecondary)),
                    ),
                  if (!message.child)
                    Wrap(
                      spacing: 4,
                      children: <Widget>[
                        if (message.audio != null)
                          TextButton.icon(
                            onPressed: ready ? onReplay : null,
                            icon:
                                const Icon(Icons.volume_up_outlined, size: 18),
                            label: const Text('再听一次'),
                          ),
                        if (message.text.trim().isNotEmpty)
                          TextButton.icon(
                            onPressed: onTranslation,
                            icon: const Icon(Icons.translate, size: 18),
                            label: Text(translation.tooltip),
                          ),
                      ],
                    ),
                ],
              ),
            )),
          ],
        ),
      );
}

class _Goals extends StatelessWidget {
  const _Goals(
      {required this.objectives, required this.completed, required this.label});
  final List<String> objectives;
  final int completed;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE0E5F0)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(children: <Widget>[
                const Text('本次小目标',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('$completed/${objectives.length}',
                    style: const TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w800)),
              ]),
              if (label.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(label,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12))),
              const SizedBox(height: 6),
              ...List<Widget>.generate(
                objectives.length,
                (int index) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: <Widget>[
                    Icon(
                        index < completed
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: index < completed
                            ? AppColors.success
                            : AppColors.outline,
                        size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(objectives[index],
                            style: const TextStyle(fontSize: 13))),
                  ]),
                ),
              ),
            ]),
      );
}
