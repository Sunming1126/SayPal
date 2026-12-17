import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../learning_mode/models/learning_mode.dart';
import 'buffered_pcm_recorder.dart';
import 'conversation_context.dart';
import 'voice_transport.dart';

enum VoicePhase { offline, connecting, ready, recording, waiting, playing }

enum VoiceConnectionStage { idle, bootstrap, joining, starting, ready }

enum VoiceCapturePhase { idle, recording, paused, submitting }

enum PendingTurnKind { none, text, voice }

const Object _keepAliveUnchanged = Object();
const Object _thinkingStartedAtUnchanged = Object();

class VoiceMessage {
  const VoiceMessage({
    required this.id,
    required this.text,
    required this.child,
    this.translation = '',
    this.correction = '',
    this.audio,
    this.isProvisional = false,
    this.clientTurnId,
  });

  final String id;
  final String text;
  final String translation;
  final String correction;
  final bool child;
  final Uint8List? audio;
  final bool isProvisional;
  final String? clientTurnId;

  String get displayId => clientTurnId ?? id;

  VoiceMessage copy({
    String? text,
    String? translation,
    String? correction,
    Uint8List? audio,
    bool discardAudio = false,
  }) => VoiceMessage(
    id: id,
    text: text ?? this.text,
    child: child,
    translation: translation ?? this.translation,
    correction: correction ?? this.correction,
    audio: discardAudio ? null : audio ?? this.audio,
    isProvisional: isProvisional,
    clientTurnId: clientTurnId,
  );
}

class VoiceChatState {
  const VoiceChatState({
    this.phase = VoicePhase.offline,
    this.messages = const <VoiceMessage>[],
    this.continuous = false,
    this.partial = '',
    this.error = '',
    this.notice = '',
    this.spokenTurns = 0,
    this.progressLabel = '',
    this.completedObjectives = 0,
    this.isAwaitingFirstReply = false,
    this.isMuted = false,
    this.isTabVisible = true,
    this.isMicrophonePublishing = false,
    this.connectionStage = VoiceConnectionStage.idle,
    this.isReconnecting = false,
    this.keepAliveDeadline,
    this.connectionAttempt = 0,
    this.capturePhase = VoiceCapturePhase.idle,
    this.pendingTurnId = '',
    this.pendingTurnKind = PendingTurnKind.none,
    this.unsentText = '',
    this.botReady = false,
    this.thinkingStartedAt,
  });

  final VoicePhase phase;
  final List<VoiceMessage> messages;
  final bool continuous;
  final String partial;
  final String error;
  final String notice;
  final int spokenTurns;
  final String progressLabel;
  final int completedObjectives;
  final bool isAwaitingFirstReply;

  /// Mutes AI audio playback only: recording, recognition and text replies
  /// keep working, audio is still stored on messages but never auto-played.
  final bool isMuted;
  final bool isTabVisible;
  final bool isMicrophonePublishing;
  final VoiceConnectionStage connectionStage;
  final bool isReconnecting;
  final DateTime? keepAliveDeadline;
  final int connectionAttempt;
  final VoiceCapturePhase capturePhase;
  final String pendingTurnId;
  final PendingTurnKind pendingTurnKind;
  /// Text waiting for a first response, or a recoverable draft on failure.
  final String unsentText;
  final bool botReady;
  final DateTime? thinkingStartedAt;

  bool get canStartTurn => capturePhase == VoiceCapturePhase.idle &&
      !isAwaitingFirstReply &&
      phase != VoicePhase.waiting &&
      phase != VoicePhase.playing;

  List<VoiceMessage> get displayMessages {
    if (pendingTurnKind == PendingTurnKind.text && unsentText.isNotEmpty) {
      return [...messages, VoiceMessage(id: pendingTurnId, text: unsentText, child: true)];
    }
    if (pendingTurnKind != PendingTurnKind.voice) return messages;
    return [
      ...messages,
      VoiceMessage(
        id: pendingTurnId,
        text: partial.isEmpty ? '语音消息' : partial,
        child: true,
        isProvisional: true,
      ),
    ];
  }

  VoiceChatState copy({
    VoicePhase? phase,
    List<VoiceMessage>? messages,
    bool? continuous,
    String? partial,
    String? error,
    String? notice,
    int? spokenTurns,
    String? progressLabel,
    int? completedObjectives,
    bool? isAwaitingFirstReply,
    bool? isMuted,
    bool? isTabVisible,
    bool? isMicrophonePublishing,
    VoiceConnectionStage? connectionStage,
    bool? isReconnecting,
    Object? keepAliveDeadline = _keepAliveUnchanged,
    int? connectionAttempt,
    VoiceCapturePhase? capturePhase,
    String? pendingTurnId,
    PendingTurnKind? pendingTurnKind,
    String? unsentText,
    bool? botReady,
    Object? thinkingStartedAt = _thinkingStartedAtUnchanged,
  }) => VoiceChatState(
    phase: phase ?? this.phase,
    messages: messages ?? this.messages,
    continuous: continuous ?? this.continuous,
    partial: partial ?? this.partial,
    error: error ?? this.error,
    notice: notice ?? this.notice,
    spokenTurns: spokenTurns ?? this.spokenTurns,
    progressLabel: progressLabel ?? this.progressLabel,
    completedObjectives: completedObjectives ?? this.completedObjectives,
    isAwaitingFirstReply: isAwaitingFirstReply ?? this.isAwaitingFirstReply,
    isMuted: isMuted ?? this.isMuted,
    isTabVisible: isTabVisible ?? this.isTabVisible,
    isMicrophonePublishing:
        isMicrophonePublishing ?? this.isMicrophonePublishing,
    connectionStage: connectionStage ?? this.connectionStage,
    isReconnecting: isReconnecting ?? this.isReconnecting,
    keepAliveDeadline: identical(keepAliveDeadline, _keepAliveUnchanged)
        ? this.keepAliveDeadline
        : keepAliveDeadline as DateTime?,
    connectionAttempt: connectionAttempt ?? this.connectionAttempt,
    capturePhase: capturePhase ?? this.capturePhase,
    pendingTurnId: pendingTurnId ?? this.pendingTurnId,
    pendingTurnKind: pendingTurnKind ?? this.pendingTurnKind,
    unsentText: unsentText ?? this.unsentText,
    botReady: botReady ?? this.botReady,
    thinkingStartedAt: identical(thinkingStartedAt, _thinkingStartedAtUnchanged)
        ? this.thinkingStartedAt
        : thinkingStartedAt as DateTime?,
  );
}

typedef VoicePracticeSink =
    Future<void> Function(ConversationContext context, int seconds, int turns);

/// Feature-neutral voice workflow. The transport owns microphone/socket/playback;
/// screens only render state and declare their constrained [ConversationContext].
class VoiceConversationController extends StateNotifier<VoiceChatState> {
  VoiceConversationController(
    this.factory, {
    this.context = const ConversationContext.freeChat(),
    this.loadLearningMode,
    this.savePractice,
    PcmRecorderFactory? recorderFactory,
    this.useTransportRecording = false,
    this.idleTimeout = const Duration(seconds: 45),
  }) : _recorderFactory = recorderFactory ?? BufferedPcmRecorder.new,
       super(const VoiceChatState());

  final VoiceTransport Function() factory;
  final ConversationContext context;
  final Future<LearningMode?> Function()? loadLearningMode;
  ConversationContext? _connectedContext;
  bool _resumeSavedChat = false;
  String? _typedTranscriptId;
  ConversationContext get sessionContext => _connectedContext ?? context;
  final VoicePracticeSink? savePractice;
  final Duration idleTimeout;
  final bool useTransportRecording;
  final PcmRecorderFactory _recorderFactory;
  final _practiceClock = Stopwatch();
  final List<Uint8List> _audioQueue = <Uint8List>[];
  VoiceTransport? _transport;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  Timer? _deadline;
  Timer? _idleReleaseTimer;
  Future<void>? _connectFuture;
  Future<void>? _pauseFuture;
  PcmRecorder? _recorder;
  Future<void>? _recorderStart;
  Future<Object?>? _voiceUploadFuture;
  int _captureGeneration = 0;
  int _epoch = 0;

  /// Playback-only generation: bumped by [toggleMute] to abandon the audio
  /// drain loop without killing the live session (which is what bumping
  /// [_epoch] would do — it detaches the socket event listener).
  int _playbackGen = 0;
  int _spokenTurns = 0;
  bool _voiceTurnPending = false;
  bool _serverDone = false;
  bool _playing = false;
  Timer? _speechPause;
  bool _keepConnected = false;
  bool _inForeground = true;
  Stopwatch? _releaseClock;

  void _watchdog(int seconds) {
    _cancelIdleRelease();
    _deadline?.cancel();
    final int epoch = _epoch;
    _deadline = Timer(Duration(seconds: seconds), () {
      if (!mounted || epoch != _epoch) return;
      _error(const VoiceFailure('服务响应超时，请重新连接。'));
      unawaited(pause());
    });
  }

  Future<void> connect() {
    if (!state.isTabVisible || !_inForeground) return Future<void>.value();
    final closing = _pauseFuture;
    if (closing != null) {
      return closing.then((_) => mounted ? connect() : null);
    }
    if (_transport != null && state.botReady) {
      return _connectFuture ?? Future<void>.value();
    }
    if (_connectFuture != null) return _connectFuture!;
    late final Future<void> opening;
    opening = _connectWithRetries().whenComplete(() {
      if (identical(_connectFuture, opening)) _connectFuture = null;
    });
    return _connectFuture = opening;
  }

  /// Prepares the connection without starting microphone capture.
  void warmUp() {
    if (!mounted || !state.isTabVisible || state.botReady) return;
    unawaited(connect());
  }

  Future<void> _connectWithRetries() async {
    final int epoch = _epoch;
    final loadMode = loadLearningMode;
    LearningMode? mode = context.learningMode;
    if (loadMode != null && context.roleplayLevel == null && mode == null) {
      try {
        mode = await loadMode();
      } catch (_) {
        // A local preference failure must not prevent practice.
      }
      if (!mounted || epoch != _epoch) return;
    }
    _connectedContext = context.withLearningMode(
      mode,
      recentDialogue: _resumeSavedChat ? _recentDialogue() : null,
    );
    const delays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 800),
      Duration(seconds: 2),
    ];
    Object? lastError;
    for (var attempt = 0; attempt < delays.length; attempt++) {
      if (!mounted || epoch != _epoch) return;
      if (delays[attempt] != Duration.zero) {
        await Future<void>.delayed(delays[attempt]);
      }
      if (!mounted || epoch != _epoch) return;
      state = state.copy(
        phase:
            state.capturePhase == VoiceCapturePhase.recording ||
                state.capturePhase == VoiceCapturePhase.paused
            ? VoicePhase.recording
            : state.isAwaitingFirstReply
            ? VoicePhase.waiting
            : VoicePhase.connecting,
        error: '',
        notice: '',
        botReady: false,
        connectionStage: VoiceConnectionStage.bootstrap,
        isReconnecting: attempt > 0,
        connectionAttempt: attempt + 1,
      );
      final VoiceTransport transport = factory();
      _transport = transport;
      final subscription = transport.events.listen((event) {
        if (mounted && epoch == _epoch) unawaited(_event(event, epoch));
      });
      _subscription = subscription;
      try {
        if (state.isMuted) await transport.setPlaybackMuted(true);
        if (!mounted || epoch != _epoch) return;
        await transport.connect(context: sessionContext);
        if (!mounted || epoch != _epoch) {
          await transport.close();
          return;
        }
        await transport.setSessionActive(state.isTabVisible);
        return;
      } catch (error) {
        lastError = error;
        await subscription.cancel();
        if (identical(_subscription, subscription)) _subscription = null;
        try {
          await transport.close();
        } catch (_) {}
        if (identical(_transport, transport)) _transport = null;
        final retryable = error is! VoiceFailure || error.retryable;
        if (!retryable || attempt == delays.length - 1) break;
      }
    }
    if (!mounted || epoch != _epoch) return;
    state = state.copy(
      phase: VoicePhase.offline,
      connectionStage: VoiceConnectionStage.idle,
      isReconnecting: false,
      continuous: false,
      error: lastError is VoiceFailure
          ? lastError.message
          : '小蓝暂时没准备好，请稍后再试一次。',
      isAwaitingFirstReply: false,
      capturePhase: VoiceCapturePhase.idle,
      isMicrophonePublishing: false,
      partial: '',
      pendingTurnId: '',
      pendingTurnKind: PendingTurnKind.none,
      thinkingStartedAt: null,
    );
    await _discardLocalRecording(waitForTransportStart: false);
  }

  void _error(Object error) {
    if (!mounted) return;
    state = state.copy(
      error: error is VoiceFailure ? error.message : '连接或音频操作失败，请重试。',
      continuous: false,
      isAwaitingFirstReply: false,
      partial: '',
      pendingTurnId: '',
      pendingTurnKind: PendingTurnKind.none,
      thinkingStartedAt: null,
    );
  }

  Future<void> _event(Map<String, dynamic> event, int epoch) async {
    try {
      switch (event['type']) {
        case 'connection_stage':
          state = state.copy(
            connectionStage: switch (event['stage']) {
              'join' => VoiceConnectionStage.joining,
              'rtc-start' => VoiceConnectionStage.starting,
              _ => VoiceConnectionStage.bootstrap,
            },
          );
        case 'ready':
          _deadline?.cancel();
          state = state.copy(
            phase:
                state.capturePhase == VoiceCapturePhase.recording ||
                    state.capturePhase == VoiceCapturePhase.paused
                ? VoicePhase.recording
                : state.isAwaitingFirstReply
                ? VoicePhase.waiting
                : VoicePhase.ready,
            connectionStage: VoiceConnectionStage.ready,
            isReconnecting: false,
            botReady: true,
          );
          if (sessionContext.needsConfiguration) {
            unawaited(
              _transport?.send(<String, dynamic>{
                    'type': 'configure',
                    'context': sessionContext.toJson(),
                  }) ??
                  Future<void>.value(),
            );
          }
          _scheduleIdleRelease();
        case 'configured':
          state = state.copy(
            progressLabel: event['label'] as String? ?? '已准备好',
          );
        case 'tutor_progress':
        case 'practice_progress':
          // Legacy roleplay services report turn counts as completed goals.
          // Use only learner transcripts and local criteria for these scenes.
          if (sessionContext.kind == ConversationKind.roleplay ||
              sessionContext.kind == ConversationKind.customRoleplay) {
            break;
          }
          state = state.copy(
            progressLabel: event['label'] as String? ?? '继续加油',
            completedObjectives:
                event['completed'] as int? ?? state.completedObjectives,
          );
        case 'partial':
          if (state.capturePhase == VoiceCapturePhase.recording ||
              state.capturePhase == VoiceCapturePhase.paused ||
              state.pendingTurnKind == PendingTurnKind.voice) {
            state = state.copy(partial: event['text'] as String? ?? '');
            if (state.continuous && state.partial.trim().isNotEmpty &&
                state.capturePhase == VoiceCapturePhase.recording) {
              _speechPause?.cancel();
              _speechPause = Timer(const Duration(milliseconds: 1500), () {
                if (mounted && epoch == _epoch && state.continuous &&
                    state.capturePhase == VoiceCapturePhase.recording) {
                  unawaited(endRecording());
                }
              });
            }
          }
        case 'no_speech':
          state = state.copy(continuous: false);
          _releaseClock = null;
          _deadline?.cancel();
          _voiceTurnPending = false;
          state = state.copy(
            phase: VoicePhase.ready,
            partial: '',
            error: '',
            notice: '没有听清，可以再说一次。',
            isAwaitingFirstReply: false,
            isMicrophonePublishing: false,
            capturePhase: VoiceCapturePhase.idle,
            pendingTurnId: '',
            pendingTurnKind: PendingTurnKind.none,
            thinkingStartedAt: null,
          );
          _scheduleIdleRelease();
        case 'reconnecting':
          state = state.copy(isReconnecting: true);
        case 'reconnected':
          state = state.copy(isReconnecting: false);
        case 'transcript':
          _cancelIdleRelease();
          if (state.unsentText.isNotEmpty && state.pendingTurnKind == PendingTurnKind.text) {
            // The RTC echo precedes actual delivery. Wait for an AI response
            // before adding the text to history or counting the practice turn.
            _typedTranscriptId = event['id'] as String?;
            break;
          }
          if (_voiceTurnPending) {
            _spokenTurns++;
            _voiceTurnPending = false;
            state = state.copy(spokenTurns: _spokenTurns);
          }
          final String transcript = event['text'] as String;
          final goals = sessionContext.goalCriteria;
          final bool alreadyShown = state.messages.any(
            (VoiceMessage message) =>
                message.child &&
                message.text == transcript &&
                message.id == state.pendingTurnId,
          );
          final completed = goals?.advance(state.completedObjectives, transcript);
          state = state.copy(
            completedObjectives: completed ?? state.completedObjectives,
            progressLabel: completed != null && completed > state.completedObjectives
                ? '完成了新的表达目标！'
                : state.progressLabel,
            messages: alreadyShown
                ? state.messages
                : _withMessage(
                    VoiceMessage(
                      id: event['id'] as String,
                      text: transcript,
                      child: true,
                      clientTurnId: state.pendingTurnKind == PendingTurnKind.voice
                          ? state.pendingTurnId
                          : null,
                    ),
                  ),
            partial: '',
            pendingTurnKind: state.pendingTurnKind == PendingTurnKind.voice
                ? PendingTurnKind.none
                : state.pendingTurnKind,
          );
        case 'reply':
          _cancelIdleRelease();
          _confirmTypedAnswer();
          state = state.copy(
            isAwaitingFirstReply: false,
            pendingTurnId: '',
            pendingTurnKind: PendingTurnKind.none,
            thinkingStartedAt: null,
          );
          state = state.copy(
            messages: <VoiceMessage>[
              for (final VoiceMessage message in state.messages)
                message.id == event['userId']
                    ? message.copy(
                        correction: event['correction'] as String? ?? '',
                      )
                    : message,
            ],
          );
          _append(
            VoiceMessage(
              id: event['id'] as String,
              text: event['reply'] as String,
              translation: event['translation'] as String? ?? '',
              child: false,
            ),
          );
        case 'reply_segment':
          final releaseClock = _releaseClock;
          _releaseClock = null;
          _cancelIdleRelease();
          _confirmTypedAnswer();
          state = state.copy(
            isAwaitingFirstReply: false,
            pendingTurnId: '',
            pendingTurnKind: PendingTurnKind.none,
            thinkingStartedAt: null,
          );
          _append(
            VoiceMessage(
              id: event['id'] as String,
              text: event['text'] as String,
              child: false,
            ),
          );
          _logRelease('first_message', releaseClock);
        case 'reply_meta':
          final Map<String, String> translations = <String, String>{};
          if (event['items'] is List) {
            for (final Object? item in event['items'] as List<Object?>) {
              if (item is Map && item['id'] is String) {
                translations[item['id'] as String] =
                    item['translation'] as String? ?? '';
              }
            }
          }
          state = state.copy(
            messages: <VoiceMessage>[
              for (final VoiceMessage message in state.messages)
                translations.containsKey(message.id)
                    ? message.copy(translation: translations[message.id])
                    : message.id == event['userId']
                    ? message.copy(
                        correction: event['correction'] as String? ?? '',
                      )
                    : message,
            ],
          );
        case 'reply_translation':
          storeReplyTranslation(
            event['id'] as String? ?? '',
            event['translation'] as String? ?? '',
            sourceText: event['text'] as String?,
          );
        case 'translation_error':
          state = state.copy(notice: '翻译暂时没有准备好，请稍后再试。');
        case 'audio':
          _cancelIdleRelease();
          final Uint8List bytes = base64Decode(event['data'] as String);

          state = state.copy(
            messages: <VoiceMessage>[
              for (final VoiceMessage message in state.messages)
                if (message.id == event['id'])
                  message.copy(audio: bytes)
                else
                  message,
            ],
          );
          _enqueueAudio(bytes, epoch);
        case 'done':
          _deadline?.cancel();
          _serverDone = true;
          _voiceTurnPending = false;
          state = state.copy(
            error: state.unsentText.isNotEmpty && state.error.isEmpty
                ? '没有收到回复，请重试。'
                : state.error,
            isAwaitingFirstReply: false,
            partial: '',
            pendingTurnId: '',
            pendingTurnKind: PendingTurnKind.none,
            thinkingStartedAt: null,
          );
          await _next(epoch);
        case 'error':
          final message = event['message'] as String? ?? '服务暂不可用。';
          if (message.contains('播放生成失败')) {
            state = state.copy(notice: '有一段语音暂时不能播放，可以继续对话。');
            break;
          }
          if (state.continuous && state.capturePhase == VoiceCapturePhase.recording) {
            await pause();
            if (!mounted || _epoch != epoch + 1) return;
          }
          state = state.copy(
            phase: state.phase == VoicePhase.waiting ? VoicePhase.ready : state.phase,
            error: message,
            continuous: false,
            isAwaitingFirstReply: false,
            partial: '',
            pendingTurnId: '',
            pendingTurnKind: PendingTurnKind.none,
            thinkingStartedAt: null,
          );
        case 'disconnected':
          final interrupted = state.isAwaitingFirstReply ||
              state.capturePhase != VoiceCapturePhase.idle;
          final String message = state.error.isEmpty
              ? '连接已结束，重连后会开启新的练习。'
              : state.error;
          await pause();
          if (!mounted || _epoch != epoch + 1) return;
          if (_keepConnected && state.isTabVisible && _inForeground) {
            await connect();
            if (mounted && state.isTabVisible && state.botReady && interrupted) {
              state = state.copy(notice: '连接已恢复，刚才的话可以再发一次。');
            }
            return;
          }
          state = state.copy(
            error: message,
            notice: '',
            isAwaitingFirstReply: false,
            isReconnecting: false,
          );
      }
    } catch (error) {
      if (mounted && epoch == _epoch) _error(error);
    }
  }

  void _append(VoiceMessage message) {
    state = state.copy(messages: _withMessage(message));
  }

  List<VoiceMessage> _withMessage(VoiceMessage message) {
    final List<VoiceMessage> messages = <VoiceMessage>[
      ...state.messages,
      message,
    ];
    if (messages.length > 40) {
      if (context.kind != ConversationKind.freeChat) {
        return List<VoiceMessage>.unmodifiable(messages.sublist(messages.length - 40));
      }
      // Preserve the whole text transcript. Only recent audio is kept in RAM.
      final oldest = messages.length - 41;
      if (messages[oldest].audio != null) {
        messages[oldest] = messages[oldest].copy(discardAudio: true);
      }
    }
    return List<VoiceMessage>.unmodifiable(messages);
  }

  Future<void> toggleCall() async {
    if (!state.continuous) {
      await startRecording(continuous: true);
      return;
    }
    state = state.copy(continuous: false);
    if (_keepConnected && state.capturePhase == VoiceCapturePhase.recording) {
      await cancelRecording();
    } else {
      await pause();
    }
  }

  Future<void> startRecording({bool continuous = false}) async {
    if (!state.canStartTurn || _recorder != null) return;
    _cancelIdleRelease();
    _serverDone = false;
    _speechPause?.cancel();
    _voiceTurnPending = true;
    _practiceClock.start();
    final recorder = useTransportRecording ? null : _recorderFactory();
    _recorder = recorder;
    final int captureGeneration = ++_captureGeneration;
    state = state.copy(
      phase: VoicePhase.recording,
      unsentText: '',
      continuous: continuous,
      partial: '',
      error: '',
      notice: '',
      isMicrophonePublishing: false,
      capturePhase: VoiceCapturePhase.recording,
    );
    warmUp();
    final int epoch = _epoch;
    void onLimit() {
      if (!mounted || epoch != _epoch || captureGeneration != _captureGeneration) return;
      if (continuous) {
        unawaited(state.partial.trim().isEmpty ? pause() : endRecording());
      } else {
        unawaited(_stopAtRecordingLimit(epoch));
      }
    }
    final start = _recorderStart = recorder?.start(onLimit: onLimit) ??
        _startTransportRecording(epoch, captureGeneration, onLimit);
    if (recorder != null) {
      _voiceUploadFuture = _uploadRecordingWhenReady(
        recorder.frames, start, epoch, captureGeneration,
      );
    }
    try {
      await start;
    } catch (error) {
      if (mounted &&
          epoch == _epoch &&
          captureGeneration == _captureGeneration &&
          state.capturePhase == VoiceCapturePhase.recording) {
        await _discardLocalRecording();
        if (!mounted || epoch != _epoch) return;
        _voiceTurnPending = false;
        state = state.copy(
          phase: state.botReady ? VoicePhase.ready : VoicePhase.offline,
          capturePhase: VoiceCapturePhase.idle,
        );
        _error(error);
      }
      return;
    }
    if (mounted &&
        epoch == _epoch &&
        captureGeneration == _captureGeneration &&
        state.capturePhase == VoiceCapturePhase.recording) {
      state = state.copy(isMicrophonePublishing: true);
    }
  }

  Future<void> _startTransportRecording(
    int epoch,
    int generation,
    void Function() onLimit,
  ) async {
    await connect();
    if (!mounted || epoch != _epoch || generation != _captureGeneration) return;
    final transport = _transport;
    if (transport == null || !state.botReady) {
      throw const VoiceFailure('语音连接未准备好，请重试。');
    }
    await transport.record(automaticEnd: false, onEnd: onLimit);
  }

  Future<Object?> _uploadRecordingWhenReady(
    Stream<Uint8List> frames,
    Future<void> start,
    int epoch,
    int generation,
  ) async {
    try {
      await start;
      if (!mounted || epoch != _epoch || generation != _captureGeneration) {
        return null;
      }
      await connect();
      final transport = _transport;
      if (!mounted || epoch != _epoch || generation != _captureGeneration ||
          transport == null || !state.botReady) {
        return const VoiceFailure('语音连接未准备好，请重试。');
      }
      await transport.uploadBufferedAudio(frames);
      return null;
    } catch (error) {
      return error;
    }
  }

  Future<void> endRecording() async {
    if (state.capturePhase != VoiceCapturePhase.recording &&
        state.capturePhase != VoiceCapturePhase.paused) {
      return;
    }
    final int epoch = _epoch;
    final recorder = _recorder;
    final start = _recorderStart;
    final upload = _voiceUploadFuture;
    final String turnId = 'voice-${DateTime.now().microsecondsSinceEpoch}';
    final releaseClock = _releaseClock = kDebugMode && _keepConnected
        ? (Stopwatch()..start())
        : null;
    state = state.copy(
      phase: VoicePhase.waiting,
      isAwaitingFirstReply: true,
      isMicrophonePublishing: false,
      capturePhase: VoiceCapturePhase.submitting,
      pendingTurnId: turnId,
      pendingTurnKind: PendingTurnKind.voice,
      thinkingStartedAt: DateTime.now(),
      notice: '',
    );
    try {
      await start;
      if (!mounted || epoch != _epoch || state.pendingTurnId != turnId) return;
      await recorder?.stop();
      _logRelease('recorder_stopped', releaseClock);
      final uploadError = await upload;
      if (!mounted || epoch != _epoch || state.pendingTurnId != turnId) return;
      _voiceUploadFuture = null;
      if (uploadError != null) throw uploadError;
      _logRelease('ready_to_submit', releaseClock);
      final transport = _transport;
      if (transport == null || !state.botReady) {
        throw const VoiceFailure('语音连接未准备好，请重试。');
      }
      _watchdog(90);
      if (useTransportRecording) {
        await transport.endRecording();
      } else {
        await transport.commitBufferedAudio();
      }
      _logRelease('submit_completed', releaseClock);
      if (mounted && epoch == _epoch) {
        _recorder = null;
        _recorderStart = null;
        if (recorder != null) {
          unawaited(recorder.dispose().catchError((Object _) {}));
        }
        state = state.copy(capturePhase: VoiceCapturePhase.idle);
        if (state.continuous && _serverDone) await _next(epoch);
      }
    } catch (error) {
      if (mounted && epoch == _epoch) {
        await pause();
        if (mounted && _epoch == epoch + 1) _error(error);
      }
    }
  }

  void _logRelease(String stage, Stopwatch? clock) {
    if (clock != null) {
      debugPrint('SayPal RTC release: $stage +${clock.elapsedMilliseconds}ms');
    }
  }

  Future<void> cancelRecording() async {
    if (state.capturePhase == VoiceCapturePhase.recording ||
        state.capturePhase == VoiceCapturePhase.paused) {
      if (_keepConnected) {
        await _cancelVoiceInput();
        return;
      }
      await pause();
    }
  }

  Future<void> _cancelVoiceInput({String notice = ''}) async {
    final epoch = _epoch;
    final upload = _voiceUploadFuture;
    final transport = _transport;
    _deadline?.cancel();
    _releaseClock = null;
    _voiceTurnPending = false;
    state = state.copy(
      capturePhase: VoiceCapturePhase.submitting,
      isAwaitingFirstReply: false,
      isMicrophonePublishing: false,
      pendingTurnId: '',
      pendingTurnKind: PendingTurnKind.none,
      thinkingStartedAt: null,
      partial: '',
    );
    await _discardLocalRecording();
    if (!mounted || epoch != _epoch) return;
    try {
      if (useTransportRecording) await transport?.cancelRecording();
      await transport?.cancelPendingTurn();
    } catch (_) {}
    await upload;
    if (!mounted || epoch != _epoch) return;
    state = state.copy(
      phase: state.botReady ? VoicePhase.ready : VoicePhase.connecting,
      capturePhase: VoiceCapturePhase.idle,
      notice: notice,
    );
  }

  Future<void> _stopAtRecordingLimit(int epoch) async {
    if (!mounted ||
        epoch != _epoch ||
        state.capturePhase != VoiceCapturePhase.recording) {
      return;
    }
    state = state.copy(
      isMicrophonePublishing: false,
      capturePhase: VoiceCapturePhase.paused,
      error: '',
      notice: '已达录音上限，松手发送。',
    );
    try {
      if (useTransportRecording) {
        await _transport?.stopRecording();
      } else {
        await _recorder?.stop();
      }
    } catch (error) {
      if (mounted && epoch == _epoch) {
        await pause();
        if (mounted && _epoch == epoch + 1) _error(error);
      }
      return;
    }
  }

  void _confirmTypedAnswer() {
    final text = state.unsentText;
    if (text.isEmpty || state.pendingTurnKind != PendingTurnKind.text) return;
    _practiceClock.start();
    _spokenTurns++;
    state = state.copy(
      messages: _withMessage(VoiceMessage(
        id: _typedTranscriptId ?? state.pendingTurnId,
        clientTurnId: state.pendingTurnId,
        text: text,
        child: true,
      )),
      spokenTurns: _spokenTurns,
      unsentText: '',
    );
  }

  Future<void> sendText(String text, {bool asTopic = false}) async {
    final String value = text.trim();
    if (value.isEmpty || !state.canStartTurn) return;
    _cancelIdleRelease();
    _serverDone = false;
    _speechPause?.cancel();
    final String turnId = 'typed-${DateTime.now().microsecondsSinceEpoch}';
    _typedTranscriptId = null;
    final deferText = !asTopic && context.kind == ConversationKind.freeChat;
    if (!asTopic && !deferText) {
      _practiceClock.start();
      _spokenTurns++;
      _append(VoiceMessage(id: turnId, text: value, child: true));
    }
    state = state.copy(
      phase: VoicePhase.waiting,
      error: '',
      notice: '',
      continuous: false,
      spokenTurns: _spokenTurns,
      isAwaitingFirstReply: true,
      pendingTurnId: turnId,
      pendingTurnKind: PendingTurnKind.text,
      unsentText: deferText ? value : '',
      thinkingStartedAt: DateTime.now(),
    );
    try {
      await connect();
      // A failed preflight or a cancelled turn clears the pending ID. Keep
      // that state instead of masking the connection error with a send error.
      if (!mounted || state.pendingTurnId != turnId) return;
      final transport = _transport;
      if (transport == null || !state.botReady) {
        throw const VoiceFailure('小蓝暂时没准备好，请稍后再试一次。');
      }
      _watchdog(90);
      await transport.send(<String, dynamic>{
        'type': asTopic ? 'topic' : 'text',
        'text': value,
      });
    } catch (error) {
      if (!mounted || state.pendingTurnId != turnId) return;
      _deadline?.cancel();
      state = state.copy(phase: VoicePhase.ready, isAwaitingFirstReply: false);
      _error(error);
    }
  }

  /// Update saved replies only. Page-local greetings aren't conversation turns.
  void storeReplyTranslation(
    String id,
    String translation, {
    String? sourceText,
  }) {
    if (!mounted || translation.trim().isEmpty) return;
    final index = state.messages.indexWhere(
      (message) =>
          !message.child &&
          message.id == id &&
          (sourceText == null || message.text == sourceText),
    );
    if (index < 0 || state.messages[index].translation == translation) return;
    final messages = state.messages.toList();
    messages[index] = messages[index].copy(translation: translation);
    state = state.copy(messages: messages);
  }

  Future<void> cancelPendingTurn() async {
    if (!state.isAwaitingFirstReply) return;
    _releaseClock = null;
    state = state.copy(continuous: false);
    final epoch = _epoch;
    const notice = '已取消等待，可以重新输入。';
    if (state.capturePhase == VoiceCapturePhase.submitting) {
      if (_keepConnected) {
        await _cancelVoiceInput(notice: notice);
        return;
      }
      await pause();
      if (mounted && _epoch == epoch + 1) state = state.copy(notice: notice);
      return;
    }
    _deadline?.cancel();
    try {
      await _transport?.cancelPendingTurn();
    } catch (_) {}
    if (!mounted || epoch != _epoch) return;
    _voiceTurnPending = false;
    state = state.copy(
      phase: state.botReady ? VoicePhase.ready : VoicePhase.connecting,
      isAwaitingFirstReply: false,
      capturePhase: VoiceCapturePhase.idle,
      pendingTurnId: '',
      pendingTurnKind: PendingTurnKind.none,
      thinkingStartedAt: null,
      partial: '',
      notice: notice,
    );
    if (state.botReady) _scheduleIdleRelease();
  }

  void _enqueueAudio(Uint8List bytes, int epoch) {
    if (state.isMuted) return; // audio is already stored on the message
    _audioQueue.add(bytes);
    if (_playing) return;
    _playing = true;
    state = state.copy(phase: VoicePhase.playing);
    unawaited(_drainAudioQueue(epoch, _playbackGen));
  }

  Future<void> _drainAudioQueue(int epoch, int gen) async {
    while (mounted &&
        epoch == _epoch &&
        gen == _playbackGen &&
        _audioQueue.isNotEmpty) {
      final Uint8List bytes = _audioQueue.removeAt(0);
      try {
        await _transport!.play(bytes);
      } catch (error) {
        if (mounted && epoch == _epoch && gen == _playbackGen) {
          state = state.copy(notice: '音频播放失败，可以稍后重播或继续对话。');
        }
      }
    }
    // A stale drain (paused or muted mid-playback) must not touch the phase;
    // whoever invalidated it owns the transition.
    if (!mounted || epoch != _epoch || gen != _playbackGen) return;
    _playing = false;
    await _next(epoch);
  }

  Future<void> _next(int epoch) async {
    if (!mounted || epoch != _epoch || !_serverDone || _playing) return;
    if (state.continuous && state.capturePhase != VoiceCapturePhase.idle) return;
    state = state.copy(phase: VoicePhase.ready);
    // RTC plays remote audio directly and never emits an audio event.
    if (state.continuous && state.error.isEmpty) {
      await startRecording(continuous: true);
    } else {
      _scheduleIdleRelease();
    }
  }

  Future<void> replay(VoiceMessage message) async {
    if (state.isMuted) return;
    if (state.phase != VoicePhase.ready || message.audio == null) return;
    _cancelIdleRelease();
    state = state.copy(continuous: false);
    _serverDone = true;
    _enqueueAudio(message.audio!, _epoch);
  }

  Future<void> playAudio(Uint8List audio) async {
    if (state.isMuted || state.phase != VoicePhase.ready || audio.isEmpty) {
      return;
    }
    _cancelIdleRelease();
    state = state.copy(continuous: false);
    _serverDone = true;
    _enqueueAudio(audio, _epoch);
  }

  /// Starts a fresh local conversation while optionally restoring text history.
  /// Restored messages intentionally contain no audio bytes.
  Future<void> startConversation({
    List<VoiceMessage> messages = const <VoiceMessage>[],
  }) async {
    await pause();
    if (!mounted) return;
    _connectedContext = null;
    _resumeSavedChat = context.kind == ConversationKind.freeChat && messages.isNotEmpty;
    state = VoiceChatState(
      messages: List<VoiceMessage>.unmodifiable(messages),
      isMuted: state.isMuted,
      isTabVisible: state.isTabVisible,
    );
    if (_keepConnected) warmUp();
  }

  List<({bool learner, String text})> _recentDialogue() {
    final recent = state.messages.reversed
        .where((message) => !message.isProvisional && message.text.trim().isNotEmpty)
        .take(6)
        .map((message) {
          final line = message.text.replaceAll(RegExp(r'[\x00-\x1F\s]+'), ' ').trim();
          return (learner: message.child, text: String.fromCharCodes(line.runes.take(240)));
        })
        .where((line) => line.text.isNotEmpty);
    return recent.toList().reversed.toList(growable: false);
  }

  /// Mutes AI audio playback. Recording, recognition and text replies are
  /// unaffected; audio already received stays attached to its message.
  /// Skipped audio is never back-filled after unmuting.
  Future<void> toggleMute() async {
    if (!mounted) return;
    final bool muted = !state.isMuted;
    state = state.copy(isMuted: muted);
    try {
      await _transport?.setPlaybackMuted(muted);
    } catch (_) {}
    if (!muted) return;
    _playbackGen++;
    _audioQueue.clear();
    if (_playing) {
      _playing = false;
      try {
        await _transport?.stopPlayback();
      } catch (_) {}
    }
    if (mounted && state.phase == VoicePhase.playing) {
      state = state.copy(
        phase: _serverDone ? VoicePhase.ready : VoicePhase.waiting,
      );
      if (_serverDone) await _next(_epoch);
    }
  }

  /// Hides the free-chat tab and releases its RTC room immediately.
  /// [grace] remains source-compatible with older callers but is ignored.
  Future<void> deactivate({Duration grace = Duration.zero}) async {
    if (!mounted || !state.isTabVisible) return;
    state = state.copy(
      isTabVisible: false,
      keepAliveDeadline: null,
      isMicrophonePublishing: false,
    );
    await pause();
  }

  /// Keeps the RTC room open while the free-chat tab is visible.
  Future<void> activate({bool? keepConnected}) async {
    if (!mounted) return;
    _keepConnected = keepConnected ?? _keepConnected;
    state = state.copy(isTabVisible: true, keepAliveDeadline: null);
    if (_keepConnected) warmUp();
  }

  void setForeground(bool foreground) {
    _inForeground = foreground;
    if (!foreground) {
      unawaited(pause());
    } else if (_keepConnected) {
      warmUp();
    }
  }

  void _cancelIdleRelease() {
    _idleReleaseTimer?.cancel();
    _idleReleaseTimer = null;
  }

  void _scheduleIdleRelease() {
    _cancelIdleRelease();
    if (_keepConnected ||
        !mounted ||
        !state.isTabVisible ||
        _transport == null ||
        state.phase != VoicePhase.ready) {
      return;
    }
    _idleReleaseTimer = Timer(idleTimeout, () {
      if (mounted && state.phase == VoicePhase.ready) unawaited(pause());
    });
  }

  Future<void> pause() {
    if (_pauseFuture != null) return _pauseFuture!;
    _connectFuture = null;
    return _pauseFuture = _pause().whenComplete(() => _pauseFuture = null);
  }

  Future<void> _pause() async {
    _speechPause?.cancel();
    _deadline?.cancel();
    _cancelIdleRelease();
    _releaseClock = null;
    final bool wasRecording = state.capturePhase != VoiceCapturePhase.idle;
    final bool hadPendingTurn = state.isAwaitingFirstReply;
    _epoch++;
    final VoiceTransport? transport = _transport;
    _transport = null;
    final StreamSubscription<Map<String, dynamic>>? subscription =
        _subscription;
    _subscription = null;
    _playing = false;
    _audioQueue.clear();
    _practiceClock.stop();
    final int seconds = _practiceClock.elapsed.inSeconds;
    final int turns = _spokenTurns;
    _practiceClock.reset();
    _spokenTurns = 0;
    _voiceTurnPending = false;
    await _discardLocalRecording();
    if (mounted) {
      state = state.copy(
        phase: VoicePhase.offline,
        continuous: false,
        partial: '',
        isAwaitingFirstReply: false,
        isMicrophonePublishing: false,
        connectionStage: VoiceConnectionStage.idle,
        isReconnecting: false,
        botReady: false,
        capturePhase: VoiceCapturePhase.idle,
        pendingTurnId: '',
        pendingTurnKind: PendingTurnKind.none,
        thinkingStartedAt: null,
        keepAliveDeadline: null,
      );
    }
    await subscription?.cancel();
    if (wasRecording) {
      try {
        await transport?.cancelRecording();
      } catch (_) {}
    }
    if (hadPendingTurn || wasRecording) {
      try {
        await transport?.cancelPendingTurn();
      } catch (_) {}
    }
    try {
      await transport?.close();
    } catch (_) {}
    if (turns > 0 && savePractice != null) {
      try {
        await savePractice!(context, seconds, turns);
      } catch (_) {
        if (mounted) state = state.copy(error: '本次练习记录保存失败。');
      }
    }
  }

  Future<void> _discardLocalRecording({bool waitForTransportStart = true}) async {
    final recorder = _recorder;
    final start = _recorderStart;
    _recorder = null;
    _recorderStart = null;
    _captureGeneration++;
    _voiceUploadFuture = null;
    try {
      if (recorder != null || waitForTransportStart) await start;
    } catch (_) {}
    try {
      await recorder?.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    _cancelIdleRelease();
    unawaited(pause());
    super.dispose();
  }
}
