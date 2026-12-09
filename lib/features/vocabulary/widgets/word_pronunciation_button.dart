import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/theme/app_theme.dart';

class WordPronunciationButton extends StatefulWidget {
  const WordPronunciationButton({required this.word, super.key});

  final String word;

  @override
  State<WordPronunciationButton> createState() =>
      _WordPronunciationButtonState();
}

class _WordPronunciationButtonState extends State<WordPronunciationButton> {
  static final _speech = FlutterTts();
  bool _starting = false;

  Future<void> _speak() async {
    setState(() => _starting = true);
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // The RTC session owns the application's audio session.
        await _speech.autoStopSharedSession(false);
      }
      if (await _speech.setLanguage('en-US') != 1 ||
          await _speech.speak(widget.word) != 1) {
        throw StateError('English speech is unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法播放发音，请检查系统是否已安装英语语音。')));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '播放 ${widget.word} 的发音',
    color: AppColors.primary,
    onPressed: _starting ? null : _speak,
    icon: const Icon(Icons.volume_up_outlined),
  );
}
