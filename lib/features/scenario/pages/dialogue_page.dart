import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../statistics/models/learning_stats.dart';
import '../../statistics/providers/statistics_providers.dart';
import '../data/video_roleplay_lessons.dart';
import '../models/practice_catalog.dart';
import '../providers/practice_providers.dart';
import '../providers/recent_practice_provider.dart';
import '../widgets/practice_catalog_cards.dart';
import '../widgets/roleplay_artwork.dart';

class DialoguePage extends ConsumerWidget {
  const DialoguePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(roleplayCollectionProvider).valueOrNull;
    final recent = ref.watch(recentPracticeProvider).valueOrNull ?? [];
    final Set<String> favorites =
        ref.watch(roleplayFavoritesProvider).valueOrNull ?? const <String>{};
    return Scaffold(
      backgroundColor: practiceBackground,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 114),
          children: [
            PracticeSectionTitle(
              '对话',
              action: _CatalogActions(
                onHistory: () => _showHistory(context, ref, catalog, recent),
                onFavorites: () => _showFavorites(
                  context,
                  catalog?.scenarios ?? [],
                  favorites,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Let’s talk',
              style: Theme.of(
                context,
              ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 24),
            const _DialogueEntry(
              title: '角色扮演',
              subtitle: '练习日常场景里的真实对话',
              icon: Icons.theater_comedy_outlined,
              color: roleplayAccent,
              route: '/scenario/roleplay',
            ),
            const SizedBox(height: 14),
            const _DialogueEntry(
              title: '家教课',
              subtitle: '看短视频，跟 AI 老师练习',
              icon: Icons.menu_book_rounded,
              color: tutoringAccent,
              route: '/scenario/tutoring',
            ),
            const SizedBox(height: 14),
            const _DialogueEntry(
              title: '自由对话',
              subtitle: '选个感兴趣的话题随便聊',
              icon: Icons.mic_none_rounded,
              color: Color(0xFF137466),
              route: '/scenario/free-chat',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHistory(
    BuildContext context,
    WidgetRef ref,
    RoleplayCatalog? catalog,
    List<RecentPractice> recent,
  ) async {
    final List<SessionLearningRecord> records = await ref
        .read(learningRecordRepositoryProvider)
        .loadAllRecords();
    final List<CustomSceneDraft> drafts = await ref.read(
      customScenesProvider.future,
    );
    if (!context.mounted) return;
    final Map<String, RoleplayScenario> official = <String, RoleplayScenario>{
      for (final RoleplayScenario item
          in catalog?.scenarios ?? const <RoleplayScenario>[])
        item.id: item,
    };
    final Map<String, CustomSceneDraft> custom = <String, CustomSceneDraft>{
      for (final CustomSceneDraft item in drafts) item.id: item,
    };
    final Set<String> seen = <String>{};
    final videos = {
      for (final lesson
          in ref.read(videoRoleplayLessonsProvider).valueOrNull ??
              const <VideoRoleplayLesson>[])
        lesson.catalogId: lesson,
    };
    final List<_HistoryItem> previous = records.reversed
        .where(
          (SessionLearningRecord item) =>
              item.feature == '情景扮演' &&
              item.contentId != null &&
              seen.add(item.contentId!),
        )
        .map((SessionLearningRecord item) {
          final RoleplayScenario? scenario = official[item.contentId];
          final CustomSceneDraft? draft = custom[item.contentId];
          final video = videos[item.contentId];
          final videoRoute = VideoRoleplayLesson.routeFromCatalogId(
            item.contentId,
          );
          return _HistoryItem(
            title:
                video?.title ??
                scenario?.title ??
                draft?.title ??
                (videoRoute != null ? '视频情景陪练' : '已完成的情景'),
            subtitle:
                video?.englishTitle ??
                scenario?.situation ??
                draft?.situation ??
                '情景练习',
            route:
                videoRoute ??
                (scenario != null
                    ? '/scenario/roleplay/${scenario.id}'
                    : '/scenario/roleplay/custom/saved'),
          );
        })
        .take(8)
        .toList();
    final routes = recent.map((item) => item.route).toSet();
    final history = [
      for (final item in recent)
        _HistoryItem(
          title: item.title,
          subtitle: item.tutoring ? '家教课' : '角色扮演',
          route: item.route,
        ),
      ...previous.where((item) => !routes.contains(item.route)),
    ].take(8).toList();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (BuildContext sheetContext) => _HistorySheet(
        items: history,
        onOpen: (_HistoryItem item) {
          Navigator.of(sheetContext).pop();
          context.push(item.route);
        },
      ),
    );
  }

  Future<void> _showFavorites(
    BuildContext context,
    List<RoleplayScenario> scenarios,
    Set<String> favoriteIds,
  ) async {
    final List<RoleplayScenario> favorites = scenarios
        .where((RoleplayScenario item) => favoriteIds.contains(item.id))
        .toList();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (BuildContext sheetContext) => _FavoritesSheet(
        scenarios: favorites,
        onOpen: (RoleplayScenario item) {
          Navigator.of(sheetContext).pop();
          context.push('/scenario/roleplay/${item.id}');
        },
      ),
    );
  }
}

class _DialogueEntry extends StatelessWidget {
  const _DialogueEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.route,
  });

  final String title, subtitle, route;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: const BorderSide(color: AppColors.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(route),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: color, size: 29),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 21,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    ),
  );
}

class _CatalogActions extends StatelessWidget {
  const _CatalogActions({required this.onHistory, required this.onFavorites});

  final VoidCallback onHistory;
  final VoidCallback onFavorites;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: '练习历史',
        key: const ValueKey<String>('roleplay-history-button'),
        onPressed: onHistory,
        icon: const Icon(Icons.history_rounded),
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip: '我的收藏',
        key: const ValueKey<String>('roleplay-favorites-button'),
        onPressed: onFavorites,
        icon: const Icon(Icons.bookmark_border_rounded),
      ),
    ],
  );
}

class _HistoryItem {
  const _HistoryItem({
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final String title, subtitle, route;
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet({required this.items, required this.onOpen});

  final List<_HistoryItem> items;
  final ValueChanged<_HistoryItem> onOpen;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '练习历史',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              const _SheetEmpty(message: '完成一次情景练习后，会保存在这里')
            else
              for (final _HistoryItem item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => onOpen(item),
                  leading: const Icon(Icons.history_rounded),
                  title: Text(item.title),
                  subtitle: Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
          ],
        ),
      ),
    ),
  );
}

class _FavoritesSheet extends StatelessWidget {
  const _FavoritesSheet({required this.scenarios, required this.onOpen});

  final List<RoleplayScenario> scenarios;
  final ValueChanged<RoleplayScenario> onOpen;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '收藏场景',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            if (scenarios.isEmpty)
              const _SheetEmpty(message: '收藏常用场景后，可以从这里快速进入')
            else
              for (final RoleplayScenario scenario in scenarios)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => onOpen(scenario),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: RoleplayArtwork(
                        asset: scenario.imageAsset,
                        fallback: const Color(0xFFE8EEFA),
                      ),
                    ),
                  ),
                  title: Text(scenario.title),
                  subtitle: Text(scenario.difficulty),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
          ],
        ),
      ),
    ),
  );
}

class _SheetEmpty extends StatelessWidget {
  const _SheetEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.textSecondary),
    ),
  );
}
