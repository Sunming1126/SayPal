import 'dart:async';
import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../chat/data/practice_hint_repository.dart';
import '../../chat/voice/voice_chat_controller.dart';
import '../../chat/widgets/chat_composer.dart';
import '../../chat/widgets/free_chat_translation_sheet.dart';
import '../../chat/widgets/practice_hint_sheet.dart';
import '../../realtime/voice/device_english_speech.dart';
import '../../scenario/providers/recent_practice_provider.dart';
import '../../statistics/providers/statistics_providers.dart';
import '../../realtime/voice/widgets/voice_feedback_widgets.dart';
import '../data/ielts_live_answer.dart';
import '../data/ielts_examiner.dart';
import '../data/ielts_practice_store.dart';
import '../data/ielts_speaking_api.dart';
import '../data/ielts_speaking_capture.dart';
import '../models/ielts_practice_progress.dart';
import '../models/ielts_speaking_mock.dart';
import '../widgets/ielts_examiner_header.dart';
import '../widgets/ielts_feedback_text.dart';
import '../widgets/ielts_practice_dialogue.dart';
import '../widgets/ielts_practice_history.dart';
import '../widgets/ielts_speaking_controls.dart';

class IeltsSpeakingPracticePage extends ConsumerWidget {
  const IeltsSpeakingPracticePage({required this.mock, super.key});
  final IeltsSpeakingMock mock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(ieltsPracticeStoreProvider);
    return _PracticeSession(
      key: ValueKey((mock.id, store)),
      mock: mock,
      store: store,
    );
  }
}

class _PracticeSession extends ConsumerStatefulWidget {
  const _PracticeSession({required this.mock, required this.store, super.key});
  final IeltsSpeakingMock mock;
  final IeltsPracticeStore store;

  @override
  ConsumerState<_PracticeSession> createState() => _PracticeSessionState();
}

class _PracticeSessionState extends ConsumerState<_PracticeSession>
    with WidgetsBindingObserver {
  static const _prepareDuration = Duration(minutes: 1);
  late final IeltsPracticeProgress _progress;
  IeltsSpeakingAttempt get _attempt => _progress.attempt;
  String get _feedback => _progress.feedback;
  bool _loaded = false;
  bool _recordedRecent = false;
  final _composerKey = GlobalKey<ChatComposerState>();
  final _practiceTime = Stopwatch();
  Timer? _draftSave;
  int _messageSequence = 0;
  final _scroll = ScrollController();
  final _reportTitle = GlobalKey();
  final _input = TextEditingController();
  final _messages = <VoiceMessage>[];
  final _showTranslation = <String>{};
  final _translating = <String>{};
  final _clock = Stopwatch();
  final _deviceSpeech = DeviceEnglishSpeech();
  AudioPlayer? _player;
  IeltsSpeakingCapture? _capture;
  Timer? _ticker;
  Duration? _timerDuration;
  final _retryAudio = <String, Uint8List>{};
  Uint8List? get _pendingAudio => _retryAudio[_attempt.questionId];
  VoiceMessage? _pendingVoice;
  bool _muted = false;
  bool _inCall = false;
  String _caption = '';
  bool _cancelling = false;
  bool _examining = false;
  bool get _busy => _cancelling || _pendingVoice != null || _examining;
  bool _offline = false;
  bool _resumePending = false;
  bool _backgrounded = false;
  bool _preferDeviceSpeech = false;
  bool _reportLoading = false;
  int _speechVersion = 0;
  int _reportVersion = 0;
  String _error = '';

  IeltsSpeakingApi get _api => ref.read(ieltsSpeakingApiProvider);
  bool get _longTurn =>
      _attempt.part == IeltsSpeakingPart.longTurn && !_attempt.isFollowUp;
  bool get _preparing =>
      _longTurn &&
      _timerDuration == _prepareDuration &&
      _capture == null &&
      !_attempt.finished;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final progress = await widget.store.load(widget.mock);
      if (!mounted) return;
      _progress = progress;
    } on Exception {
      if (!mounted) return;
      _progress = IeltsPracticeProgress(IeltsSpeakingAttempt(widget.mock));
      _error = '暂时无法读取练习记录，可继续答题。';
    }
    _input.addListener(_draftChanged);
    setState(() {
      _inCall =
          !_backgrounded && !_attempt.finished && ref.read(autoCallProvider);
      _loaded = true;
      _rebuildConversation();
    });
    _resumeQuestion();
  }

  void _draftChanged() {
    if (_examining || _attempt.finished || _attempt.draft == _input.text) {
      return;
    }
    _attempt.setDraft(_input.text);
    _draftSave?.cancel();
    _draftSave = Timer(const Duration(milliseconds: 400), _save);
  }

  void _save() {
    _draftSave?.cancel();
    unawaited(
      widget.store.save(_progress).catchError((Object _) {
        if (mounted) setState(() => _error = '暂时无法保存练习记录，请稍后重试。');
      }),
    );
  }

  void _flushDraft() {
    if (_draftSave?.isActive ?? false) _save();
  }

  void _rebuildConversation() {
    _messages.clear();
    _showTranslation.clear();
    for (final answer in _attempt.reportAnswers) {
      // A later part can already have answers from a single-part practice.
      if ((answer['part'] as int) > _attempt.part.index + 1) break;
      _addMessage(answer['question'] as String);
      _addMessage(answer['answer'] as String, child: true);
    }
    if (!_attempt.finished) _addQuestion();
    _restoreDraft();
  }

  void _addMessage(String text, {bool child = false}) {
    _messages.add(
      VoiceMessage(
        id: '${child ? 'answer' : 'question'}-${_messageSequence++}',
        text: text,
        child: child,
      ),
    );
  }

  void _restoreDraft() {
    final draft = _attempt.draft;
    _input.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    if (draft.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _input.text.isNotEmpty) {
          _composerKey.currentState?.openKeyboard();
        }
      });
    }
  }

  void _resumeQuestion() {
    _scrollToLatest();
    _resumePending = false;
    _practiceTime
      ..stop()
      ..reset();
    if (_attempt.finished) {
      _inCall = false;
      unawaited(_stopSpeech());
      return;
    }
    if (_backgrounded) {
      _resumePending = true;
      return;
    }
    _practiceTime.start();
    unawaited(_playCurrentQuestion());
  }

  Future<void> _playCurrentQuestion() async {
    final question = _messages.last;
    final version = _speechVersion + 1;
    await _playQuestion(question);
    if (mounted &&
        _inCall &&
        version == _speechVersion &&
        !_preparing &&
        _messages.last.id == question.id) {
      await _startRecording();
    }
    if (mounted && _preparing && _messages.last.id == question.id) {
      _startTimer(_prepareDuration);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) return;
    _backgrounded = state != AppLifecycleState.resumed;
    if (!_loaded) return;
    if (state == AppLifecycleState.resumed && !_attempt.finished && !_busy) {
      if (_resumePending) {
        _resumeQuestion();
      } else {
        _practiceTime.start();
        if (_preparing && _ticker != null) _clock.start();
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      setState(() => _inCall = false);
      _practiceTime.stop();
      if (_preparing) _clock.stop();
      _flushDraft();
      unawaited(_stopSpeech());
      if (_capture != null && !_busy) unawaited(_cancelRecording());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _flushDraft();
    _scroll.dispose();
    _input.dispose();
    final capture = _capture;
    if (capture != null) unawaited(capture.dispose());
    final player = _player;
    if (player != null) unawaited(player.dispose());
    unawaited(_deviceSpeech.stop());
    super.dispose();
  }

  void _addQuestion() {
    _addMessage(_attempt.question);
    if (_longTurn && !_attempt.prepared) _timerDuration = _prepareDuration;
  }

  void _readyToSpeak() {
    setState(() {
      _attempt.prepared = true;
      _clearTimer();
    });
    _save();
    if (_inCall) unawaited(_startRecording());
  }

  void _startTimer(Duration duration) {
    _clearTimer();
    _timerDuration = duration;
    if (!_backgrounded) _clock.start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_backgrounded) return;
      if (_clock.elapsed >= duration) {
        if (_capture != null) {
          unawaited(_submitRecording());
        } else {
          _readyToSpeak();
        }
        return;
      }
      setState(() {});
    });
  }

  void _clearTimer() {
    _ticker?.cancel();
    _ticker = null;
    _timerDuration = null;
    _clock
      ..stop()
      ..reset();
  }

  Future<void> _stopSpeech() async {
    _speechVersion++;
    await _deviceSpeech.stop();
    await _player?.stop();
  }

  Future<void> _playQuestion(
    VoiceMessage question, {
    bool manual = false,
  }) async {
    final version = ++_speechVersion;
    if (_muted) return;
    bool isCurrent() =>
        mounted && version == _speechVersion && _capture == null;
    try {
      await _deviceSpeech.stop();
      await _player?.stop();
      if (!isCurrent()) return;
      if (_preferDeviceSpeech) {
        if (await _deviceSpeech.speak(question.text, isCurrent: isCurrent)) {
          return;
        }
        if (!isCurrent()) return;
        _preferDeviceSpeech = false;
      }
      final audio = question.audio ?? await _api.speak(question.text);
      if (!isCurrent()) return;
      final index = _messages.indexWhere(
        (message) => message.id == question.id,
      );
      if (index == -1) return;
      setState(() => _messages[index] = _messages[index].copy(audio: audio));
      final player = _player ??= AudioPlayer();
      await player.stop();
      if (!mounted || version != _speechVersion) return;
      final finished = _inCall
          ? player.onPlayerComplete.first
                .timeout(const Duration(seconds: 60), onTimeout: () {})
                .catchError((Object _) {})
          : null;
      await player.play(BytesSource(audio, mimeType: 'audio/mpeg'));
      await finished;
    } on Exception {
      if (isCurrent() &&
          await _deviceSpeech.speak(question.text, isCurrent: isCurrent)) {
        if (isCurrent()) _preferDeviceSpeech = true;
        return;
      }
      if (manual && isCurrent()) {
        setState(() => _error = '题目音频暂时无法播放，请重试。');
      }
    }
  }

  Future<void> _translateQuestion(VoiceMessage question) async {
    setState(() {
      if (!_showTranslation.add(question.id)) {
        _showTranslation.remove(question.id);
      }
    });
    if (!_showTranslation.contains(question.id) ||
        question.translation.isNotEmpty ||
        !_translating.add(question.id)) {
      return;
    }
    try {
      final translation = await _api.translate(question.text);
      if (!mounted) return;
      final index = _messages.indexWhere(
        (message) => message.id == question.id,
      );
      if (index != -1) {
        setState(
          () => _messages[index] = _messages[index].copy(
            translation: translation,
          ),
        );
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _showTranslation.remove(question.id);
          _error = '题目暂时无法翻译，请重试。';
        });
      }
    } finally {
      _translating.remove(question.id);
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        final title = _reportTitle.currentContext;
        if (title != null) {
          unawaited(
            Scrollable.ensureVisible(
              title,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            ),
          );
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
    });
  }

  Future<void> _selectPart(IeltsSpeakingPart? selected) async {
    if (_busy || _capture != null || _reportLoading) return;
    if (selected == null && !_attempt.singlePart) return;
    if (selected == _attempt.part) {
      if (_attempt.singlePart) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('只练 ${selected!.label}？'),
          content: const Text('已答内容和草稿会保留。本部分结束后生成单项报告，随时可以切回整套模拟。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('保持整套'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('切为单项'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    _changeScope(() {
      if (selected == null) {
        _attempt.selectFullMock();
      } else {
        _attempt.selectPart(selected, confirmSingle: true);
      }
    });
  }

  void _restart() {
    _changeScope(() {
      if (_attempt.singlePart) {
        _retryAudio.removeWhere(
          (id, _) => id.startsWith('${_attempt.part.index}-'),
        );
      } else {
        _retryAudio.clear();
      }
      _progress.restart();
    });
  }

  void _changeScope(VoidCallback change) {
    FocusScope.of(context).unfocus();
    _reportVersion++;
    setState(() {
      _error = '';
      _offline = false;
      _clearTimer();
      change();
      _rebuildConversation();
    });
    _resumeQuestion();
    _recordStatistics();
    _save();
  }

  void _recordStatistics() {
    final stats = _attempt.takeStatistics();
    if (stats == null) return;
    unawaited(
      recordFinishedSession(
            ref,
            feature: '雅思口语',
            durationSeconds: stats.seconds,
            speakingTurns: stats.speakingTurns,
            pronunciationScore: 0,
            fluencyScore: 0,
          )
          .then((_) {
            if (mounted) ref.invalidate(statisticsSummaryProvider);
          })
          .catchError((Object _) {
            if (mounted) setState(() => _error = '本次学习统计未能保存。');
          }),
    );
  }

  Future<void> _startRecording() async {
    if (_attempt.finished ||
        _preparing ||
        _busy ||
        _capture != null ||
        _backgrounded) {
      return;
    }
    final duration = _attempt.recordingLimit;
    late final IeltsSpeakingCapture capture;
    capture = IeltsSpeakingCapture(
      ref.read(ieltsRecorderFactoryProvider)(duration),
      () {
        if (mounted && !_backgrounded && identical(_capture, capture)) {
          unawaited(_submitRecording());
        }
      },
      live: _inCall
          ? IeltsLiveAnswer(
              ref.read(ieltsCaptionFactoryProvider),
              (text) {
                if (mounted && identical(_capture, capture)) {
                  setState(() => _caption = text);
                }
              },
              () {
                if (mounted && identical(_capture, capture)) {
                  unawaited(_submitRecording());
                }
              },
              Duration(milliseconds: _longTurn ? 4000 : 1800),
            )
          : null,
      beforeStart: _stopSpeech,
    );
    setState(() {
      _error = '';
      _caption = '';
      _capture = capture;
    });
    try {
      await capture.started;
      if (mounted && identical(_capture, capture) && !_busy) {
        setState(() => _startTimer(duration));
      }
    } on Exception {
      if (mounted && identical(_capture, capture)) {
        await _cancelRecording();
        if (mounted) {
          setState(() => _error = '无法开始录音，请检查麦克风权限后重试。');
        }
      }
    }
  }

  Future<void> _cancelRecording() async {
    final capture = _capture;
    if (capture == null || _busy) return;
    setState(() {
      _capture = null;
      _inCall = false;
      _cancelling = true;
      _clearTimer();
    });
    try {
      await capture.dispose();
    } finally {
      if (mounted) {
        setState(() => _cancelling = false);
        if (!_backgrounded && !_attempt.finished) _practiceTime.start();
      }
    }
  }

  Future<void> _submitRecording({bool retry = false}) async {
    final capture = _capture;
    // A late pointer-up after an automatic submission must never retry audio.
    if (_busy || _backgrounded || _attempt.finished || _preparing) return;
    if (retry ? capture != null || _pendingAudio == null : capture == null) {
      return;
    }
    final questionId = _attempt.questionId;
    // Network time spent transcribing an answer is not learner practice.
    _practiceTime.stop();
    setState(() {
      _clearTimer();
      _capture = null;
      _pendingVoice = VoiceMessage(
        id: 'answer-${_messageSequence++}',
        child: true,
        text: _inCall && _caption.isNotEmpty ? _caption : '语音消息',
        isProvisional: true,
      );
      _offline = false;
      _error = '';
    });
    _scrollToLatest();
    final String answer;
    final int audioSeconds;
    try {
      final pcm = capture == null ? _pendingAudio! : await capture.finish();
      if (!mounted) return;
      if (pcm.length < 3200) {
        _recordingFailed('录音太短，请再回答一次。');
        return;
      }
      _retryAudio[questionId] = pcm;
      // Signed 16-bit mono at 16 kHz. Count the recording once even if
      // transcription needs a retry or question playback was slow.
      audioSeconds = (pcm.length / 32000).ceil();
      answer = (await _api.transcribe(pcm)).trim();
      if (!mounted) return;
      _retryAudio.remove(questionId);
      if (answer.isEmpty) {
        _recordingFailed('没有听清，请再回答一次。');
        return;
      }
    } on Exception {
      if (mounted) {
        _recordingFailed(
          _pendingAudio == null ? '无法读取录音，请检查麦克风权限后重试。' : '暂时无法转写录音，请重试。',
        );
      }
      return;
    }
    await _acceptAnswer(answer, audioSeconds: audioSeconds);
  }

  void _recordingFailed(String message) {
    setState(() {
      _inCall = false;
      _pendingVoice = null;
      _error = message;
    });
    if (!_backgrounded) _practiceTime.start();
  }

  Future<void> _acceptAnswer(String answer, {int? audioSeconds}) async {
    final questionId = _attempt.questionId;
    final part = _attempt.part;
    _practiceTime.stop();
    final seconds = _practiceTime.elapsed.inSeconds;
    final examSeconds = audioSeconds ?? seconds;
    unawaited(_stopSpeech());
    setState(() {
      _error = '';
      _examining = true;
      _offline = false;
      // Save a recoverable draft before waiting for the examiner. No audio
      // needs to leave memory if the user navigates away mid-request.
      _attempt.setDraft(answer);
      _input.clear();
      // Reuse the provisional bubble's identity so the text replaces it in
      // place, without animating a second message into the conversation.
      _messages.add(
        VoiceMessage(
          id: _pendingVoice?.id ?? 'answer-${_messageSequence++}',
          text: answer,
          child: true,
        ),
      );
      _pendingVoice = null;
      _retryAudio.remove(questionId);
    });
    _save();
    _scrollToLatest();
    final decision = await ref
        .read(ieltsExaminerProvider)
        .decide(_attempt, answer, elapsedSeconds: examSeconds);
    if (!mounted || _attempt.questionId != questionId) return;
    setState(() {
      _attempt.submit(
        answer,
        typed: audioSeconds == null,
        seconds: seconds,
        examSeconds: examSeconds,
        followUp: decision.followUp,
        nextQuestion: decision.nextQuestion,
      );
      _examining = false;
      _offline = decision.offline;
      if (_attempt.part != part) {
        _rebuildConversation();
      } else {
        if (!_attempt.finished) _addQuestion();
        _restoreDraft();
      }
    });
    if (!_recordedRecent) {
      _recordedRecent = true;
      unawaited(
        ref.read(recentPracticeProvider.notifier).record((
          title: widget.mock.title,
          route: '/scenario/ielts-speaking/${widget.mock.id}',
          tutoring: false,
        )),
      );
    }
    _recordStatistics();
    _save();
    if (_preparing || _attempt.finished) FocusScope.of(context).unfocus();
    _resumeQuestion();
    if (_attempt.finished) unawaited(_loadReport());
  }

  void _submitText(String answer) {
    if (_busy ||
        _capture != null ||
        _preparing ||
        _attempt.finished ||
        answer.trim().isEmpty) {
      return;
    }
    unawaited(_acceptAnswer(answer));
  }

  void _showHint() {
    if (_busy || _capture != null || _attempt.finished) return;
    FocusScope.of(context).unfocus();
    unawaited(_stopSpeech());
    final repository = ref.read(practiceHintRepositoryProvider);
    final payload = <String, dynamic>{
      'mode': 'ielts',
      'part': _attempt.part.index + 1,
      'question': _attempt.question,
      'dialogue': _attempt.hintDialogue,
      if (_attempt.isFollowUp) 'followUp': true,
      if (_longTurn) 'cue': widget.mock.bullets.join('\n'),
      if (_attempt.part == IeltsSpeakingPart.discussion) 'cue': widget.mock.cue,
    };
    unawaited(
      showPracticeHint(
        context,
        load: repository.loader(payload),
        input: _input,
        composerKey: _composerKey,
        allowInsert: !_preparing,
      ),
    );
  }

  Future<void> _loadReport() async {
    if (!_attempt.hasAnswers || _reportLoading) return;
    final version = ++_reportVersion;
    setState(() {
      _reportLoading = true;
      _error = '';
    });
    try {
      final feedback = await _api.feedback(_attempt.reportAnswers);
      if (mounted && version == _reportVersion) {
        setState(() => _progress.addReport(feedback));
        _save();
      }
    } on Exception {
      if (mounted && version == _reportVersion) {
        setState(() => _error = '暂时无法生成练习报告，请重试。');
      }
    } finally {
      if (mounted && version == _reportVersion) {
        setState(() => _reportLoading = false);
        _scrollToLatest();
      }
    }
  }

  Future<void> _openTranslation() async {
    try {
      await _stopSpeech();
    } on Exception {
      // Translation remains available if stopping playback failed.
    }
    if (mounted) await showFreeChatTranslation(context, allowReadAloud: false);
  }

  int get _timerSeconds {
    final left = (_timerDuration! - _clock.elapsed).inMilliseconds;
    return ((left + 999) ~/ 1000).clamp(0, 120);
  }

  Future<void> _showHistory() async {
    FocusScope.of(context).unfocus();
    _practiceTime.stop();
    unawaited(_stopSpeech());
    await showIeltsPracticeHistory(context, _progress);
    if (mounted && !_attempt.finished) _practiceTime.start();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final recording = _capture != null && !_busy;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canAnswer = !_attempt.finished && !_preparing && !_busy;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFF),
      appBar: AppBar(
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const IeltsExaminerTitle(),
        actions: [
          IconButton(
            tooltip: _muted ? '打开声音' : '关闭声音',
            icon: Icon(
              _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            ),
            onPressed: () {
              setState(() => _muted = !_muted);
              if (_muted) {
                unawaited(_stopSpeech());
                if (_inCall && !_preparing) unawaited(_startRecording());
              }
            },
          ),
          IconButton(
            tooltip: '练习记录',
            onPressed: _inCall || recording || _busy ? null : _showHistory,
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          IeltsExaminerHeader(attempt: _attempt),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IeltsPracticeDialogue(
                    messages: _messages,
                    pendingVoice: _pendingVoice,
                    cue: _longTurn && !_attempt.finished && !_examining
                        ? widget.mock
                        : null,
                    canReplay: !_inCall && !recording && !_busy,
                    translations: _showTranslation,
                    onReplay: (message) =>
                        unawaited(_playQuestion(message, manual: true)),
                    onTranslate: (message) =>
                        unawaited(_translateQuestion(message)),
                    examining: _examining,
                    reporting: _reportLoading,
                    offline: _offline,
                  ),
                  if (_feedback.isNotEmpty)
                    Card(
                      key: _reportTitle,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI 练习反馈',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            IeltsFeedbackText(_feedback),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_inCall && recording && _caption.isNotEmpty)
            VoiceLiveTranscript(text: _caption),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _error,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (_pendingAudio != null && !_busy && !recording)
            TextButton(
              onPressed: () => unawaited(_submitRecording(retry: true)),
              child: const Text('重试转写'),
            ),
          if (_attempt.finished && !_reportLoading && _feedback.isEmpty)
            TextButton(onPressed: _loadReport, child: const Text('生成练习报告')),
          if (!keyboardOpen)
            IeltsSpeakingControls(
              part: _attempt.part,
              singlePart: _attempt.singlePart,
              canChangePart:
                  !_inCall && !recording && !_busy && !_reportLoading,
              onSelectPart: _selectPart,
              onTranslate: _inCall || recording || _busy
                  ? null
                  : _openTranslation,
            ),
          if (_preparing)
            IeltsTurnTimer(seconds: _timerSeconds, onReady: _readyToSpeak),
          SafeArea(
            top: false,
            child: _attempt.finished
                ? Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: _reportLoading ? null : _restart,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(
                          _attempt.singlePart
                              ? '重练 ${_attempt.part.label}'
                              : '重练整套',
                        ),
                      ),
                      if (_attempt.singlePart)
                        FilledButton(
                          onPressed: _reportLoading
                              ? null
                              : () => _selectPart(null),
                          child: const Text('继续整套模拟'),
                        ),
                    ],
                  )
                : ChatComposer(
                    key: _composerKey,
                    input: _input,
                    maxTextLength: 1500,
                    placeholder: '输入英文回答',
                    ready: canAnswer,
                    messageScroll: _scroll,
                    inCall: _inCall,
                    onCall: () {
                      setState(() => _inCall = !_inCall);
                      if (_inCall) {
                        unawaited(_startRecording());
                      } else {
                        unawaited(_cancelRecording());
                        if (!_preparing) unawaited(_stopSpeech());
                      }
                    },
                    canOpenKeyboard: canAnswer,
                    recording: recording,
                    voiceHeader: _preparing || _busy
                        ? null
                        : recording
                        ? IeltsTurnTimer(
                            seconds: _timerDuration == null
                                ? _attempt.recordingLimit.inSeconds
                                : _timerSeconds,
                            onReady: null,
                          )
                        : IeltsRecordingLimit(limit: _attempt.recordingLimit),
                    tapToRecord: _longTurn,
                    cancelBySlidingUp: true,
                    onHint: recording || _busy || _attempt.finished
                        ? null
                        : _showHint,
                    onMicStart: () => unawaited(_startRecording()),
                    onMicRelease: () => unawaited(_submitRecording()),
                    onMicCancel: () => unawaited(_cancelRecording()),
                    onSendText: _submitText,
                  ),
          ),
        ],
      ),
    );
  }
}
