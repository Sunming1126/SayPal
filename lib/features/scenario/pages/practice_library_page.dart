import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/page_background.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/tutoring_catalog.dart';
import '../providers/practice_providers.dart';
import '../widgets/practice_catalog_cards.dart';
import '../widgets/practice_theme_deck.dart';
import '../widgets/roleplay_artwork.dart';
import '../widgets/roleplay_theme_card.dart';
import 'oral_practice_entry_page.dart';

class PracticeLibraryPage extends ConsumerWidget {
  const PracticeLibraryPage({this.tutoring = false, super.key});

  final bool tutoring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette =
        ref.watch(pagePaletteProvider).valueOrNull ?? PagePalette.mist;
    return Scaffold(
      backgroundColor: palette.top,
      appBar: AppBar(
        backgroundColor: palette.top,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: Text(tutoring ? '家教课' : '角色扮演'),
      ),
      body: PageBackground(
        child: tutoring
            ? _LibraryBody(
                tutoring: true,
                recommendations: [
                  for (final theme in tutoringThemes)
                    tutoringCard(theme, theme.lessons.first),
                ],
                themes: [
                  for (final theme in tutoringThemes)
                    (
                      id: theme.id,
                      title: theme.title,
                      subtitle: theme.subtitle,
                      color: Color(theme.color),
                      artwork: theme.artwork,
                      route: theme.route,
                    ),
                ],
              )
            : ref
                  .watch(roleplayCollectionProvider)
                  .when(
                    loading: () => const LoadingView(),
                    error: (_, _) => ErrorStateView(
                      title: '暂时无法加载场景',
                      message: '请稍后再试一次。',
                      onRetry: () => ref.invalidate(roleplayCollectionProvider),
                    ),
                    data: (catalog) {
                      final featured =
                          catalog.scenarios
                              .where((item) => item.featuredOrder != null)
                              .toList()
                            ..sort(
                              (a, b) =>
                                  a.featuredOrder!.compareTo(b.featuredOrder!),
                            );
                      return _LibraryBody(
                        tutoring: false,
                        recommendations:
                            (featured.isEmpty ? catalog.scenarios : featured)
                                .map(roleplayCard)
                                .toList(),
                        themes: [
                          for (final category in catalog.categories)
                            (
                              id: category.id,
                              title: category.title,
                              subtitle: category.subtitle,
                              color: roleplayHexColor(category.startColor),
                              artwork: category.imageAsset,
                              route:
                                  '/scenario/roleplay/category/${category.id}',
                            ),
                        ],
                      );
                    },
                  ),
      ),
    );
  }
}

typedef _ThemeCardData = ({
  String id,
  String title,
  String subtitle,
  Color color,
  String artwork,
  String route,
});

class _LibraryBody extends StatefulWidget {
  const _LibraryBody({
    required this.tutoring,
    required this.recommendations,
    required this.themes,
  });

  final bool tutoring;
  final List<PracticeCardData> recommendations;
  final List<_ThemeCardData> themes;

  @override
  State<_LibraryBody> createState() => _LibraryBodyState();
}

class _LibraryBodyState extends State<_LibraryBody> {
  bool _showAll = false;
  int _themeIndex = 0;

  Widget _themeCard(_ThemeCardData item) => RoleplayThemeCard(
    key: ValueKey(
      '${widget.tutoring ? 'tutoring-theme' : 'roleplay-category'}-${item.id}',
    ),
    maxWidth: double.infinity,
    title: item.title,
    subtitle: item.subtitle,
    color: item.color,
    artwork: RoleplayArtwork(
      asset: item.artwork,
      fallback: item.color,
      alignment: Alignment.centerRight,
    ),
    onTap: () => context.push(item.route),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListView(
      key: const ValueKey('practice-library-scroll'),
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 26),
      children:
          <Widget>[
                if (!widget.tutoring) ...[
                  const _CustomSceneCard(),
                  const SizedBox(height: 21),
                ],
                if (widget.recommendations.isNotEmpty) ...[
                  const PracticeSectionTitle('为你推荐'),
                  const SizedBox(height: 11),
                  PracticeRecommendationStrip(items: widget.recommendations),
                  const SizedBox(height: 18),
                ],
                if (widget.themes.isNotEmpty) ...[
                  PracticeSectionTitle(
                    widget.tutoring ? '分类主题' : '分类场景',
                    action: TextButton.icon(
                      key: const ValueKey('practice-all-themes'),
                      onPressed: () => setState(() => _showAll = !_showAll),
                      label: Text(_showAll ? '收起' : '全部'),
                      iconAlignment: IconAlignment.end,
                      icon: Icon(
                        _showAll
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                    ),
                  ),
                  if (_showAll)
                    for (final item in widget.themes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SizedBox(height: 148, child: _themeCard(item)),
                      )
                  else ...[
                    SizedBox(
                      height: 160,
                      child: PracticeThemeDeck(
                        key: const ValueKey('practice-theme-deck'),
                        count: widget.themes.length,
                        index: _themeIndex,
                        onChanged: (index) =>
                            setState(() => _themeIndex = index),
                        buildCard: (_, index) =>
                            _themeCard(widget.themes[index]),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (
                          var index = 0;
                          index < widget.themes.length;
                          index++
                        )
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: index == _themeIndex ? 16 : 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: index == _themeIndex
                                  ? AppColors.primary
                                  : const Color(0xFFAAB7CE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (widget.tutoring && !hasNativeOralPractice)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () =>
                            context.push('/scenario/video-practice'),
                        child: const Text('浏览全部视频课'),
                      ),
                    ),
                ],
              ]
              .map(
                (child) => child is PracticeRecommendationStrip
                    ? child
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: child,
                      ),
              )
              .toList(),
    ),
  );
}

class _CustomSceneCard extends StatelessWidget {
  const _CustomSceneCard();

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFE2EAF9),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '自定义场景',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '设定角色和目标，练习你想说的英语。',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => context.push('/scenario/roleplay/custom'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('创建场景'),
          ),
        ],
      ),
    ),
  );
}
