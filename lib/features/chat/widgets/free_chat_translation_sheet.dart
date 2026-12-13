import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../realtime/voice/device_english_speech.dart';
import '../../realtime/voice/widgets/hold_to_talk.dart';
import '../voice/voice_chat_controller.dart';
import '../voice/voice_chat_providers.dart';

Future<void> showFreeChatTranslation(
  BuildContext context, {
  bool allowReadAloud = true,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _TranslationSheet(allowReadAloud: allowReadAloud),
);

class _TranslationSheet extends ConsumerStatefulWidget {
  const _TranslationSheet({required this.allowReadAloud});

  final bool allowReadAloud;
  @override
  ConsumerState<_TranslationSheet> createState() => _TranslationSheetState();
}

class _TranslationSheetState extends ConsumerState<_TranslationSheet> {
  final _input = TextEditingController();
  final _deviceSpeech = DeviceEnglishSpeech();
  AudioPlayer? _player;
  late final VoiceChatController _chat = ref.read(voiceChatProvider.notifier);
  Uint8List? _pronunciation;
  String _translation = '', _error = '';
  bool _translating = false, _loadingAudio = false, _holding = false;
  int _version = 0;

  @override
  void dispose() {
    _input.dispose();
    if (_holding) unawaited(_chat.cancelRecording());
    final player = _player;
    if (player != null) unawaited(player.dispose());
    unawaited(_deviceSpeech.stop());
    super.dispose();
  }

  void _reset() {
    ++_version;
    _translation = '';
    _error = '';
    _pronunciation = null;
    _translating = false;
    _loadingAudio = false;
    final player = _player;
    if (player != null) unawaited(player.stop());
    unawaited(_deviceSpeech.stop());
  }

  Future<void> _translate() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _reset();
      _translating = true;
    });
    final version = _version;
    try {
      final result = await ref.read(rtcVoiceSessionApiProvider).post(
        'translate',
        {'text': _input.text.trim(), 'target': 'en'},
        timeout: const Duration(seconds: 16),
      );
      final text = result['translation'];
      if (result['target'] != 'en' || text is! String || text.trim().isEmpty) {
        throw const FormatException('Missing English translation');
      }
      if (mounted && version == _version) {
        setState(() => _translation = text.trim());
      }
    } on Exception {
      if (mounted && version == _version) {
        setState(() => _error = '暂时无法翻译，请重试。');
      }
    } finally {
      if (mounted && version == _version) setState(() => _translating = false);
    }
  }

  Future<void> _speak() async {
    final version = _version;
    setState(() {
      _loadingAudio = true;
      _error = '';
    });
    try {
      var data = _pronunciation;
      if (data == null) {
        final result = await ref.read(rtcVoiceSessionApiProvider).post(
          'speak',
          {'text': _translation},
          timeout: const Duration(seconds: 32),
        );
        final encoded = result['audio'];
        if (encoded is! String || encoded.isEmpty) {
          throw const FormatException('Missing audio');
        }
        data = base64Decode(encoded);
      }
      if (!mounted || version != _version) return;
      _pronunciation = data;
      if (_holding ||
          (widget.allowReadAloud &&
              !ref.read(voiceChatProvider).canStartTurn)) {
        return;
      }
      final player = _player ??= AudioPlayer();
      await player.stop();
      if (!mounted || version != _version || _holding) return;
      await player.play(BytesSource(data, mimeType: 'audio/mpeg'));
    } on Exception {
      if (mounted && version == _version) {
        if (!widget.allowReadAloud &&
            await _deviceSpeech.speak(
              _translation,
              isCurrent: () => mounted && version == _version,
            )) {
          return;
        }
        if (!mounted || version != _version) return;
        setState(() => _error = '暂时无法播放发音，可以稍后重试。');
      }
    } finally {
      if (mounted && version == _version) setState(() => _loadingAudio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canStartTurn =
        !widget.allowReadAloud || ref.watch(voiceChatProvider).canStartTurn;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 14,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('跟读翻译', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextField(
                      controller: _input,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 500,
                      onChanged: (_) => setState(_reset),
                      decoration: const InputDecoration(
                        hintText: '输入你想用英文表达的句子',
                        border: InputBorder.none,
                        filled: false,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _translating || _input.text.trim().isEmpty
                            ? null
                            : _translate,
                        child: Text(_translating ? '翻译中…' : '翻译'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_translation.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Card(
                  color: AppColors.primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 5, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            _translation,
                            style: const TextStyle(fontSize: 17),
                          ),
                        ),
                        IconButton(
                          tooltip: '播放英文发音',
                          icon: _loadingAudio
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.volume_up_rounded),
                          onPressed: _loadingAudio || _holding || !canStartTurn
                              ? null
                              : _speak,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            const SizedBox(height: 14),
            if (widget.allowReadAloud)
              HoldToTalk(
                enabled: _translation.isNotEmpty && (canStartTurn || _holding),
                cancelBySlidingUp: true,
                onStart: () {
                  final player = _player;
                  if (player != null) unawaited(player.stop());
                  setState(() => _holding = true);
                  unawaited(_chat.startRecording());
                },
                onRelease: () {
                  _holding = false;
                  unawaited(_chat.endRecording());
                  Navigator.of(context).pop();
                },
                onCancel: () {
                  setState(() => _holding = false);
                  unawaited(_chat.cancelRecording());
                },
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: _holding
                          ? AppColors.coralSoft
                          : AppColors.primarySoft,
                      child: Icon(
                        _holding ? Icons.mic_rounded : Icons.mic_none_rounded,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _holding ? '松手发送 · 上滑取消' : '按住跟读 · 上滑取消',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
