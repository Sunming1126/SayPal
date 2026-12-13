import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../chat/data/practice_hint_repository.dart';
import '../../chat/voice/voice_chat_controller.dart';
import '../../chat/widgets/chat_composer.dart';
import '../../chat/widgets/chat_message_bubble.dart';
import '../../chat/widgets/free_chat_translation_sheet.dart';
import '../../chat/widgets/practice_hint_sheet.dart';
import '../../realtime/voice/device_english_speech.dart';
import '../data/ielts_speaking_api.dart';
import '../data/ielts_speaking_capture.dart';
import '../models/ielts_speaking_mock.dart';
import '../widgets/ielts_speaking_controls.dart';

class IeltsSpeakingPracticePage extends ConsumerStatefulWidget {
  const IeltsSpeakingPracticePage({required this.mock, super.key});

  final IeltsSpeakingMock mock;

  @override
  ConsumerState<IeltsSpeakingPracticePage> createState() =>
      _IeltsSpeakingPracticePageState();
}

class _IeltsSpeakingPracticePageState
    extends ConsumerState<IeltsSpeakingPracticePage>
    with WidgetsBindingObserver {
  static const _prepareDuration = Duration(minutes: 1);
  static const _longTurnDuration = Duration(minutes: 2);
  static const _shortTurnDuration = Duration(minutes: 1);
  late final _attempt = IeltsSpeakingAttempt(widget.mock);
  final _scroll = ScrollController();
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
  Uint8List? _pendingAudio;
  bool _busy = false;
  bool _preferDeviceSpeech = false;
  bool _reportLoading = false;
  int _speechVersion = 0;
  int _reportVersion = 0;
  String _error = '';
  String _feedback = '';

  IeltsSpeakingApi get _api => ref.read(ieltsSpeakingApiProvider);
  bool get _longTurn => _attempt.part == IeltsSpeakingPart.longTurn;
  bool get _preparing =>
      _longTurn &&
      _timerDuration == _prepareDuration &&
      _capture == null &&
      !_attempt.finished;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _addQuestion();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_playQuestion(_messages.last));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_stopSpeech());
      if (_capture != null && !_busy) unawaited(_cancelRecording());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _scroll.dispose();
    _input.dispose();
    final capture = _capture;
    if (capture != null && !_busy) unawaited(capture.dispose());
    final player = _player;
    if (player != null) unawaited(player.dispose());
    unawaited(_deviceSpeech.stop());
    super.dispose();
  }

  void _addQuestion() {
    _messages.add(
      VoiceMessage(
        id: 'question-${_messages.length}',
        text: _attempt.question,
        child: false,
      ),
    );
    if (_longTurn) _startTimer(_prepareDuration);
  }

  void _startTimer(Duration duration) {
    _clearTimer();
    _timerDuration = duration;
    _clock.start();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_clock.elapsed >= duration) {
        if (_capture != null) {
          unawaited(_submitRecording());
        } else {
          setState(_clearTimer);
        }
        return;
      }
      setState(() {});
    });
  }

  void _clearTimer() {
    _ticker?.cancel();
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
      await player.play(BytesSource(audio, mimeType: 'audio/mpeg'));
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

  void _selectPart(IeltsSpeakingPart part) {
    if (_busy || _capture != null) return;
    _input.clear();
    _reportVersion++;
    setState(() {
      _pendingAudio = null;
      _error = '';
      _feedback = '';
      _reportLoading = false;
      _clearTimer();
      _attempt.selectPart(part);
      _addQuestion();
    });
    _scrollToLatest();
    unawaited(_playQuestion(_messages.last));
  }

  Future<void> _startRecording() async {
    if (_attempt.finished || _preparing || _busy || _capture != null) return;
    final duration = _longTurn ? _longTurnDuration : _shortTurnDuration;
    final capture = IeltsSpeakingCapture(
      duration,
      () => unawaited(_submitRecording()),
      beforeStart: _stopSpeech,
    );
    setState(() {
      _error = '';
      _pendingAudio = null;
      _capture = capture;
    });
    try {
      await capture.started;
      if (mounted && identical(_capture, capture) && !_busy && _longTurn) {
        setState(() => _startTimer(duration));
      }
    } on Exception {
      if (identical(_capture, capture) && !_busy) {
        await capture.dispose();
        if (mounted) {
          setState(() {
            _capture = null;
            _error = '无法开始录音，请检查麦克风权限后重试。';
          });
        }
      }
    }
  }

  Future<void> _cancelRecording() async {
    final capture = _capture;
    if (capture == null || _busy) return;
    setState(() {
      _busy = true;
      _clearTimer();
    });
    try {
      await capture.dispose();
    } finally {
      if (mounted) {
        setState(() {
          _capture = null;
          _busy = false;
        });
      }
    }
  }

  Future<void> _submitRecording() async {
    final capture = _capture;
    final pending = _pendingAudio;
    if (_busy || (capture == null && pending == null)) return;
    setState(() {
      _clearTimer();
      _busy = true;
      _error = '';
    });
    try {
      final pcm = pending ?? await capture!.finish();
      if (!mounted) return;
      if (pcm.length < 3200) {
        setState(() => _error = '录音太短，请再回答一次。');
        return;
      }
      _pendingAudio = pcm;
      final answer = await _api.transcribe(pcm);
      if (!mounted) return;
      _pendingAudio = null;
      if (answer.isEmpty) {
        setState(() => _error = '没有听清，请再回答一次。');
        return;
      }
      _acceptAnswer(answer);
    } on Exception {
      if (mounted) setState(() => _error = '暂时无法转写录音，请重试。');
    } finally {
      await capture?.dispose();
      if (mounted) {
        setState(() {
          _capture = null;
          _busy = false;
        });
        if (_attempt.finished) {
          unawaited(_loadReport());
        } else if (_error.isEmpty) {
          unawaited(_playQuestion(_messages.last));
        }
      }
    }
  }

  void _acceptAnswer(String answer, {bool typed = false}) {
    setState(() {
      _messages.add(
        VoiceMessage(
          id: 'answer-${_messages.length}',
          text: answer,
          child: true,
        ),
      );
      _attempt.submit(answer, typed: typed);
      if (!_attempt.finished) _addQuestion();
    });
    if (_preparing || _attempt.finished) FocusScope.of(context).unfocus();
    _scrollToLatest();
  }

  void _submitText(String answer) {
    if (_busy || _capture != null || _preparing || _attempt.finished) return;
    _input.clear();
    _pendingAudio = null;
    _error = '';
    _acceptAnswer(answer, typed: true);
    if (_attempt.finished) {
      unawaited(_stopSpeech());
      unawaited(_loadReport());
    } else {
      unawaited(_playQuestion(_messages.last));
    }
  }

  void _showHint() {
    if (_busy || _capture != null || _attempt.finished) return;
    FocusScope.of(context).unfocus();
    final repository = ref.read(practiceHintRepositoryProvider);
    final payload = <String, dynamic>{
      'mode': 'ielts',
      'part': _attempt.part.index + 1,
      'question': _attempt.question,
      if (_longTurn) 'cue': widget.mock.bullets.join('\n'),
    };
    unawaited(
      showPracticeHint(context, load: () => repository.generate(payload)),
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
        setState(() => _feedback = feedback);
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

  String get _timerLabel {
    final left = (_timerDuration! - _clock.elapsed).inMilliseconds;
    final seconds = ((left + 999) ~/ 1000).clamp(0, 120);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final recording = _capture != null && !_busy;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canAnswer = !_attempt.finished && !_preparing && !_busy;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFF),
      appBar: AppBar(title: const Text('雅思口语')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              '${widget.mock.title} · ${_attempt.part.label}'
              '${_attempt.finished ? ' · 已完成' : ' · ${_attempt.questionIndex + 1}/${_attempt.questionCount}'}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              children: [
                for (final message in _messages)
                  ChatMessageBubble(
                    key: ValueKey(message.id),
                    message: message,
                    source: '雅思口语',
                    canReplay: !recording && !_busy,
                    canFetchAudio: true,
                    translated: _showTranslation.contains(message.id),
                    onReplay: () =>
                        unawaited(_playQuestion(message, manual: true)),
                    onTranslation: () => unawaited(_translateQuestion(message)),
                  ),
                if (_feedback.isNotEmpty)
                  Card(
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
                          SelectableText(_feedback),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_longTurn && !_attempt.finished && !keyboardOpen)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final bullet in widget.mock.bullets) Text('• $bullet'),
                    if (_timerDuration != null)
                      Row(
                        children: [
                          Text('${_preparing ? '准备' : '陈述'} · $_timerLabel'),
                          if (_preparing)
                            TextButton(
                              onPressed: () => setState(_clearTimer),
                              child: const Text('准备好了'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          if (_busy || _reportLoading) const LinearProgressIndicator(),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _error,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (_pendingAudio != null && !_busy)
            TextButton(
              onPressed: () => unawaited(_submitRecording()),
              child: const Text('重试转写'),
            ),
          if (_attempt.finished && !_reportLoading && _feedback.isEmpty)
            TextButton(onPressed: _loadReport, child: const Text('生成练习报告')),
          if (!keyboardOpen)
            IeltsSpeakingControls(
              part: _attempt.part,
              canChangePart: !recording && !_busy,
              onSelectPart: _selectPart,
              onTranslate: recording || _busy ? null : _openTranslation,
            ),
          SafeArea(
            top: false,
            child: ChatComposer(
              key: const ValueKey('ielts-speaking-composer'),
              input: _input,
              maxTextLength: 1500,
              placeholder: '输入英文回答',
              ready: canAnswer,
              canOpenKeyboard: canAnswer,
              recording: recording,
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
