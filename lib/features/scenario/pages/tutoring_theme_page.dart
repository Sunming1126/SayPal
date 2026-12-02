import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../data/tutoring_catalog.dart';
import '../providers/recent_practice_provider.dart';
import '../widgets/roleplay_artwork.dart';
import '../widgets/roleplay_theme_card.dart';
import 'oral_practice_entry_page.dart';

class TutoringThemePage extends ConsumerStatefulWidget {
  const TutoringThemePage({
    required this.theme,
    this.initialLessonId,
    super.key,
  });

  final TutoringTheme theme;
  final String? initialLessonId;

  @override
  ConsumerState<TutoringThemePage> createState() => _TutoringThemePageState();
}

class _TutoringThemePageState extends ConsumerState<TutoringThemePage> {
  bool _openingLesson = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      prefetchTutoringVideoChapters(
        widget.theme.lessons
            .where((lesson) => !lesson.standaloneVideo)
            .map((lesson) => lesson.chapterId),
      ),
    );
    for (final lesson in widget.theme.lessons) {
      if (lesson.id == widget.initialLessonId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_openLesson(lesson));
        });
      }
    }
  }

  Future<void> _openLesson(TutoringLesson lesson) async {
    if (!hasNativeOralPractice || lesson.standaloneVideo) {
      context.push('/scenario/video-practice/${lesson.videoId}');
      return;
    }
    if (_openingLesson) return;
    _openingLesson = true;
    try {
      final recent = ref.read(recentPracticeProvider.notifier);
      await openTutoringLesson(lesson);
      unawaited(
        recent.record((
          title: lesson.title,
          route: '${widget.theme.route}?lesson=${lesson.id}',
          tutoring: true,
        )),
      );
    } on Exception catch (error) {
      if (mounted) {
        final message =
            error is PlatformException && error.code == 'tutoring_call_active'
            ? '请先返回并结束当前家教通话'
            : '暂时无法打开课程，请重试';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _openingLesson = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final lessons = theme.lessons;
    final color = Color(theme.color);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FC),
      appBar: AppBar(
        title: Text(theme.title),
        backgroundColor: const Color(0xFFF8F9FC),
      ),
      body: SafeArea(
        top: false,
        child: ListView.separated(
          key: const ValueKey('tutoring-lesson-list'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: lessons.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final lesson = lessons[index];
            return SizedBox(
              height: 178,
              child: Align(
                child: RoleplayThemeCard(
                  key: ValueKey('tutoring-lesson-${lesson.id}'),
                  maxWidth: 500,
                  title: lesson.title,
                  subtitle: '${lesson.englishTitle}\n难度 ${lesson.difficulty}',
                  color: color,
                  artwork: FractionallySizedBox(
                    widthFactor: 0.70,
                    alignment: Alignment.centerRight,
                    child: RoleplayArtwork(
                      asset: lesson.artwork,
                      fallback: color,
                    ),
                  ),
                  onTap: () => _openLesson(lesson),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
