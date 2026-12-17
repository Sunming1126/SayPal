import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/page_background.dart';
import '../../core/widgets/all_items_button.dart';
import '../learning_mode/providers/learning_mode_providers.dart';
import '../scenario/domain/practice_recommendations.dart';
import '../scenario/providers/practice_providers.dart';
import '../scenario/providers/recent_practice_provider.dart';
import '../scenario/widgets/practice_catalog_cards.dart';
import '../scenario/widgets/roleplay_artwork.dart';
import '../auth/providers/auth_providers.dart';
import '../learning_mode/widgets/learning_mode_picker.dart';
import 'activity_streak.dart';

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
    final checkIn = ref.watch(activityStreakProvider);
    final recent = ref.watch(allRecentPracticeProvider).firstOrNull;
    final catalog = ref.watch(roleplayCollectionProvider).valueOrNull;
    final session = ref.watch(authSessionProvider);
    final preference = ref.watch(learningModeProvider);
    final mode = preference.valueOrNull;
    final recommendations = [
      for (final item in recommendedTutoring(mode, onePerTheme: mode != null))
        tutoringCard(item.theme, item.lesson),
      ...recommendedRoleplays(catalog?.scenarios ?? [], mode).map(roleplayCard),
    ];
    final chosen = recommendations.isEmpty
        ? null
        : recommendations[_selection % recommendations.length];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, compact ? 2 : 10, 20, 112),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '首页',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: session.isLoading || preference.isLoading ? null :
                        () => showLearningModePicker(context,
                            userId: session.valueOrNull?.userId, selected: mode),
                    icon: const Icon(Icons.expand_more, size: 18),
                    iconAlignment: IconAlignment.end,
                    label: Text(mode?.label ?? '等级'),
                  ),
                  _CheckInButton(
                    checkIn: checkIn.valueOrNull,
                    onTap: checkIn.isLoading
                        ? null
                        : () async {
                            try {
                              await ref
                                  .read(activityStreakProvider.notifier)
                                  .checkIn();
                            } on Exception {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('签到暂时无法保存')),
                                );
                              }
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 2),
              PracticeSectionTitle(
                '最近练习',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
                action: AllItemsButton(
                  onPressed: () => context.push('/home/recent'),
                ),
              ),
              SizedBox(height: compact ? 6 : 10),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                child: ListTile(
                  dense: compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onTap: () => context.push('/home/recent'),
                  leading: Icon(
                    recent == null
                        ? Icons.history_rounded
                        : recent.isIelts ? Icons.record_voice_over_rounded : practiceIcon(recent.tutoring),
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
              SizedBox(height: compact ? 12 : 25),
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
              if (chosen != null)
                _HomeRecommendation(
                  item: chosen,
                  compact: compact,
                  onRefresh: recommendations.length < 2
                      ? null
                      : () => setState(() {
                          _selection +=
                              1 + Random().nextInt(recommendations.length - 1);
                        }),
                )
              else
                const Text('暂无同档推荐，可在对话页浏览全部练习。'),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckInButton extends StatelessWidget {
  const _CheckInButton({required this.checkIn, required this.onTap});
  final CheckIn? checkIn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = checkIn?.checkedIn ?? false;
    return Tooltip(
      message: active ? '今天已签到' : '点击签到',
      child: TextButton(
        key: const ValueKey('home-check-in'),
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: active
                    ? const [Color(0xFFFFBE48), Color(0xFFD64121)]
                    : const [Color(0xFFA7B1BF), Color(0xFF667387)],
              ).createShader(bounds),
              child: const Icon(
                Icons.local_fire_department_rounded,
                size: 28,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              '${checkIn?.count ?? 0}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: active
                    ? const Color(0xFF9D431F)
                    : AppColors.textSecondary,
              ),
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
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final accent = practiceAccent(item.tutoring);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Row(
              children: [
                Icon(practiceIcon(item.tutoring), color: accent, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.tutoring ? '家教课' : '角色扮演',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '刷新推荐',
                  onPressed: onRefresh,
                  color: AppColors.textSecondary,
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: compact ? 2.65 : 1.85,
                child: RoleplayArtwork(
                  asset: item.artwork,
                  fallback: AppColors.primarySoft,
                ),
              ),
            ),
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
