import 'dart:async';
import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../app/voice_chat_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/adventure_widgets.dart'
    show ChildFriendlyErrorCard;
import '../../learning_mode/providers/learning_mode_providers.dart';
import '../widgets/chat_composer.dart';
import '../../realtime/voice/reply_translations.dart';
import '../../realtime/voice/voice_message_player.dart';
import '../../realtime/voice/widgets/voice_feedback_widgets.dart';
import '../widgets/chat_message_bubble.dart';
import '../models/chat_session.dart';
import '../providers/chat_session_providers.dart';
import '../voice/voice_chat_controller.dart';
import '../voice/voice_chat_providers.dart';
import '../data/free_chat_topics.dart';
import '../data/practice_hint_repository.dart';
import '../widgets/free_chat_topic_picker.dart';
import '../widgets/free_chat_translation_sheet.dart';
import '../widgets/practice_hint_sheet.dart';

class VoiceChatPage extends ConsumerWidget {
  const VoiceChatPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _VoiceChatSession(key: ValueKey(ref.watch(chatStorageKeyProvider)));
}

class _VoiceChatSession extends ConsumerStatefulWidget {
  const _VoiceChatSession({required super.key});

  @override
  ConsumerState<_VoiceChatSession> createState() => _VoiceChatPageState();
}

class _VoiceChatPageState extends ConsumerState<_VoiceChatSession>
    with WidgetsBindingObserver {
  static const VoiceMessage _welcomeMessage = VoiceMessage(
    id: 'local-welcome',
    text: 'Hi! What would you like to talk about?',
    translation: '嗨！你今天想聊点什么？',
    child: false,
  );
  final TextEditingController _input = TextEditingController();
  final _composerKey = GlobalKey<ChatComposerState>();
  final _messagePlayer = VoiceMessagePlayer();
  bool _changingSession = false;
  final ScrollController _scroll = ScrollController();
  late final _translations = ReplyTranslations(
    translate: (text) => ref.read(rtcVoiceSessionApiProvider).translateReply(text),
    onChanged: () => setState(() {}),
  );
  late String _currentSessionId;
  late DateTime _sessionCreatedAt;
  String? _lastTopicQuestion;

  @override
  void initState() {
    super.initState();
    _beginLocalSession();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(voiceChatProvider.notifier);
      unawaited(controller.activate(keepConnected: rtcChatEnabled));
      if (ref.read(autoCallProvider)) {
        unawaited(controller.startRecording(continuous: true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(voiceChatProvider.notifier).setForeground(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _messagePlayer.stop();
      ref.read(voiceChatProvider.notifier).setForeground(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _translations.clear();
    _messagePlayer.stop(clearCache: true);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VoiceChatState state = ref.watch(voiceChatProvider);
    final VoiceChatController controller = ref.read(voiceChatProvider.notifier);
    final mode = ref.watch(learningModeProvider).valueOrNull;
    ref.listen(voiceChatProvider.select((value) =>
        value.isAwaitingFirstReply ? '' : value.unsentText), (_, text) {
      if (!_changingSession && text.isNotEmpty && _input.text.isEmpty) {
        _input.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    });
    ref.listen(
      voiceChatProvider.select(
        (VoiceChatState value) =>
            (value.messages.length, value.isAwaitingFirstReply),
      ),
      (_, _) => _scrollToLatest(),
    );
    ref.listen(
      voiceChatProvider.select((VoiceChatState value) => value.messages),
      (_, List<VoiceMessage> messages) {
        if (!_changingSession && messages.isNotEmpty) {
          unawaited(_saveSession(messages));
        }
      },
    );
    final bool recording = state.capturePhase == VoiceCapturePhase.recording ||
        state.capturePhase == VoiceCapturePhase.paused;
    final bool canStart = recording || state.canStartTurn;
    final bool failed = state.error.isNotEmpty;
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final List<VoiceMessage> messages = <VoiceMessage>[
      _welcomeMessage,
      ...state.displayMessages,
    ];

    final page = Scaffold(
      backgroundColor: const Color(0xFFF7FAFF),
      body: Column(
        children: <Widget>[
          _ChatHeader(
            onHistory: state.continuous ? null : _showSessionPanel,
            muted: state.isMuted,
            onMute: () {
              _messagePlayer.stop();
              unawaited(controller.toggleMute());
            },
          ),
          if (failed)
            ChildFriendlyErrorCard(
              message: state.unsentText.isEmpty
                  ? friendlyVoiceError(state.error)
                  : '暂时没有收到回复，输入的文字已保留。',
              onRetry: () {
                if (state.unsentText.isNotEmpty && _input.text.trim().isNotEmpty) {
                  _send(controller);
                } else {
                  unawaited(_reconnect(controller));
                }
              },
            ),
          if (!failed && state.notice.isNotEmpty)
            VoiceNoticePill(message: state.notice),
          Expanded(
            child: ListView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              children: <Widget>[
                for (final VoiceMessage message in messages)
                  ChatMessageBubble(
                    key: ValueKey<String>('animated-${message.displayId}'),
                    message: message,
                    canReplay: state.canStartTurn && !state.isMuted,
                    canFetchAudio: true,
                    translation: _translations.forMessage(message),
                    onReplay: () => unawaited(
                      _messagePlayer.play(context, ref, controller, message),
                    ),
                    onTranslation: () => _translations.toggle(message, controller),
                  ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) =>
                          FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, .08),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: state.isAwaitingFirstReply
                      ? XiaolanThinkingBubble(
                          key: const ValueKey<String>('ai-thinking'),
                          onCancel: controller.cancelPendingTurn,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          if (recording && state.partial.isNotEmpty)
            VoiceLiveTranscript(text: state.partial),
          if (!keyboardOpen)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(spacing: 8, children: [
                ActionChip(
                  avatar: const Icon(Icons.forum_outlined, size: 16),
                  label: const Text('选择话题'),
                  onPressed: !state.canStartTurn ? null : () async {
                    final topic = await pickFreeChatTopic(
                      context,
                      mode: mode ?? controller.sessionContext.learningMode,
                    );
                    if (mounted && topic != null) _askTopic(controller, topic);
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.shuffle_rounded, size: 16),
                  label: const Text('随机话题'),
                  onPressed: !state.canStartTurn ? null : () => _askTopic(
                    controller,
                    randomFreeChatTopic(
                      mode: mode ?? controller.sessionContext.learningMode,
                      excludingQuestion: _lastTopicQuestion,
                    ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.translate_rounded, size: 16),
                  label: const Text('翻译'),
                  onPressed: recording || state.continuous ? null : () => showFreeChatTranslation(context),
                ),
              ]),
            ),
          KeyedSubtree(
            key: const ValueKey<String>('free-chat-composer'),
            child: ChatComposer(
              key: _composerKey,
              ready: canStart,
              messageScroll: _scroll,
              inCall: state.continuous,
              onCall: () {
                _messagePlayer.stop();
                unawaited(controller.toggleCall());
              },
              recording: recording,
              input: _input,
              maxTextLength: 1000,
              onInputIntent: controller.warmUp,
              onHint: state.canStartTurn ? () => _showHint(state) : null,
              onMicStart: () {
                _messagePlayer.stop();
                unawaited(controller.startRecording());
              },
              onMicRelease: () => unawaited(controller.endRecording()),
              onMicCancel: () => unawaited(controller.cancelRecording()),
              onSendText: (String text) => _send(controller),
            ),
          ),
          if (!keyboardOpen)
            SizedBox(height: MediaQuery.paddingOf(context).bottom + 12),
        ],
      ),
    );
    return IgnorePointer(ignoring: _changingSession, child: page);
  }

  void _showHint(VoiceChatState state) {
    _messagePlayer.stop();
    FocusScope.of(context).unfocus();
    final repository = ref.read(practiceHintRepositoryProvider);
    final mode = ref.read(learningModeProvider).valueOrNull;
    final transcript = state.messages.reversed
        .where((message) => !message.isProvisional).take(6).toList();
    final question = transcript
        .where((message) => !message.child).firstOrNull?.text
        ?? _lastTopicQuestion ?? '';
    final dialogue = transcript.reversed.map((message) {
      final role = message.child ? 'Learner' : 'Assistant';
      return '$role: ${_limitHintText(message.text, 380)}';
    }).join('\n');
    unawaited(showPracticeHint(
      context,
      input: _input,
      composerKey: _composerKey,
      load: repository.loader({
        'mode': 'chat',
        'learningMode': mode?.name ?? 'intermediate',
        'question': _limitHintText(question, 600),
        'dialogue': dialogue,
      }),
    ));
  }

  String _limitHintText(String text, int limit) =>
      text.length <= limit ? text : String.fromCharCodes(text.runes.take(limit));

  void _beginLocalSession() {
    _lastTopicQuestion = null;
    final DateTime now = DateTime.now();
    _sessionCreatedAt = now;
    _currentSessionId = 'chat-${now.microsecondsSinceEpoch}';
  }

  void _askTopic(VoiceChatController controller, FreeChatTopic topic) {
    if (!ref.read(voiceChatProvider).canStartTurn) return;
    _messagePlayer.stop();
    _lastTopicQuestion = topic.question;
    unawaited(controller.sendText(
      'Start a new English conversation topic. Ask the learner this exact opening '
      'question, without an introduction or any extra text: ${topic.question}',
      asTopic: true,
    ));
  }

  Future<void> _showSessionPanel() => showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: '关闭会话记录',
        barrierColor: Colors.black.withValues(alpha: .34),
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) => Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) =>
              Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: MediaQuery.sizeOf(dialogContext).width * .8,
                height: double.infinity,
                child: _ChatSessionPanel(
                  sessions: ref.watch(chatSessionHistoryProvider),
                  currentSessionId: _currentSessionId,
                  onNewConversation: _newConversation,
                  onSelect: _openSession,
                ),
              ),
            ),
          ),
        ),
        transitionBuilder: (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(-1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
          child: child,
        ),
      );

  Future<void> _saveSession(List<VoiceMessage> messages) async {
    final List<ChatSessionMessage> stored = messages
        .map(ChatSessionMessage.fromVoiceMessage)
        .toList(growable: false);
    final VoiceMessage firstUser = messages.firstWhere(
      (VoiceMessage message) => message.child,
      orElse: () => messages.first,
    );
    final String normalized = firstUser.text.trim().replaceAll('\n', ' ');
    final String title = normalized.characters.length > 18
        ? '${normalized.characters.take(18)}…'
        : normalized;
    final repository = ref.read(chatSessionRepositoryProvider);
    try {
      await repository.save(ChatSession(
        id: _currentSessionId,
        title: title.isEmpty ? '日常交流' : title,
        createdAt: _sessionCreatedAt,
        updatedAt: DateTime.now(),
        messages: stored,
      ));
      if (mounted && identical(repository, ref.read(chatSessionRepositoryProvider))) {
        ref.invalidate(chatSessionHistoryProvider);
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('本次对话暂时没有保存到本机。')),
        );
      }
    }
  }

  Future<void> _newConversation() => _switchSession(null);

  Future<void> _openSession(ChatSession session) => _switchSession(session);

  Future<void> _switchSession(ChatSession? session) async {
    if (!mounted || _changingSession) return;
    setState(() => _changingSession = true);
    _messagePlayer.stop(clearCache: true);
    _input.clear();
    _translations.clear();
    _beginLocalSession();
    if (session != null) {
      _currentSessionId = session.id;
      _sessionCreatedAt = session.createdAt;
    }
    try {
      await ref.read(voiceChatProvider.notifier).startConversation(
        messages: session?.messages
            .map((message) => message.toVoiceMessage())
            .toList(growable: false) ?? const [],
      );
    } finally {
      if (mounted) {
        setState(() => _changingSession = false);
        _scrollToLatest();
      }
    }
  }

  Future<void> _reconnect(VoiceChatController controller) async {
    await controller.pause();
    await controller.connect();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        return;
      }
      unawaited(_scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      ));
    });
  }

  void _send(VoiceChatController controller) {
    final text = _input.text.trim();
    if (text.isEmpty || !ref.read(voiceChatProvider).canStartTurn) return;
    _messagePlayer.stop();
    _input.clear();
    unawaited(controller.sendText(text));
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.onHistory,
    required this.muted,
    required this.onMute,
  });

  final VoidCallback? onHistory;
  final bool muted;
  final VoidCallback onMute;

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(
            children: <Widget>[
              const BackButton(),
              Semantics(
                button: true,
                label: '历史会话',
                key: const ValueKey<String>('chat-history-button'),
                child: GlassIconButton(
                  size: 48,
                  iconSize: 26,
                  useOwnLayer: true,
                  glowColor: AppColors.primarySoft,
                  onPressed: onHistory,
                  icon: const Icon(Icons.segment_rounded),
                ),
              ),
              const Expanded(
                child: _TeacherIdentity(),
              ),
              Semantics(
                button: true,
                label: muted ? '取消全局静音' : '全局静音',
                key: const ValueKey<String>('chat-mute-button'),
                child: GlassIconButton(
                  size: 48,
                  iconSize: 26,
                  useOwnLayer: true,
                  glowColor: AppColors.primarySoft,
                  onPressed: onMute,
                  icon: Icon(
                    muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _TeacherIdentity extends StatelessWidget {
  const _TeacherIdentity();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            key: const ValueKey<String>('alex-avatar-placeholder'),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              border: Border.all(color: AppColors.outline),
              boxShadow: AppColors.softShadow,
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 22,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 9),
          const Text(
            'Alex老师',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class _ChatSessionPanel extends StatelessWidget {
  const _ChatSessionPanel({
    required this.sessions,
    required this.currentSessionId,
    required this.onNewConversation,
    required this.onSelect,
  });

  final AsyncValue<List<ChatSession>> sessions;
  final String currentSessionId;
  final Future<void> Function() onNewConversation;
  final Future<void> Function(ChatSession session) onSelect;

  @override
  Widget build(BuildContext context) => Material(
        key: const ValueKey<String>('chat-session-drawer'),
        color: const Color(0xFFF9FAFF),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(30)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '会话记录',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey<String>('chat-new-session-button'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onNewConversation();
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('新建会话'),
                ),
                const SizedBox(height: 22),
                const Text(
                  '历史会话',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: sessions.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, _) => const Center(
                      child: Text('历史会话暂时无法读取'),
                    ),
                    data: (List<ChatSession> items) => items.isEmpty
                        ? const _EmptyChatHistory()
                        : ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (BuildContext context, int index) {
                              final ChatSession session = items[index];
                              final bool selected =
                                  session.id == currentSessionId;
                              return ListTile(
                                key: ValueKey<String>(
                                  'chat-session-${session.id}',
                                ),
                                selected: selected,
                                selectedTileColor: AppColors.primarySoft,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                leading: Icon(
                                  selected
                                      ? Icons.chat_bubble_rounded
                                      : Icons.chat_bubble_outline_rounded,
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                ),
                                title: Text(
                                  session.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                subtitle: Text(
                                  '${session.messages.length} 条消息 · ${_dateLabel(session.updatedAt)}',
                                  maxLines: 1,
                                ),
                                onTap: selected
                                    ? () => Navigator.of(context).pop()
                                    : () {
                                        Navigator.of(context).pop();
                                        onSelect(session);
                                      },
                              );
                            },
                          ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    '文字记录保存在本机，不保存录音。选择旧会话时，AI 会参考最近 6 条文字继续对话。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  static String _dateLabel(DateTime value) {
    final DateTime now = DateTime.now();
    if (value.year == now.year &&
        value.month == now.month &&
        value.day == now.day) {
      return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
    }
    return '${value.month}月${value.day}日';
  }
}

class _EmptyChatHistory extends StatelessWidget {
  const _EmptyChatHistory();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.forum_outlined,
              size: 42,
              color: AppColors.textSecondary,
            ),
            SizedBox(height: 12),
            Text(
              '还没有历史会话',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 4),
            Text(
              '开始聊天后会自动保存在这里',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}
