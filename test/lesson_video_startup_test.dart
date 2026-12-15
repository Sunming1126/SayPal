import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/realtime/voice/voice_conversation_providers.dart';
import 'package:saypal/features/scenario/data/lesson_video_startup.dart';
import 'package:saypal/features/scenario/data/video_roleplay_lessons.dart';
import 'package:saypal/features/scenario/pages/video_roleplay_page.dart';
import 'package:video_player/video_player.dart';

const _lesson = VideoRoleplayLesson(
  id: 'meet-robin',
  title: '认识机器人 Robin',
  englishTitle: 'Meet Robin',
  learnerRole: 'Learner',
  aiRole: 'Teacher',
  situation: 'Meet Robin',
  opening: 'Who did you meet?',
  objectives: ['Introduce Robin.'],
);

void main() {
  late List<_Player> players;
  late LessonVideoStartup startup;

  setUp(() {
    players = [];
    startup = LessonVideoStartup(
      create: (source) {
        final player = _Player(source);
        players.add(player);
        return player;
      },
    );
  });

  Widget lessonPage([VideoRoleplayLesson lesson = _lesson]) => ProviderScope(
    overrides: [
      lessonVideoStartupProvider.overrideWithValue(startup),
      voiceTransportFactoryProvider.overrideWithValue(
        () => throw StateError('Voice must not start while loading the video'),
      ),
    ],
    child: MaterialApp(home: VideoRoleplayPage(lesson: lesson)),
  );

  testWidgets('the original starts directly without warming the smaller file', (
    tester,
  ) async {
    const school = VideoRoleplayLesson(
      id: 'lesson-002',
      title: '我的学校',
      englishTitle: 'My School',
      learnerRole: 'Learner',
      aiRole: 'Teacher',
      situation: 'Discuss school',
      opening: 'Where is your school?',
      objectives: ['Describe the classroom.'],
      hasOriginal: true,
    );
    startup.warm(lessonVideoUri(school.id, original: true));
    await tester.pumpWidget(lessonPage(school));
    await tester.pump();
    expect(players.single.dataSource, endsWith('/original/lesson-002.mp4'));
    expect(players.single.value.isPlaying, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('prewarm is bounded and only the matching page owns the player', (
    tester,
  ) async {
    startup.warm(_lesson.videoUri);
    startup.warm(_lesson.videoUri);
    expect(players, hasLength(1));
    expect(players.single.started, isTrue);
    expect(players.single.value.isPlaying, isFalse);
    startup.warm(lessonVideoUri('favorite-animal'));
    expect(players.first.disposed, isTrue);
    await tester.pump(const Duration(seconds: 6));
    expect(players.last.disposed, isTrue);
    startup.warm(_lesson.videoUri);
    final prepared = startup.take(_lesson.videoUri);
    expect(players, hasLength(3));
    expect(prepared.player, same(players.last));
    await tester.pump(const Duration(seconds: 6));
    expect(players.last.disposed, isFalse);
    prepared.dispose();
  });

  testWidgets(
    'tap starts playback without waiting for a cover or a second tap',
    (tester) async {
      startup.warm(_lesson.videoUri);
      await tester.pumpWidget(lessonPage());
      await tester.pump();
      expect(players, hasLength(1));
      expect(players.single.value.isPlaying, isTrue);
      expect(find.byTooltip('暂停'), findsOneWidget);
      await tester.tap(find.byTooltip('暂停'));
      await tester.pump(const Duration(seconds: 8));
      expect(players, hasLength(1));
      expect(players.single.value.isPlaying, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(players.single.disposed, isTrue);
    },
  );

  testWidgets(
    'a stalled player reconnects once and resumes at the same position',
    (tester) async {
      await tester.pumpWidget(lessonPage());
      await tester.pump();
      const position = Duration(seconds: 15);
      players.single.value = players.single.value.copyWith(
        position: position,
        isBuffering: true,
      );
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(players, hasLength(2));
      expect(players.first.disposed, isTrue);
      expect(players.last.value.position, position);
      expect(players.last.value.isPlaying, isTrue);
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
      expect(players, hasLength(2));
      expect(players.last.disposed, isTrue);
      expect(find.text('重试'), findsOneWidget);
      await tester.tap(find.text('重试'));
      await tester.pump();
      expect(players, hasLength(3));
      expect(players.last.value.position, position);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('leaving during initialization prevents late playback', (
    tester,
  ) async {
    final gate = Completer<void>();
    startup = LessonVideoStartup(
      create: (source) {
        final player = _Player(source, gate: gate);
        players.add(player);
        return player;
      },
    );
    await tester.pumpWidget(lessonPage());
    expect(players.single.started, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    gate.complete();
    await tester.pump();
    expect(players.single.disposed, isTrue);
    expect(players.single.value.isPlaying, isFalse);
  });
}

class _Player extends VideoPlayerController {
  _Player(super.source, {this.gate}) : super.networkUrl();
  final Completer<void>? gate;
  bool started = false;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    started = true;
    await gate?.future;
    if (disposed) return;
    value = value.copyWith(
      duration: const Duration(minutes: 1),
      isInitialized: true,
      size: const Size(360, 640),
    );
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);

  @override
  Future<void> seekTo(Duration position) async =>
      value = value.copyWith(position: position);

  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}
