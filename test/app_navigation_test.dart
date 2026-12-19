import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/main_shell.dart';
import 'package:saypal/app/saypal_app.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/core/theme/page_background.dart';
import 'package:saypal/features/chat/pages/chat_page.dart';
import 'package:saypal/features/chat/pages/voice_chat_page.dart';
import 'package:saypal/features/ielts_speaking/data/ielts_speaking_bank.dart';
import 'package:saypal/features/ielts_speaking/pages/ielts_speaking_practice_page.dart';
import 'package:saypal/features/profile/pages/profile_page.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';
import 'package:saypal/features/home/home_page.dart';
import 'package:saypal/features/home/recent_practice_page.dart';
import 'package:saypal/features/scenario/pages/dialogue_page.dart';
import 'package:saypal/features/scenario/pages/practice_library_page.dart';
import 'package:saypal/features/scenario/providers/practice_providers.dart';
import 'package:saypal/features/scenario/widgets/practice_theme_deck.dart';
import 'package:saypal/features/scenario/widgets/roleplay_theme_card.dart';
import 'package:saypal/features/vocabulary/pages/vocabulary_page.dart';

void main() {
  testWidgets('app opens each main tab', (tester) async {
    const oralPracticeChannel = MethodChannel('saypal/oral_practice');
    const tutoringNavigation = MethodChannel('saypal/tutoring_navigation');
    const speechChannel = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    final spokenQuestions = <String>[];
    messenger.setMockMethodCallHandler(speechChannel, (call) async {
      if (call.method == 'speak') spokenQuestions.add(call.arguments as String);
      return 1;
    });
    int? nativeTab;
    var hasPausedCall = false;
    var resumedCall = false;
    messenger.setMockMethodCallHandler(tutoringNavigation, (call) async {
      if (call.method == 'resumeCall') {
        resumedCall = true;
        hasPausedCall = false;
        return true;
      }
      final result = {'tab': nativeTab, 'hasPausedCall': hasPausedCall};
      nativeTab = null;
      return result;
    });
    MethodCall? openedLesson;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      oralPracticeChannel,
      (call) async {
        openedLesson = call;
        return null;
      },
    );
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() async {
      MainShell.disableGlass = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        oralPracticeChannel,
        null,
      );
      messenger.setMockMethodCallHandler(tutoringNavigation, null);
      messenger.setMockMethodCallHandler(speechChannel, null);
      await tester.binding.setSurfaceSize(null);
    });
    MainShell.disableGlass = true;

    final chatPage = websocketChatEnabled ? VoiceChatPage : ChatPage;
    var pronunciationRequests = 0;
    final hintRequests = <Map<String, dynamic>>[];
    final catalog = (await tester.runAsync(
      PracticeCatalogRepository().catalog,
    ))!;
    final ieltsBank = (await tester.runAsync(
      () async => decodeIeltsSpeakingBank(
        await rootBundle.loadString(ieltsSpeakingBankAsset),
      ),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...voiceFeatureOverrides,
          autoCallProvider.overrideWithValue(false),
          ieltsSpeakingBankProvider.overrideWith((_) async => ieltsBank),
          rtcVoiceSessionApiProvider.overrideWith((ref) {
            final api = RtcVoiceSessionApi(
              'https://example.test/voice',
              client: MockClient((request) async {
                if (request.url.path.endsWith('/practice/hint')) {
                  hintRequests.add(
                    jsonDecode(request.body) as Map<String, dynamic>,
                  );
                  return http.Response(
                    '{"hint":"Start with one detail."}',
                    200,
                  );
                }
                if (request.url.path.endsWith('/ielts/speaking/feedback')) {
                  final answers =
                      (jsonDecode(request.body) as Map)['answers'] as List;
                  expect(answers.single['input'], 'text');
                  return http.Response(
                    '{"feedback":"A useful practice answer."}',
                    200,
                  );
                }
                if (request.url.path.endsWith('/translate')) {
                  return http.Response(
                    '{"target":"en","translation":"I miss you."}',
                    200,
                  );
                }
                if (request.url.path.endsWith('/speak')) {
                  pronunciationRequests++;
                  return http.Response('{"detail":"speech_failed"}', 502);
                }
                return http.Response('{}', 400);
              }),
            );
            ref.onDispose(api.close);
            return api;
          }),
          roleplayCollectionProvider.overrideWith((ref) => catalog),
        ],
        child: const SayPalApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    final checkIn = find.byKey(const ValueKey('home-check-in'));
    expect(find.text('SayPal'), findsNothing);
    expect(find.byTooltip('点击签到'), findsOneWidget);
    expect(
      find.descendant(of: checkIn, matching: find.text('0')),
      findsOneWidget,
    );
    await tester.tap(checkIn);
    await tester.pumpAndSettle();
    expect(find.byTooltip('今天已签到'), findsOneWidget);
    await tester.tap(checkIn);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: checkIn, matching: find.text('1')),
      findsOneWidget,
    );
    final recommended = find.byKey(const ValueKey('home-recommendation-title'));
    final firstTitle = tester.widget<Text>(recommended).data;
    await tester.tap(find.byTooltip('刷新推荐'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(recommended).data, isNot(firstTitle));

    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    await tester.tap(tab('对话'));
    await tester.pumpAndSettle();
    expect(find.byType(DialoguePage), findsOneWidget);
    expect(find.text('Let’s talk'), findsOneWidget);
    expect(find.text('描述图片'), findsOneWidget);
    final translation = find.text('翻译');
    await tester.ensureVisible(translation);
    await tester.tap(translation);
    await tester.pumpAndSettle();
    expect(find.text('文本翻译'), findsOneWidget);
    await tester.tap(find.byTooltip('交换语言'));
    await tester.pumpAndSettle();
    expect(find.text('输入要翻译的英文'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('roleplay-history-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('roleplay-favorites-button')),
      findsOneWidget,
    );

    final ielts = find.text('雅思口语');
    await tester.ensureVisible(ielts);
    await tester.tap(ielts);
    await tester.pumpAndSettle();
    expect(find.text('推荐练习'), findsOneWidget);
    expect(find.text('历年真题待收录'), findsOneWidget);
    expect(find.text('选一套题，开始练习'), findsNothing);
    expect(find.text('推荐'), findsNothing);
    expect(find.text('真题'), findsNothing);
    expect(find.text('模拟题'), findsNothing);
    final allMocks = find.text('查看全部 108 套 ›');
    await tester.ensureVisible(allMocks);
    await tester.tap(allMocks);
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.enterText(search, 'technology in everyday');
    await tester.pumpAndSettle();
    expect(find.text('Technology in everyday life'), findsOneWidget);
    expect(find.text('Festivals and celebrations'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Festivals and celebrations'));
    await tester.tap(find.text('Festivals and celebrations'));
    await tester.pumpAndSettle();
    expect(find.byType(IeltsSpeakingPracticePage), findsOneWidget);
    expect(find.text('Part 1'), findsOneWidget);
    expect(spokenQuestions, contains(contains('still studying')));
    final partPicker = find.byKey(const ValueKey('ielts-part-picker'));
    await tester.tap(partPicker);
    await tester.pumpAndSettle();
    expect(find.text('Part 1 · 日常问答'), findsOneWidget);
    expect(find.text('Part 3 · 深入讨论'), findsOneWidget);
    await tester.tap(find.text('Part 2 · 题卡陈述'));
    await tester.pumpAndSettle();
    expect(find.text('准备好了'), findsOneWidget);
    expect(spokenQuestions, contains(contains('Describe a festival')));
    await tester.tap(find.byKey(const ValueKey('chat-hint-button')));
    await tester.pumpAndSettle();
    expect(find.text('AI 提示'), findsOneWidget);
    expect(find.text('Start with one detail.'), findsOneWidget);
    expect(hintRequests.single['part'], 2);
    expect(hintRequests.single['cue'], contains('celebration'));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('准备好了'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, '翻译'));
    await tester.pumpAndSettle();
    expect(find.text('跟读翻译'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('跟读翻译'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('voice-switch-text-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'I joined a festival last year.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('voice-send-button')));
    await tester.pumpAndSettle();
    expect(find.text('A useful practice answer.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    pronunciationRequests = 0;
    await tester.ensureVisible(find.text('角色扮演'));

    await tester.tap(find.text('角色扮演'));
    await tester.pumpAndSettle();
    expect(find.byType(PracticeLibraryPage), findsOneWidget);
    expect(find.text('自定义场景'), findsOneWidget);
    final themeDeck = find.byKey(const ValueKey('practice-theme-deck'));
    await tester.ensureVisible(themeDeck);
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 0);
    expect(
      find.descendant(of: themeDeck, matching: find.byType(RoleplayThemeCard)),
      findsNWidgets(3),
    );
    await tester.timedDrag(
      themeDeck,
      const Offset(0, -32),
      const Duration(milliseconds: 450),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 0);
    final nextCard = find.byKey(const ValueKey('roleplay-category-travel'));
    final restingTop = tester.getTopLeft(nextCard).dy;
    await tester.timedDrag(
      themeDeck,
      const Offset(-155, 0),
      const Duration(milliseconds: 240),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 0);
    expect(tester.getTopLeft(nextCard).dy, lessThan(restingTop));
    await tester.pumpAndSettle();
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 1);
    await tester.timedDrag(
      themeDeck,
      const Offset(155, 0),
      const Duration(milliseconds: 240),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 2);
    await tester.drag(themeDeck, const Offset(0, -155));
    await tester.pumpAndSettle();
    expect(tester.widget<PracticeThemeDeck>(themeDeck).index, 3);
    final allThemes = find.byKey(const ValueKey('practice-all-themes'));
    await tester.ensureVisible(allThemes);
    await tester.tap(allThemes);
    await tester.pumpAndSettle();
    expect(find.text('收起'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('家教课'));
    await tester.pumpAndSettle();
    expect(find.text('自定义场景'), findsNothing);
    final campus = find.byKey(const ValueKey('tutoring-theme-campus'));
    expect(campus, findsOneWidget);
    await tester.tap(campus);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tutoring-lesson-list')), findsOneWidget);
    final school = find.byKey(const ValueKey('tutoring-lesson-my-school'));
    final office = find.byKey(
      const ValueKey('tutoring-lesson-teachers-office'),
    );
    expect(
      tester.getTopLeft(school).dy,
      lessThan(tester.getTopLeft(office).dy),
    );
    await tester.tap(office);
    await tester.pumpAndSettle();
    expect(openedLesson?.method, 'openLesson');
    expect(openedLesson?.arguments, {
      'title': '寻找教师办公室',
      'videoId': 'teachers-office',
      'chapterId': 'chapter_03',
      'unitId': 'unit_03',
      'topicId': 'teachers office dialogue',
      'difficulty': 3,
      'coverAsset': 'assets/images/tutoring/lesson-teachers-office.webp',
    });
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('自由对话'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(chatPage), findsOneWidget);
    if (websocketChatEnabled) {
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chat-hint-button')));
      await tester.pumpAndSettle();
      expect(find.text('AI 提示'), findsOneWidget);
      expect(find.text('Start with one detail.'), findsOneWidget);
      expect(hintRequests.last['mode'], 'chat');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byKey(const ValueKey('voice-switch-text-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hello keyboard');
      final chatInput = tester.widget<TextField>(find.byType(TextField));
      expect(chatInput.focusNode!.hasFocus, isTrue);
      // Opening the system keyboard removes the topic chips above the input.
      // The composer must keep its state and focus when its sibling index moves.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode,
        same(chatInput.focusNode),
      );
      expect(chatInput.focusNode!.hasFocus, isTrue);
      expect(find.text('Hello keyboard'), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(chatInput.focusNode!.hasFocus, isTrue);
      await tester.tap(find.byKey(const ValueKey('voice-switch-mic-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('选择话题'));
      await tester.pumpAndSettle();
      expect(find.text('最爱的美食'), findsOneWidget);
      final travelTab = find.text('旅行与出行').hitTestable();
      for (var index = 0; index < 4 && travelTab.evaluate().isEmpty; index++) {
        await tester.tap(find.byTooltip('查看更多话题分类'));
        await tester.pumpAndSettle();
      }
      await tester.tap(travelTab);
      await tester.pumpAndSettle();
      expect(find.text('理想假期'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, '翻译'));
      await tester.pumpAndSettle();
      expect(find.text('跟读翻译'), findsOneWidget);
      expect(find.byTooltip('播放英文发音'), findsNothing);
      await tester.enterText(find.byType(TextField), '我想你了');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '翻译'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        'I miss you.',
      );
      expect(pronunciationRequests, 0);
      await tester.tap(find.byTooltip('播放英文发音'));
      await tester.pumpAndSettle();
      expect(pronunciationRequests, 1);
      expect(find.text('暂时无法播放发音，可以稍后重试。'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
    await tester.pageBack();
    await tester.pumpAndSettle();

    for (final (label, page) in [
      ('复习', ReviewPage),
      ('我的', ProfilePage),
      ('首页', HomePage),
    ]) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      if (page == ProfilePage) {
        final picker = find.widgetWithText(ListTile, '页面背景');
        final mint = find.widgetWithText(ListTile, '薄荷绿');
        await tester.ensureVisible(picker);
        expect(find.text('薄荷绿'), findsNothing);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        expect(find.text('选择页面背景'), findsOneWidget);
        expect(find.text('蜜桃米白'), findsOneWidget);
        await tester.tap(mint);
        await tester.pumpAndSettle();
        expect(find.text('选择页面背景'), findsNothing);
        expect(
          find.descendant(of: picker, matching: find.text('薄荷绿')),
          findsOneWidget,
        );
        final container = ProviderScope.containerOf(tester.element(picker));
        container.invalidate(pagePaletteProvider);
        await tester.pumpAndSettle();
        await tester.tap(picker);
        await tester.pumpAndSettle();
        final selectedOption = find.descendant(
          of: find.byType(BottomSheet),
          matching: mint,
        );
        expect(tester.widget<ListTile>(selectedOption).selected, isTrue);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('选择页面背景'), findsNothing);
      }
    }
    final recent = find.widgetWithText(ListTile, '寻找教师办公室');
    expect(recent, findsOneWidget);
    openedLesson = null;
    await tester.tap(recent);
    await tester.pumpAndSettle();
    expect(find.byType(RecentPracticePage), findsOneWidget);
    expect(openedLesson, isNull);
    await tester.tap(recent);
    await tester.pumpAndSettle();
    expect(openedLesson?.method, 'openLesson');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    nativeTab = 3;
    hasPausedCall = true;
    await messenger.handlePlatformMessage(
      tutoringNavigation.name,
      tutoringNavigation.codec.encodeMethodCall(
        const MethodCall('navigationChanged'),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('麦克风已暂停'), findsOneWidget);
    await tester.tap(find.text('家教通话已收起'));
    await tester.pumpAndSettle();
    expect(resumedCall, isTrue);
    expect(find.text('家教通话已收起'), findsNothing);
  });
}
