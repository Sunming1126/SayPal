import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/voice_chat_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/page_background.dart';

class TranslationPage extends ConsumerStatefulWidget {
  const TranslationPage({super.key});

  @override
  ConsumerState<TranslationPage> createState() => _TranslationPageState();
}

class _TranslationPageState extends ConsumerState<TranslationPage> {
  final _input = TextEditingController();
  bool _toEnglish = true, _loading = false;
  int _request = 0;
  String _translation = '', _error = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _reset() {
    ++_request;
    _translation = '';
    _error = '';
    _loading = false;
  }

  Future<void> _translate() async {
    FocusScope.of(context).unfocus();
    final request = ++_request;
    final target = _toEnglish ? 'en' : 'zh';
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final result = await ref.read(rtcVoiceSessionApiProvider).post(
        'translate',
        {'text': _input.text.trim(), 'target': target},
        timeout: const Duration(seconds: 16),
      );
      final translated = result['translation'];
      if ((target == 'en' && result['target'] != target) ||
          translated is! String ||
          translated.trim().isEmpty) {
        throw const FormatException('Invalid translation response');
      }
      if (mounted && request == _request) {
        setState(() => _translation = translated.trim());
      }
    } on Exception {
      if (mounted && request == _request) {
        setState(() => _error = '暂时无法翻译，请重试。');
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette =
        ref.watch(pagePaletteProvider).valueOrNull ?? PagePalette.mist;
    final source = _toEnglish ? '中文' : '英文';
    final target = _toEnglish ? '英文' : '中文';
    return Scaffold(
      backgroundColor: palette.top,
      appBar: AppBar(
        backgroundColor: palette.top,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const Text('文本翻译'),
      ),
      body: PageBackground(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          source,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: IconButton.filledTonal(
                            tooltip: '交换语言',
                            icon: const Icon(Icons.swap_horiz_rounded),
                            onPressed: () => setState(() {
                              if (_translation.isNotEmpty) {
                                _input.text = _translation;
                              }
                              _toEnglish = !_toEnglish;
                              _reset();
                            }),
                          ),
                        ),
                        Text(
                          target,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 5),
                        child: Column(
                          children: [
                            TextField(
                              controller: _input,
                              minLines: 5,
                              maxLines: 8,
                              maxLength: 500,
                              textInputAction: TextInputAction.newline,
                              onChanged: (_) => setState(_reset),
                              decoration: InputDecoration(
                                hintText: '输入要翻译的$source',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                tooltip: '清空',
                                icon: const Icon(Icons.backspace_outlined),
                                onPressed: _input.text.isEmpty
                                    ? null
                                    : () => setState(() {
                                        _input.clear();
                                        _reset();
                                      }),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                    if (_translation.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$target译文',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '复制译文',
                                    icon: const Icon(
                                      Icons.content_copy_rounded,
                                    ),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: _translation),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('已复制译文'),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              SelectableText(_translation),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _loading || _input.text.trim().isEmpty
                        ? null
                        : _translate,
                    child: Text(_loading ? '翻译中…' : '翻译'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
