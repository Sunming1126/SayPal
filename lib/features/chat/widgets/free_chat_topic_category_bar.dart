import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class FreeChatTopicCategoryBar extends StatefulWidget {
  const FreeChatTopicCategoryBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  State<FreeChatTopicCategoryBar> createState() =>
      _FreeChatTopicCategoryBarState();
}

class _FreeChatTopicCategoryBarState extends State<FreeChatTopicCategoryBar> {
  final _scroll = ScrollController();
  bool _atEnd = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_trackScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _trackScroll() {
    final end = _scroll.position.extentAfter < 1;
    if (end != _atEnd) setState(() => _atEnd = end);
  }

  void _revealCategories() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = _atEnd
        ? position.minScrollExtent
        : (position.pixels + position.viewportDimension * .72)
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabHeight =
        48 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.outline)),
        ),
        child: SizedBox(
          height: tabHeight.toDouble(),
          child: Row(
            children: [
              Expanded(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [
                      Colors.white,
                      Colors.white,
                      if (!_atEnd) Colors.transparent,
                    ],
                    stops: [0, if (!_atEnd) .94, 1],
                  ).createShader(bounds),
                  child: ListView(
                    key: const ValueKey('free-chat-topic-categories'),
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final category in widget.categories)
                        _CategoryLabel(
                          label: category,
                          selected: category == widget.selected,
                          onTap: () => widget.onSelected(category),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: IconButton(
                  tooltip: _atEnd ? '返回首个话题分类' : '查看更多话题分类',
                  color: AppColors.textSecondary,
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    _atEnd
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 20,
                  ),
                  onPressed: _revealCategories,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? AppColors.primaryDark
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 3,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
