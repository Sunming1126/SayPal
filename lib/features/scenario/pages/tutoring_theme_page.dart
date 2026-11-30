import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/tutoring_catalog.dart';
import '../widgets/roleplay_artwork.dart';
import '../widgets/roleplay_theme_card.dart';
import 'oral_practice_entry_page.dart';

class TutoringThemePage extends StatefulWidget {
  const TutoringThemePage({required this.theme, super.key});

  final TutoringTheme theme;

  @override
  State<TutoringThemePage> createState() => _TutoringThemePageState();
}

class _TutoringThemePageState extends State<TutoringThemePage> {
  bool _openingLesson = false;

  Future<void> _openLesson(TutoringLesson lesson) async {
    if (_openingLesson) return;
    _openingLesson = true;
    try {
      await openTutoringLesson(lesson);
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
          itemCount: theme.lessons.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final lesson = theme.lessons[index];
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
