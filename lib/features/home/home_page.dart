import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../scenario/data/tutoring_catalog.dart';
import '../scenario/data/video_roleplay_lessons.dart';
import '../scenario/models/practice_catalog.dart';
import '../scenario/pages/oral_practice_entry_page.dart';
import '../scenario/providers/practice_providers.dart';
import '../scenario/providers/recent_practice_provider.dart';
import '../scenario/widgets/practice_catalog_cards.dart';
import '../scenario/widgets/roleplay_artwork.dart';
import '../statistics/providers/statistics_providers.dart';
import 'activity_streak.dart';

final _previousPracticeProvider = FutureProvider.autoDispose<RecentPractice?>((
  ref,
) async {
  final recordsFuture = ref
      .watch(learningRecordRepositoryProvider)
      .loadAllRecords();
  final catalog = ref.watch(roleplayCollectionProvider).valueOrNull;
  final drafts =
      ref.watch(customScenesProvider).valueOrNull ?? const <CustomSceneDraft>[];
  final records = await recordsFuture;
  final scenarios = {
    for (final item in catalog?.scenarios ?? const <RoleplayScenario>[])
      item.id: item,
  };
  final custom = {for (final item in drafts) item.id: item};
  final lessons = {
    for (final theme in tutoringThemes)
      for (final lesson in theme.lessons)
        'video-${lesson.videoId}': tutoringCard(theme, lesson),
  };
  for (final record in records.reversed) {
    if (record.feature != '情景扮演') continue;
    final scenario = scenarios[record.contentId];
    if (scenario != null) {
      return (
        title: scenario.title,
        route: roleplayCard(scenario).route,
        tutoring: false,
      );
    }
    final draft = custom[record.contentId];
    if (draft != null) {
      return (
        title: draft.title,
        route:
            '/scenario/roleplay/custom/saved?scene=${Uri.encodeComponent(draft.id)}',
        tutoring: false,
      );
    }
    final lesson = lessons[record.contentId];
    if (lesson != null) {
      return (title: lesson.title, route: lesson.route, tutoring: true);
    }
    final videoRoute = VideoRoleplayLesson.routeFromCatalogId(record.contentId);
    if (videoRoute != null && !hasNativeOralPractice) {
      return (title: '视频家教课', route: videoRoute, tutoring: true);
    }
  }
  return null;
});

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  int _selection = Random().nextInt(1 << 31);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(activityStreakProvider.notifier).recordForeground();
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 320;
    final days = ref.watch(activityStreakProvider).valueOrNull;
    final recent =
        ref.watch(recentPracticeProvider).valueOrNull?.firstOrNull ??
        ref.watch(_previousPracticeProvider).valueOrNull;
    final catalog = ref.watch(roleplayCollectionProvider).valueOrNull;
    final recommendations = [
      for (final theme in tutoringThemes)
        for (final lesson in theme.lessons) tutoringCard(theme, lesson),
      ...?catalog?.scenarios.map(roleplayCard),
    ];
    final chosen = recommendations[_selection % recommendations.length];
    return Scaffold(
      backgroundColor: practiceBackground,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, compact ? 2 : 10, 20, 112),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'SayPal',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryDark,
                  ),
                ),
                Tooltip(
                  message: '连续打开 SayPal 的天数，每天记 1 点',
                  child: Chip(
                    avatar: const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFFAA4B16),
                      size: 19,
                    ),
                    backgroundColor: AppColors.sunSoft,
                    side: BorderSide.none,
                    label: Text('活力点 ${days ?? '—'}'),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 9 : 18),
            const PracticeSectionTitle('最近练习'),
            SizedBox(height: compact ? 6 : 10),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              child: ListTile(
                dense: compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onTap: recent == null ? null : () => context.push(recent.route),
                leading: Icon(
                  recent == null
                      ? Icons.history_rounded
                      : practiceIcon(recent.tutoring),
                  color: recent == null
                      ? AppColors.textSecondary
                      : practiceAccent(recent.tutoring),
                ),
                title: Text(
                  recent?.title ?? '还没有练习记录',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: recent == null
                    ? null
                    : const Icon(Icons.chevron_right_rounded),
              ),
            ),
            SizedBox(height: compact ? 16 : 25),
            Text(
              'Ready to speak?',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w900,
                height: 1.08,
                fontSize: compact ? 25 : null,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Small steps, better English.',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            SizedBox(height: compact ? 12 : 20),
            const PracticeSectionTitle('为你推荐'),
            SizedBox(height: compact ? 6 : 10),
            _HomeRecommendation(
              item: chosen,
              compact: compact,
              onRefresh: () => setState(() {
                _selection += 1 + Random().nextInt(recommendations.length - 1);
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeRecommendation extends StatelessWidget {
  const _HomeRecommendation({
    required this.item,
    required this.compact,
    required this.onRefresh,
  });
  final PracticeCardData item;
  final bool compact;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final accent = practiceAccent(item.tutoring);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: compact ? 2.25 : 1.85,
                child: RoleplayArtwork(
                  asset: item.artwork,
                  fallback: AppColors.primarySoft,
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: IconButton.filled(
                  tooltip: '刷新推荐',
                  onPressed: onRefresh,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: accent,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              17,
              compact ? 8 : 12,
              17,
              compact ? 7 : 15,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(practiceIcon(item.tutoring), color: accent, size: 17),
                    const SizedBox(width: 6),
                    Text(
                      item.tutoring ? '家教课' : '角色扮演',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.title,
                  key: const ValueKey('home-recommendation-title'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (!compact)
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                SizedBox(height: compact ? 2 : 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => context.push(item.route),
                    child: const Text('开始练习'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
