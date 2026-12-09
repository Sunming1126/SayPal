import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/page_background.dart';
import '../models/vocab_models.dart';
import '../providers/vocabulary_providers.dart';
import '../widgets/word_definition_rows.dart';
import '../widgets/word_pronunciation_button.dart';

class DictionarySearchPage extends ConsumerStatefulWidget {
  const DictionarySearchPage({super.key});

  @override
  ConsumerState<DictionarySearchPage> createState() =>
      _DictionarySearchPageState();
}

class _DictionarySearchPageState extends ConsumerState<DictionarySearchPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  Future<List<String>>? _suggestions;
  String _query = '';
  String? _selected;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String text) {
    final query = text.trim();
    setState(() {
      _query = query;
      _selected = null;
      _suggestions = query.isEmpty
          ? null
          : ref.read(offlineWordDictionaryProvider).suggest(query);
    });
  }

  void _open(String word) {
    if (word.trim().isEmpty) return;
    _input.value = TextEditingValue(
      text: word,
      selection: TextSelection.collapsed(offset: word.length),
    );
    _focus.unfocus();
    setState(() => _selected = word);
  }

  Future<void> _submit(String text) async {
    if (_selected != null || text.trim().isEmpty) return;
    final pending = _suggestions;
    if (pending == null) return;
    try {
      final matches = await pending;
      if (!mounted ||
          pending != _suggestions ||
          _selected != null ||
          matches.isEmpty) {
        return;
      }
      _open(matches.first);
    } catch (_) {
      // The suggestions panel provides the retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette =
        ref.watch(pagePaletteProvider).valueOrNull ?? PagePalette.mist;
    return Scaffold(
      backgroundColor: palette.top,
      appBar: AppBar(
        backgroundColor: palette.top,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const Text('查单词'),
      ),
      body: PageBackground(
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            child: Column(
              children: [
                TextField(
                  key: const ValueKey('dictionary-search-field'),
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.search,
                  focusNode: _focus,
                  controller: _input,
                  onChanged: _search,
                  onSubmitted: _submit,
                  decoration: InputDecoration(
                    hintText: '输入英文单词',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _input.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空搜索',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _input.clear();
                              _search('');
                              _focus.requestFocus();
                            },
                          ),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: switch (_selected) {
                    final String word => _DictionaryEntry(
                      key: ValueKey(word),
                      word: word,
                    ),
                    null => _buildSuggestions(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestions() {
    if (_suggestions == null) return const SizedBox.shrink();

    return FutureBuilder<List<String>>(
      future: _suggestions,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          );
        }
        if (snapshot.hasError) {
          return Align(
            alignment: Alignment.topCenter,
            child: TextButton(
              onPressed: () => _search(_query),
              child: const Text('词库读取失败，点击重试'),
            ),
          );
        }
        final matches = snapshot.requireData;
        if (matches.isEmpty) {
          return const Align(
            alignment: Alignment.topCenter,
            child: Padding(padding: EdgeInsets.all(20), child: Text('没有匹配的单词')),
          );
        }
        return Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ListView.separated(
            key: ValueKey(_query),
            shrinkWrap: true,
            itemCount: matches.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: AppColors.outline),
            itemBuilder: (context, index) {
              final word = matches[index];
              final end = _query.length.clamp(0, word.length);
              return ListTile(
                title: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: word.substring(0, end),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: word.substring(end)),
                    ],
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(word),
              );
            },
          ),
        );
      },
    );
  }
}

class _DictionaryEntry extends ConsumerStatefulWidget {
  const _DictionaryEntry({required this.word, super.key});

  final String word;

  @override
  ConsumerState<_DictionaryEntry> createState() => _DictionaryEntryState();
}

class _DictionaryEntryState extends ConsumerState<_DictionaryEntry> {
  late Future<WordLookupResult?> _entry = _load();
  bool _saving = false;

  Future<WordLookupResult?> _load() =>
      ref.read(offlineWordDictionaryProvider).lookup(widget.word);

  Future<void> _save(WordLookupResult entry) async {
    setState(() => _saving = true);
    try {
      await saveVocabWord(
        ref,
        word: entry.word,
        meaningZh: entry.meaningZh,
        senses: entry.senses.take(2).toList(growable: false),
        phonetic: entry.phonetic,
        source: '查单词',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试。')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(vocabularyListProvider);
    return FutureBuilder<WordLookupResult?>(
      future: _entry,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          );
        }
        if (snapshot.hasError) {
          return Align(
            alignment: Alignment.topCenter,
            child: TextButton(
              onPressed: () => setState(() => _entry = _load()),
              child: const Text('查词失败，点击重试'),
            ),
          );
        }
        final entry = snapshot.data;
        if (entry == null) {
          return const Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('本地词典暂未收录'),
            ),
          );
        }
        final saved =
            words.valueOrNull?.any(
              (word) => word.word.toLowerCase() == entry.word,
            ) ??
            false;
        return ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.word,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        WordPronunciationButton(word: entry.word),
                      ],
                    ),
                    if (entry.phonetic case final String phonetic)
                      Text(
                        phonetic,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    const Divider(),
                    WordDefinitionRows(
                      senses: entry.senses,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: saved || _saving || !words.hasValue
                          ? null
                          : () => _save(entry),
                      icon: Icon(
                        saved ? Icons.check_rounded : Icons.add_rounded,
                      ),
                      label: Text(saved ? '已加入生词本' : '加入生词本'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
