import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/page_background.dart';
import '../../../core/widgets/common_widgets.dart';
import '../models/vocab_models.dart';
import '../widgets/word_definition_rows.dart';
import '../widgets/word_pronunciation_button.dart';

class VocabularyReviewSession extends StatefulWidget {
  const VocabularyReviewSession({required this.words, super.key});

  final List<VocabWord> words;

  @override
  State<VocabularyReviewSession> createState() =>
      _VocabularyReviewSessionState();
}

class _VocabularyReviewSessionState extends State<VocabularyReviewSession> {
  int _index = 0;
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final count = widget.words.length;
    final word = _index >= count ? null : widget.words[_index];

    return Scaffold(
      appBar: AppBar(title: const Text('生词复习')),
      body: PageBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (word != null) ...[
                  Text('${_index + 1} / $count', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: (_index + 1) / count),
                ],
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: ContentCard(
                          padding: const EdgeInsets.all(24),
                          child: word == null
                              ? Text(
                                  '已复习 $count 个生词',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                )
                              : Column(
                                  children: [
                                    Text(
                                      word.word,
                                      textAlign: TextAlign.center,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.headlineMedium,
                                    ),
                                    WordPronunciationButton(word: word.word),
                                    if (_revealed) ...[
                                      const Divider(),
                                      WordDefinitionRows(
                                        senses: word.definitions,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      if (word.exampleEn
                                          case final String sentence) ...[
                                        const SizedBox(height: 12),
                                        Text(
                                          sentence,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (word == null)
                  PrimaryActionButton(
                    label: '返回生词本',
                    onPressed: () => Navigator.of(context).pop(),
                  )
                else if (!_revealed)
                  PrimaryActionButton(
                    label: '显示释义',
                    onPressed: () => setState(() => _revealed = true),
                  )
                else
                  PrimaryActionButton(
                    label: _index + 1 == count ? '完成复习' : '下一个',
                    onPressed: () => setState(() {
                      _index++;
                      _revealed = false;
                    }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
