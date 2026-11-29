import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../statistics/models/learning_stats.dart';
import '../../statistics/providers/statistics_providers.dart';
import '../data/video_roleplay_lessons.dart';
import '../models/practice_catalog.dart';
import '../providers/practice_providers.dart';
import '../widgets/roleplay_artwork.dart';
import 'oral_practice_entry_page.dart';

class RoleplayCatalogPage extends ConsumerWidget {
  const RoleplayCatalogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Load the small course catalog while the main scenario page is open.
    if (!hasNativeOralPractice) {
      ref.listen(videoRoleplayLessonsProvider, (_, _) {});
    }
    final AsyncValue<RoleplayCatalog> value = ref.watch(
      roleplayCollectionProvider,
    );
    final Set<String> favorites =
        ref.watch(roleplayFavoritesProvider).valueOrNull ?? const <String>{};
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FC),
      body: SafeArea(
        bottom: false,
        child: value.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorStateView(
            title: '暂时无法加载场景',
            message: '请稍后再试一次。',
            onRetry: () => ref.invalidate(roleplayCollectionProvider),
          ),
          data: (RoleplayCatalog catalog) => _CatalogBody(
            catalog: catalog,
            actions: _CatalogActions(
              onHistory: () => _showHistory(context, ref, catalog),
              onFavorites: () =>
                  _showFavorites(context, catalog.scenarios, favorites),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showHistory(
    BuildContext context,
    WidgetRef ref,
    RoleplayCatalog? catalog,
  ) async {
    final List<SessionLearningRecord> records =
        await ref.read(learningRecordRepositoryProvider).loadAllRecords();
    final List<CustomSceneDraft> drafts =
        await ref.read(customScenesProvider.future);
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
      for (final lesson in ref.read(videoRoleplayLessonsProvider).valueOrNull ??
          const <VideoRoleplayLesson>[])
        lesson.catalogId: lesson,
    };
    final List<_HistoryItem> history = records.reversed
        .where((SessionLearningRecord item) =>
            item.feature == '情景扮演' &&
            item.contentId != null &&
            seen.add(item.contentId!))
        .map((SessionLearningRecord item) {
          final RoleplayScenario? scenario = official[item.contentId];
          final CustomSceneDraft? draft = custom[item.contentId];
          final video = videos[item.contentId];
          final videoRoute = VideoRoleplayLesson.routeFromCatalogId(item.contentId);
          return _HistoryItem(
            title: video?.title ?? scenario?.title ?? draft?.title ??
                (videoRoute != null ? '视频情景陪练' : '已完成的情景'),
            subtitle: video?.englishTitle ??
                scenario?.situation ??
                draft?.situation ??
                '情景练习',
            route: videoRoute ??
                (scenario != null
                    ? '/scenario/roleplay/${scenario.id}'
                    : '/scenario/roleplay/custom/saved'),
          );
        })
        .take(8)
        .toList();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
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

class _CatalogActions extends StatelessWidget {
  const _CatalogActions({required this.onHistory, required this.onFavorites});

  final VoidCallback onHistory;
  final VoidCallback onFavorites;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Tooltip(
        message: '练习历史',
        child: GlassIconButton(
          key: const ValueKey<String>('roleplay-history-button'),
          size: 44,
          iconSize: 22,
          useOwnLayer: true,
          onPressed: onHistory,
          icon: const Icon(Icons.history_rounded),
        ),
      ),
      const SizedBox(width: 8),
      Tooltip(
        message: '我的收藏',
        child: GlassIconButton(
          key: const ValueKey<String>('roleplay-favorites-button'),
          size: 44,
          iconSize: 21,
          useOwnLayer: true,
          onPressed: onFavorites,
          icon: const Icon(Icons.bookmark_border_rounded),
        ),
      ),
    ],
  );
}

class _CatalogBody extends StatelessWidget {
  const _CatalogBody({required this.catalog, required this.actions});

  final RoleplayCatalog catalog;
  final Widget actions;

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey<String>('roleplay-catalog-list'),
    padding: const EdgeInsets.only(bottom: 132),
    children: [
      _SectionHeader(title: '分类主题', trailing: actions),
      SizedBox(
        height: 178,
        child: ListView.separated(
          key: const ValueKey<String>('roleplay-category-list'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          itemCount: catalog.categories.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, index) {
            final category = catalog.categories[index];
            final color = roleplayHexColor(category.startColor);
            return _ThemeCard(
              key: ValueKey<String>('roleplay-category-${category.id}'),
              title: category.title,
              subtitle: category.subtitle,
              color: color,
              artwork: RoleplayArtwork(
                asset: category.imageAsset,
                fallback: color,
                alignment: Alignment.centerRight,
              ),
              onTap: () =>
                  context.push('/scenario/roleplay/category/${category.id}'),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      const _SectionHeader(title: '家教课'),
      SizedBox(
        height: 178,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          children: [
            _ThemeCard(
              key: const ValueKey<String>('oral-practice-entry'),
              title: hasNativeOralPractice ? '视频电话陪练' : '视频情景陪练',
              subtitle: hasNativeOralPractice
                  ? '看教学视频，和 AI 老师通话'
                  : '看教学视频，和 AI 练习对话',
              color: const Color(0xFF246DEB),
              foreground: Colors.white,
              textBackdrop: const Color(0xFF204BAA),
              artwork: const RoleplayArtwork(
                asset: 'assets/images/adventure/tutor-house.png',
                fallback: Color(0xFF246DEB),
                alignment: Alignment.centerRight,
              ),
              onTap: () => openOralPractice(context),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const _SectionHeader(title: '自定义场景'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: _CustomSceneEntry(
          onTap: () => context.push('/scenario/roleplay/custom'),
        ),
      ),
    ],
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 18, 14),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.artwork,
    required this.onTap,
    this.foreground,
    this.textBackdrop,
    super.key,
  });

  final String title;
  final String subtitle;
  final Color color;
  final Color? foreground;
  final Color? textBackdrop;
  final Widget artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 40).clamp(0.0, 318.0);
    final backdrop = textBackdrop ?? color;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(25),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Stack(
            fit: StackFit.expand,
            children: [
              artwork,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      backdrop.withValues(alpha: 0.95),
                      backdrop.withValues(alpha: 0),
                    ],
                    stops: const [0.33, 0.74],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(22, 22, width * 0.48, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground ?? const Color(0xFF42516A),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomSceneEntry extends StatelessWidget {
  const _CustomSceneEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey<String>('create-roleplay-entry'),
          onTap: onTap,
          child: Container(
            height: 142,
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[Color(0xFFF2F5FF), Color(0xFFECE6FF)],
              ),
            ),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '创建你的专属情景',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        '设置角色、背景和练习目标',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .78),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.edit_note_rounded,
                    color: AppColors.primary,
                    size: 40,
                  ),
                ),
              ],
            ),
          ),
        ),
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('练习历史',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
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
                    subtitle: Text(item.subtitle,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
            ],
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('收藏场景',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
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
