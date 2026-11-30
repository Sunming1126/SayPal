import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/page_background.dart';
import '../scenario/data/tutoring_catalog.dart';
import '../scenario/providers/practice_providers.dart';
import '../scenario/providers/recent_practice_provider.dart';
import '../scenario/widgets/practice_catalog_cards.dart';
import '../scenario/widgets/roleplay_artwork.dart';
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
    final recommendations = [
      for (final theme in tutoringThemes)
        for (final lesson in theme.lessons) tutoringCard(theme, lesson),
      ...?catalog?.scenarios.map(roleplayCard),
    ];
    final chosen = recommendations[_selection % recommendations.length];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, compact ? 2 : 10, 20, 112),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: _CheckInButton(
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
              ),
              SizedBox(height: compact ? 3 : 18),
              PracticeSectionTitle(
                '最近练习',
                action: TextButton(
                  onPressed: () => context.push('/home/recent'),
                  child: const Text('全部'),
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
              _HomeRecommendation(
                item: chosen,
                compact: compact,
                onRefresh: () => setState(() {
                  _selection +=
                      1 + Random().nextInt(recommendations.length - 1);
                }),
              ),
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
                aspectRatio: compact ? 2.6 : 1.85,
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
