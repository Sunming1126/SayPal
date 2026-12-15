import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/scenario/data/tutoring_catalog.dart';
import 'package:saypal/features/scenario/pages/practice_library_page.dart';
import 'package:saypal/features/scenario/pages/tutoring_theme_page.dart';

void main() {
  const channel = MethodChannel('saypal/oral_practice');
  final calls = <MethodCall>[];

  Future<void> show(WidgetTester tester, Widget page) async {
    calls.clear();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: page)));
  }

  List<String> ids(MethodCall call) {
    expect(call.method, 'prefetchLessonVideos');
    return (call.arguments['videoIds'] as List).cast<String>();
  }

  testWidgets('library only warms the first campus video', (tester) async {
    await show(tester, const PracticeLibraryPage(tutoring: true));
    await tester.pump();
    expect(ids(calls.single), ['lesson-002']);
  });

  testWidgets(
    'filtering and scrolling prefetch the first visible native pair',
    (tester) async {
      final campus = tutoringThemes.firstWhere((theme) => theme.id == 'campus');
      await show(tester, TutoringThemePage(theme: campus));
      await tester.pump(const Duration(milliseconds: 205));
      expect(ids(calls.single), ['lesson-002', 'teachers-office']);
      await tester.tap(find.text('高级'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 210));
      expect(calls, hasLength(1));
      await tester.tap(find.text('中级'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 210));
      expect(ids(calls.last), ['teachers-office']);
      await tester.tap(find.text('初级'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 210));
      expect(ids(calls.last), ['lesson-002', 'lesson-010']);

      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('tutoring-lesson-list')),
      );
      list.controller!.jumpTo(25);
      await tester.pump(const Duration(milliseconds: 210));
      expect(calls, hasLength(3));
      list.controller!.jumpTo(300);
      await tester.pump(const Duration(milliseconds: 120));
      list.controller!.jumpTo(495);
      await tester.pump(const Duration(milliseconds: 120));
      expect(calls, hasLength(3));
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, hasLength(4));
      expect(ids(calls.last), ['lesson-014', 'lesson-016']);
    },
  );

  testWidgets('standalone videos and AI lessons never reach native prefetch', (
    tester,
  ) async {
    const theme = TutoringTheme('isolated', '课堂', '', 0xFFE5EBFB, [
      TutoringLesson(
        'meet-robin',
        '认识机器人',
        'Meet Robin',
        'meet-robin',
        standaloneVideo: true,
      ),
    ]);
    await show(tester, const TutoringThemePage(theme: theme));
    await tester.pump(const Duration(milliseconds: 210));
    expect(calls, isEmpty);
  });
}
