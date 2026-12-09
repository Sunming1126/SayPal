import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/page_background.dart';
import '../../../core/widgets/all_items_button.dart';
import '../../../core/widgets/common_widgets.dart';
import '../models/vocab_models.dart';
import '../providers/vocabulary_providers.dart';
import '../widgets/word_definition_rows.dart';
import '../widgets/word_pronunciation_button.dart';
import 'vocabulary_review_session.dart';

enum _WordOrder {
  newest('最近收藏'),
  alphabetical('字母顺序');

  const _WordOrder(this.label);
  final String label;
}

String? _sourceLabel(String? source) => switch (source?.trim()) {
  '聊一聊' || '聊一聊（真实语音）' => '自由对话',
  '角色扮演' => '情景扮演',
  final value => value,
};

/// 只复习用户真实保存的生词，不生成虚假的复习次数或评分。
class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  final TextEditingController _search = TextEditingController();
  String _source = '全部';
  _WordOrder _order = _WordOrder.newest;

  @override
  void initState() {
    super.initState();
    _search.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _search
      ..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<VocabWord>> words = ref.watch(vocabularyListProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PageBackground(
        child: SafeArea(
          child: words.when(
            loading: () => const LoadingView(),
            error: (Object error, StackTrace stack) => ErrorStateView(
              title: '暂时无法打开生词本',
              message: '请稍后再试一次。',
              onRetry: () => ref.invalidate(vocabularyListProvider),
            ),
            data: _buildContent,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(List<VocabWord> allWords) {
    final String query = _search.text.trim().toLowerCase();
    final List<String> sources = <String>[
      '全部',
      ...allWords
          .map((VocabWord word) => _sourceLabel(word.source))
          .whereType<String>()
          .where((String source) => source.isNotEmpty)
          .toSet(),
    ];
    if (!sources.contains(_source)) _source = '全部';
    final List<VocabWord> visible = allWords.where((VocabWord word) {
      final bool matchesSource =
          _source == '全部' || _sourceLabel(word.source) == _source;
      final bool matchesQuery =
          query.isEmpty ||
          word.word.toLowerCase().contains(query) ||
          word.definitions.any(
            (sense) => sense.meaningZh.toLowerCase().contains(query),
          );
      return matchesSource && matchesQuery;
    }).toList();
    if (_order == _WordOrder.alphabetical) {
      visible.sort(
        (a, b) => a.word.toLowerCase().compareTo(b.word.toLowerCase()),
      );
    }

    final header = Column(
      children: [
        Row(
          children: <Widget>[
            if (widget.showBackButton) ...<Widget>[
              GlassIconButton(
                size: 44,
                iconSize: 23,
                useOwnLayer: true,
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                widget.showBackButton ? '生词本' : '复习',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${allWords.length} 个生词',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        TextField(
          key: const ValueKey<String>('review-search-field'),
          controller: _search,
          decoration: InputDecoration(
            hintText: '搜索单词或释义',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: '清空搜索',
                    onPressed: _search.clear,
                    icon: const Icon(Icons.close_rounded),
                  ),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: AppColors.outline),
            ),
          ),
        ),
        if (allWords.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final String source in sources)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: source == '全部'
                              ? AllItemsButton(
                                  selected: _source == source,
                                  onPressed: () =>
                                      setState(() => _source = source),
                                )
                              : ChoiceChip(
                                  label: Text(source),
                                  selected: _source == source,
                                  onSelected: (_) =>
                                      setState(() => _source = source),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<_WordOrder>(
                initialValue: _order,
                tooltip: '排序',
                onSelected: (value) => setState(() => _order = value),
                itemBuilder: (_) => [
                  for (final order in _WordOrder.values)
                    PopupMenuItem(value: order, child: Text(order.label)),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Text(_order.label),
                      const Icon(Icons.expand_more_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        if (allWords.isEmpty)
          const _ReviewEmptyState()
        else if (visible.isEmpty)
          const _NoSearchResult(),
      ],
    );
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            key: const PageStorageKey<String>('review-list'),
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: visible.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) return header;
              final word = visible[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _WordCard(word: word, onDelete: () => _remove(word)),
              );
            },
          ),
        ),
        if (visible.isNotEmpty && MediaQuery.viewInsetsOf(context).bottom == 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
            child: SizedBox(
              width: double.infinity,
              child: PrimaryActionButton(
                label: '开始复习',
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).push<void>(
                      MaterialPageRoute(
                        builder: (_) => VocabularyReviewSession(words: visible),
                      ),
                    ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _remove(VocabWord word) async {
    try {
      await ref.read(vocabularyListProvider.notifier).removeWord(word.word);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('移除失败，请重试。')));
      }
    }
  }
}

/// 保留给旧链接和“我的”页入口的全屏生词本。
class VocabularyPage extends StatelessWidget {
  const VocabularyPage({super.key});

  @override
  Widget build(BuildContext context) => const ReviewPage(showBackButton: true);
}

class _WordCard extends StatelessWidget {
  const _WordCard({required this.word, required this.onDelete});

  final VocabWord word;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => ContentCard(
    padding: const EdgeInsets.fromLTRB(18, 16, 10, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 9,
                runSpacing: 4,
                children: <Widget>[
                  Text(
                    word.word,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (word.phonetic?.isNotEmpty == true)
                    Text(
                      word.phonetic!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              WordDefinitionRows(
                senses: word.definitions,
                style: const TextStyle(fontSize: 16),
              ),
              if (word.exampleEn?.isNotEmpty == true) ...<Widget>[
                const SizedBox(height: 10),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    child: Text(
                      word.exampleEn!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
              if (word.source?.isNotEmpty == true) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _sourceLabel(word.source)!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Column(
          children: [
            WordPronunciationButton(word: word.word),
            PopupMenuButton<void>(
              tooltip: '${word.word} 的更多操作',
              itemBuilder: (_) => [
                PopupMenuItem(onTap: onDelete, child: const Text('移出生词本')),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class _ReviewEmptyState extends StatelessWidget {
  const _ReviewEmptyState();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: AppColors.outline),
    ),
    child: const Column(
      children: <Widget>[
        Icon(Icons.bookmark_border_rounded, size: 44, color: AppColors.primary),
        SizedBox(height: 16),
        Text(
          '还没有保存的生词',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        SizedBox(height: 7),
        Text(
          '在对话或情景练习中保存单词后，可以在这里集中复习。',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
      ],
    ),
  );
}

class _NoSearchResult extends StatelessWidget {
  const _NoSearchResult();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: <Widget>[
        Icon(
          Icons.search_off_rounded,
          size: 40,
          color: AppColors.textSecondary,
        ),
        SizedBox(height: 12),
        Text('没有找到匹配的单词'),
      ],
    ),
  );
}
