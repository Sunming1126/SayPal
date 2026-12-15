import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../realtime/voice/device_english_speech.dart';
import '../../vocabulary/models/vocab_models.dart';
import '../../vocabulary/providers/vocabulary_providers.dart';
import '../models/practice_hint.dart';
import 'chat_composer.dart';

Future<void> showPracticeHint(
  BuildContext context, {
  required Future<String> Function() load,
  TextEditingController? input,
  GlobalKey<ChatComposerState>? composerKey,
  bool allowInsert = true,
}) async {
  final expression = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _PracticeHintSheet(
      load: load,
      canInsert: allowInsert && input != null && composerKey != null,
    ),
  );
  if (!context.mounted || expression == null || input == null) return;
  final composer = composerKey?.currentState;
  if (composer == null || !identical(composer.widget.input, input)) return;
  final value = input.text;
  final joined = value.isEmpty || value.endsWith(' ') || value.endsWith('\n')
      ? '$value$expression'
      : '$value $expression';
  if (joined.characters.length > composer.widget.maxTextLength) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('加上这句会超过字数限制，已保留原来的回答。')));
    return;
  }
  input.value = TextEditingValue(
    text: joined,
    selection: TextSelection.collapsed(offset: joined.length),
  );
  composer.openKeyboard();
}

class _PracticeHintSheet extends ConsumerStatefulWidget {
  const _PracticeHintSheet({required this.load, required this.canInsert});

  final Future<String> Function() load;
  final bool canInsert;

  @override
  ConsumerState<_PracticeHintSheet> createState() => _PracticeHintSheetState();
}

class _PracticeHintSheetState extends ConsumerState<_PracticeHintSheet> {
  final _speech = DeviceEnglishSpeech();
  late Future<PracticeHint> _hint = widget.load().then(PracticeHint.parse);
  int _revision = 0;
  bool _saving = false;
  String _notice = '';
  Future<String>? _translation;
  bool _showTranslation = false;

  @override
  void dispose() {
    _revision++;
    unawaited(_speech.stop());
    super.dispose();
  }

  void _refresh() {
    _revision++;
    unawaited(_speech.stop());
    setState(() {
      _notice = '';
      _translation = null;
      _showTranslation = false;
      _hint = widget.load().then(PracticeHint.parse);
    });
  }

  Future<String> _translate(PracticeHint hint) async {
    final result = await ref
        .read(rtcVoiceSessionApiProvider)
        .post('translate', {
          'text': hint.english,
          'target': 'zh',
          if (hint.guidance.isNotEmpty)
            'hintContext': String.fromCharCodes(hint.guidance.runes.take(400)),
        });
    final translated = result['translation'];
    if (translated is! String || translated.trim().isEmpty) {
      throw const FormatException('Missing translation');
    }
    return translated.trim();
  }

  Future<void> _read(String text) async {
    final revision = ++_revision;
    setState(() => _notice = '');
    await _speech.stop();
    bool current() => mounted && revision == _revision;
    if (!current()) return;
    final ok = await _speech.speak(text, isCurrent: current);
    if (current() && !ok) {
      setState(() => _notice = '请检查设备是否已安装英语语音。');
    }
  }

  Future<void> _save(PracticeHint hint) async {
    setState(() {
      _saving = true;
      _notice = '';
    });
    try {
      await ref
          .read(vocabularyListProvider.notifier)
          .addWord(
            VocabWord(
              word: hint.english,
              meaningZh: hint.guidance.isEmpty ? '口语参考表达' : hint.guidance,
              addedAt: DateTime.now(),
              source: 'AI 提示',
            ),
          );
      if (mounted) setState(() => _notice = '已收藏到生词本，可在「复习」中查看。');
    } catch (_) {
      if (mounted) setState(() => _notice = '收藏失败，请重试。');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: FutureBuilder<PracticeHint>(
        future: _hint,
        builder: (context, snapshot) {
          final loaded = snapshot.connectionState == ConnectionState.done;
          final hint = loaded ? snapshot.data : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lightbulb_rounded, color: Color(0xFFE7A424)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'AI 提示',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (hint != null)
                    TextButton.icon(
                      onPressed: _saving ? null : _refresh,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('换一个'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!loaded)
                const Row(
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('正在生成提示…'),
                  ],
                )
              else if (hint == null) ...[
                const Text('暂时无法生成提示，请重试。'),
                TextButton(onPressed: _refresh, child: const Text('重试')),
              ] else ...[
                if (hint.guidance.isNotEmpty)
                  SelectableText(
                    hint.guidance,
                    style: const TextStyle(height: 1.6, fontSize: 16),
                  ),
                if (hint.english.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            hint.english,
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '朗读参考表达',
                          onPressed: () => _read(hint.english),
                          icon: const Icon(
                            Icons.volume_up_rounded,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_showTranslation)
                    FutureBuilder<String>(
                      future: _translation,
                      builder: (context, result) => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          result.hasError
                              ? '翻译失败，请再试一次。'
                              : result.data ?? '翻译中…',
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _HintActions(
                    hint: hint,
                    saving: _saving,
                    save: () => _save(hint),
                    canInsert: widget.canInsert,
                    showTranslation: _showTranslation,
                    translate: () => setState(() {
                      _showTranslation = !_showTranslation;
                      _translation = _showTranslation ? _translate(hint) : null;
                    }),
                  ),
                ],
                if (_notice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _notice,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _HintActions extends ConsumerWidget {
  const _HintActions({
    required this.hint,
    required this.saving,
    required this.save,
    required this.canInsert,
    required this.showTranslation,
    required this.translate,
  });
  final PracticeHint hint;
  final bool saving, canInsert;
  final bool showTranslation;
  final VoidCallback translate;
  final VoidCallback save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(vocabularyListProvider);
    final saved =
        words.valueOrNull?.any(
          (word) => word.word.toLowerCase() == hint.english.toLowerCase(),
        ) ??
        false;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        IconButton.filledTonal(
          tooltip: showTranslation ? '收起翻译' : '翻译参考表达',
          onPressed: translate,
          icon: const Icon(Icons.translate_rounded, size: 20),
        ),
        OutlinedButton.icon(
          icon: Icon(
            saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
            size: 18,
          ),
          label: Text(saved ? '已收藏' : '收藏表达'),
          onPressed: saved || saving || !words.hasValue ? null : save,
        ),
        if (canInsert)
          FilledButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('填入回答'),
            onPressed: () => Navigator.of(context).pop(hint.english),
          ),
      ],
    );
  }
}
