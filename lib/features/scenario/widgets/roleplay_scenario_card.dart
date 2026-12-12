import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../learning_mode/models/learning_mode.dart';
import '../models/practice_catalog.dart';
import '../providers/practice_providers.dart';
import 'roleplay_artwork.dart';

class RoleplayScenarioCard extends ConsumerStatefulWidget {
  const RoleplayScenarioCard({
    required this.initialScenario,
    required this.variants,
    super.key,
  });

  final RoleplayScenario initialScenario;
  final Map<LearningMode, RoleplayScenario> variants;

  @override
  ConsumerState<RoleplayScenarioCard> createState() =>
      _RoleplayScenarioCardState();
}

class _RoleplayScenarioCardState extends ConsumerState<RoleplayScenarioCard> {
  LearningMode? _selected;

  @override
  Widget build(BuildContext context) {
    final item = widget.variants[_selected] ?? widget.initialScenario;
    final Set<String> favorites =
        ref.watch(roleplayFavoritesProvider).valueOrNull ?? const <String>{};
    final bool favorite = favorites.contains(item.id);
    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: const Color(0x2815213A),
      borderRadius: BorderRadius.circular(34),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(
          children: <Widget>[
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: RoleplayArtwork(
                      asset: item.imageAsset,
                      fallback: const Color(0xFFE8EEFA),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.white.withValues(alpha: .86),
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: ValueKey<String>('collection-favorite-${item.id}'),
                        tooltip: favorite ? '取消收藏' : '收藏',
                        onPressed: () => ref
                            .read(roleplayFavoritesProvider.notifier)
                            .toggle(item.id),
                        icon: Icon(
                          favorite
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: favorite
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              item.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Text(
              item.situation,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 15,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            if (widget.variants.length > 1)
              SegmentedButton<LearningMode>(
                segments: [
                  for (final level in widget.variants.keys)
                    ButtonSegment(
                      value: level,
                      label: Text(
                        level.label,
                        key: ValueKey('variant-${level.name}'),
                      ),
                    ),
                ],
                selected: {item.variantLevel!},
                showSelectedIcon: false,
                onSelectionChanged: (levels) =>
                    setState(() => _selected = levels.single),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  item.difficulty,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                key: ValueKey<String>('start-roleplay-${item.id}'),
                onPressed: () => context.push(item.practiceRoute),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF172033),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  '开始练习',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
