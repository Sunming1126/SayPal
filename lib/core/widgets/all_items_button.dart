import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AllItemsButton extends StatelessWidget {
  const AllItemsButton({
    required this.onPressed,
    this.label = '全部',
    this.expanded,
    this.selected,
    super.key,
  });

  final VoidCallback onPressed;
  final String label;
  final bool? expanded;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    expanded: expanded,
    child: TextButton.icon(
      onPressed: onPressed,
      iconAlignment: IconAlignment.end,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        backgroundColor: selected == true ? const Color(0xFFE2E6ED) : null,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      label: Text(expanded == true ? '收起' : label),
      icon: Icon(switch (expanded) {
        true => Icons.expand_less_rounded,
        false => Icons.expand_more_rounded,
        null => Icons.chevron_right_rounded,
      }, size: 18),
    ),
  );
}
