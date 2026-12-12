import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../learning_mode/models/learning_mode.dart';
import '../../learning_mode/providers/learning_mode_providers.dart';
import '../domain/practice_recommendations.dart';
import '../models/practice_catalog.dart';
import '../providers/practice_providers.dart';
import '../widgets/roleplay_artwork.dart';
import '../widgets/learning_mode_filter.dart';
import '../widgets/roleplay_scenario_card.dart';

class RoleplayCollectionPage extends ConsumerStatefulWidget {
  const RoleplayCollectionPage.category({required this.categoryId, super.key})
      : recommendedOnly = false;

  const RoleplayCollectionPage.recommended({super.key})
      : categoryId = null,
        recommendedOnly = true;

  final String? categoryId;
  final bool recommendedOnly;

  @override
  ConsumerState<RoleplayCollectionPage> createState() =>
      _RoleplayCollectionPageState();
}

class _RoleplayCollectionPageState
    extends ConsumerState<RoleplayCollectionPage> {
  late final PageController _controller;
  int _currentPage = 0;
  LearningMode? _filter;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: .88);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<RoleplayCatalog> value =
        ref.watch(roleplayCollectionProvider);
    return value.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (_, __) => const Scaffold(
        body: ErrorStateView(title: '场景加载失败', message: '请稍后再试。'),
      ),
      data: _buildCollection,
    );
  }

  Widget _buildCollection(RoleplayCatalog catalog) {
    RoleplayCategory? category;
    if (!widget.recommendedOnly) {
      for (final RoleplayCategory item in catalog.categories) {
        if (item.id == widget.categoryId) category = item;
      }
    }
    final currentMode = ref.watch(learningModeProvider).valueOrNull;
    final themes = {for (final scene in catalog.scenarios) scene.id: scene};
    final List<RoleplayScenario> scenarios = widget.recommendedOnly
        ? recommendedRoleplays(
            catalog.scenarios,
            currentMode,
            featuredOnly: true,
          )
        : catalog.scenarios
            .where((item) => item.categoryId == category?.id)
            .map((item) => _filter == null
                ? item.forLevel(currentMode) ?? item.forLevel(null)
                : item.forLevel(_filter))
            .whereType<RoleplayScenario>()
            .toList();
    final Color start = widget.recommendedOnly
        ? const Color(0xFFE8EEFF)
        : roleplayHexColor(category?.startColor ?? '#E8EEFF');
    final Color end = widget.recommendedOnly
        ? const Color(0xFFF5DDE5)
        : roleplayHexColor(category?.endColor ?? '#F5DDE5');
    final String title = widget.recommendedOnly ? '为你推荐' : category?.title ?? '';
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[start, end],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _CollectionHeader(title: title),
              if (!widget.recommendedOnly)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LearningModeFilter(
                    value: _filter,
                    onChanged: (mode) {
                      if (_controller.hasClients) _controller.jumpToPage(0);
                      setState(() {
                        _filter = mode;
                        _currentPage = 0;
                      });
                    },
                  ),
                ),
              if (scenarios.isEmpty)
                const Expanded(
                  child: ErrorStateView(
                    title: '没有符合条件的场景',
                    message: '试试其他难度。',
                  ),
                )
              else ...<Widget>[
                Expanded(
                  child: PageView.builder(
                    key: const ValueKey<String>('roleplay-collection-pages'),
                    controller: _controller,
                    itemCount: scenarios.length,
                    onPageChanged: (int index) =>
                        setState(() => _currentPage = index),
                    itemBuilder: (BuildContext context, int index) =>
                        Padding(
                      padding: const EdgeInsets.fromLTRB(7, 28, 7, 18),
                      child: RoleplayScenarioCard(
                        key: ValueKey(scenarios[index].practiceRoute),
                        initialScenario: scenarios[index],
                        variants: !widget.recommendedOnly && _filter == null
                            ? themes[scenarios[index].id]!.variants
                            : const {},
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int index = 0; index < scenarios.length; index++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: index == _currentPage ? 22 : 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: index == _currentPage
                                ? AppColors.primaryDark
                                : Colors.white.withValues(alpha: .68),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionHeader extends StatelessWidget {
  const _CollectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned(
              left: 18,
              child: GlassIconButton(
                key: const ValueKey<String>('roleplay-collection-back'),
                size: 44,
                iconSize: 23,
                useOwnLayer: true,
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 76),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
}
