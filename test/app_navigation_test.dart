import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/app/main_shell.dart';
import 'package:saypal/app/saypal_app.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/features/chat/pages/chat_page.dart';
import 'package:saypal/features/chat/pages/voice_chat_page.dart';
import 'package:saypal/features/profile/pages/profile_page.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';
import 'package:saypal/features/scenario/pages/roleplay_catalog_page.dart';
import 'package:saypal/features/scenario/providers/practice_providers.dart';
import 'package:saypal/features/vocabulary/pages/vocabulary_page.dart';

void main() {
  testWidgets('app opens each main tab', (tester) async {
    const oralPracticeChannel = MethodChannel('saypal/oral_practice');
    const tutoringNavigation = MethodChannel('saypal/tutoring_navigation');
    final messenger = tester.binding.defaultBinaryMessenger;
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
      await tester.binding.setSurfaceSize(null);
    });
    MainShell.disableGlass = true;

    final chatPage = websocketChatEnabled ? VoiceChatPage : ChatPage;
    final catalog = (await tester.runAsync(
      PracticeCatalogRepository().catalog,
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...voiceFeatureOverrides,
          roleplayCollectionProvider.overrideWith((ref) => catalog),
        ],
        child: const SayPalApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(chatPage), findsOneWidget);

    if (!websocketChatEnabled) {
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My name is Amy.'));
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pumpAndSettle();
      expect(find.text('I like to play football.'), findsOneWidget);

      await tester.tap(find.text('结束'));
      await tester.pumpAndSettle();
      expect(find.textContaining('开口 1 次'), findsOneWidget);
      await tester.tap(find.text('好耶'));
      await tester.pumpAndSettle();
    }

    for (final (label, page) in [
      ('情景扮演', RoleplayCatalogPage),
      ('复习', ReviewPage),
      ('我的', ProfilePage),
      ('聊一聊', chatPage),
    ]) {
      final tab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      if (page == RoleplayCatalogPage) {
        final themes = find.text('角色扮演');
        final tutoring = find.text('家教课');
        final custom = find.text('自定义场景');
        expect(
          tester.getTopLeft(themes).dy,
          lessThan(tester.getTopLeft(tutoring).dy),
        );
        expect(
          tester.getTopLeft(tutoring).dy,
          lessThan(tester.getTopLeft(custom).dy),
        );
        final campus = find.byKey(const ValueKey('tutoring-theme-campus'));
        expect(campus, findsOneWidget);
        expect(find.text('角色扮演合集'), findsNothing);
        expect(find.text('为你推荐'), findsNothing);

        await tester.tap(campus);
        await tester.pump();
        final lessons = find.byKey(const ValueKey('tutoring-lesson-list'));
        expect(lessons, findsOneWidget);
        final school = find.byKey(const ValueKey('tutoring-lesson-my-school'));
        final office = find.byKey(
          const ValueKey('tutoring-lesson-teachers-office'),
        );
        expect(
          tester.getTopLeft(school).dy,
          lessThan(tester.getTopLeft(office).dy),
        );
        await tester.tap(office);
        await tester.pump();
        expect(openedLesson?.method, 'openLesson');
        expect(openedLesson?.arguments, {
          'title': '寻找教师办公室',
          'chapterId': 'chapter_03',
          'unitId': 'unit_03',
          'topicId': 'teachers office dialogue',
          'difficulty': 3,
        });
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    }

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
