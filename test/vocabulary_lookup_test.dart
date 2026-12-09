import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/core/services/local_store.dart';
import 'package:saypal/features/vocabulary/data/local_vocabulary_repository.dart';
import 'package:saypal/features/vocabulary/data/offline_word_dictionary.dart';
import 'package:saypal/features/vocabulary/models/vocab_models.dart';
import 'package:saypal/features/vocabulary/pages/dictionary_search_page.dart';
import 'package:saypal/features/vocabulary/pages/vocabulary_page.dart';
import 'package:saypal/features/vocabulary/providers/vocabulary_providers.dart';
import 'package:saypal/features/vocabulary/widgets/word_lookup_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'prefix index finds local matches and ranks exact matches first',
    () async {
      final dictionary = OfflineWordDictionary();
      final suggestions = await dictionary.suggest(' ReSeRvAtI ', limit: 6);
      expect(suggestions, contains('reservation'));
      expect(suggestions, everyElement(startsWith('reservati')));
      final exact = await dictionary.suggest('reservation');
      expect(exact.first, 'reservation');
      expect(await dictionary.lookup(exact.first), isNotNull);
      expect(await dictionary.suggest('zzzzqqq'), isEmpty);
      expect(await dictionary.suggest(''), isEmpty);
    },
  );

  testWidgets('search updates as the prefix changes and opens a local entry', (
    tester,
  ) async {
    final dictionary = OfflineWordDictionary();
    await tester.runAsync(() async {
      await dictionary.suggest('reservati');
      await dictionary.lookup('reservation');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlineWordDictionaryProvider.overrideWithValue(dictionary),
        ],
        child: const MaterialApp(home: DictionarySearchPage()),
      ),
    );
    final field = find.byKey(const ValueKey('dictionary-search-field'));
    await tester.enterText(field, 're');
    await tester.pumpAndSettle();
    expect(find.text('reservation'), findsNothing);
    await tester.enterText(field, 'reservati');
    await tester.pumpAndSettle();
    expect(find.text('reservation'), findsOneWidget);
    await tester.tap(find.text('reservation'));
    await tester.pumpAndSettle();
    expect(find.text('名词'), findsWidgets);
    expect(find.byTooltip('播放 reservation 的发音'), findsOneWidget);
    expect(find.text('加入生词本'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('播放 reservation 的发音'), findsNothing);
  });

  test('bundled ECDICT looks up words, parts of speech and misses', () async {
    final dictionary = OfflineWordDictionary();
    final exhausted = (await dictionary.lookup(' Exhausted '))!;
    expect(exhausted.senses.first.partOfSpeech, '形容词');
    expect(exhausted.meaningZh, contains('疲惫'));
    final light = (await dictionary.lookup('light'))!;
    expect(light.senses.map((sense) => sense.partOfSpeech), contains('名词'));
    expect(light.senses.map((sense) => sense.partOfSpeech), contains('形容词'));
    expect(await dictionary.lookup('zzzzqqq'), isNull);
  });

  test(
    'concurrent saves preserve both entries and older entries remain readable',
    () async {
      final store = InMemoryLocalStore();
      final repository = LocalVocabularyRepository(store);
      final oldWord = VocabWord(
        word: 'light',
        meaningZh: '光',
        addedAt: DateTime(2020),
      );
      final newWord = VocabWord(
        word: 'exhausted',
        meaningZh: '疲惫的',
        senses: const [WordSense('形容词', '疲惫的'), WordSense('动词', '耗尽')],
        addedAt: DateTime(2026),
      );
      await Future.wait([
        repository.saveWord(oldWord),
        repository.saveWord(newWord),
      ]);
      final stored = await LocalVocabularyRepository(store).loadWords();
      expect(stored.map((word) => word.word), ['exhausted', 'light']);
      expect(stored.first.definitions.map((sense) => sense.partOfSpeech), [
        '形容词',
        '动词',
      ]);
      expect(stored.last.definitions.first.partOfSpeech, isNull);
    },
  );

  testWidgets(
    'long press anchors to the word, saves the sentence, and opens review',
    (tester) async {
      const sentence = 'I was exhausted after the trip.';
      final dictionary = OfflineWordDictionary();
      final result = await tester.runAsync(
        () => dictionary.lookup('exhausted'),
      );
      final store = InMemoryLocalStore();
      final ttsCalls = <MethodCall>[];
      const speech = MethodChannel('flutter_tts');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(speech, (call) async {
        ttsCalls.add(call);
        return 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(speech, null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            offlineWordDictionaryProvider.overrideWithValue(dictionary),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const WordLookupText(sentence, source: '情景扮演'),
                    TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(builder: (_) => const ReviewPage()),
                      ),
                      child: const Text('打开生词本'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text(sentence),
      );
      final wordBounds = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 6, extentOffset: 15),
          )
          .single
          .toRect();
      final press = paragraph.localToGlobal(wordBounds.center);
      await tester.longPressAt(press);
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('exhausted')).dy, lessThan(press.dy));
      expect(find.text('形容词'), findsOneWidget);
      expect(find.text(result!.meaningZh), findsOneWidget);
      await tester.tap(find.byTooltip('播放 exhausted 的发音'));
      await tester.pumpAndSettle();
      expect(ttsCalls.map((call) => call.method), ['setLanguage', 'speak']);
      await tester.tap(find.text('加入生词本'));
      await tester.pumpAndSettle();
      expect(find.text('已加入生词本'), findsOneWidget);

      await tester.tapAt(const Offset(20, 550));
      await tester.pumpAndSettle();
      await tester.tap(find.text('打开生词本'));
      await tester.pumpAndSettle();
      expect(find.text(sentence), findsOneWidget);
      expect(find.text('情景扮演'), findsWidgets);
      await tester.tap(find.text('开始复习'));
      await tester.pumpAndSettle();
      expect(find.text(result.meaningZh), findsNothing);
      await tester.tap(find.text('显示释义'));
      await tester.pumpAndSettle();
      expect(find.text(result.meaningZh), findsOneWidget);
      await tester.tap(find.text('完成复习'));
      await tester.pumpAndSettle();
      expect(find.text('已复习 1 个生词'), findsOneWidget);
    },
  );
}
