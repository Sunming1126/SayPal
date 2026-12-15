import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../scenario/providers/recent_practice_provider.dart';
import '../data/ielts_speaking_bank.dart';
import '../models/ielts_speaking_mock.dart';
import '../widgets/ielts_speaking_bank_cards.dart';
import 'ielts_speaking_practice_page.dart';

class IeltsSpeakingBankPage extends ConsumerWidget {
  const IeltsSpeakingBankPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: const Color(0xFFF7FAFF),
    appBar: AppBar(
      title: const Text('雅思口语'),
      centerTitle: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    body: ref
        .watch(ieltsSpeakingBankProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(ieltsSpeakingBankProvider),
              child: const Text('题库加载失败，点击重试'),
            ),
          ),
          data: (sets) => _BankOverview(sets: sets),
        ),
  );
}

class _BankOverview extends ConsumerStatefulWidget {
  const _BankOverview({required this.sets});

  final List<IeltsSpeakingMock> sets;

  @override
  ConsumerState<_BankOverview> createState() => _BankOverviewState();
}

class _BankOverviewState extends ConsumerState<_BankOverview> {
  late final _today = DateTime.now();
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final sets = widget.sets;
    final byId = {for (final mock in sets) mock.id: mock};
    final recent = ref.watch(recentPracticeProvider).valueOrNull;
    final lastId = recent
        ?.where((entry) => entry.isIelts)
        .firstOrNull
        ?.route
        .split('/')
        .last;
    final last = byId[lastId];
    final choices = <IeltsSpeakingMock>[
      for (final id in ieltsFeaturedCovers.keys)
        if (id != lastId) ?byId[id],
    ];
    final day = DateTime.utc(
      _today.year,
      _today.month,
      _today.day,
    ).difference(DateTime.utc(2026)).inDays;
    final featured = choices.isEmpty
        ? null
        : choices[(day + _offset) % choices.length];
    final preview = [
      ...choices,
      ...sets.where((set) => !ieltsFeaturedCovers.containsKey(set.id)),
    ].where((set) => set != featured && set != last).take(3);
    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (featured != null) ...[
            IeltsBankSectionTitle(
              '推荐练习',
              action: choices.length < 2
                  ? null
                  : TextButton.icon(
                      onPressed: () => setState(() => _offset++),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('换一套'),
                    ),
            ),
            IeltsFeaturedMockCard(
              mock: featured,
              onTap: () =>
                  context.push('/scenario/ielts-speaking/${featured.id}'),
            ),
            const SizedBox(height: 19),
          ],
          if (last != null) ...[
            const IeltsBankSectionTitle('上次练习'),
            IeltsMockTile(
              mock: last,
              onTap: () => context.push('/scenario/ielts-speaking/${last.id}'),
            ),
            const SizedBox(height: 12),
          ],
          const IeltsBankSectionTitle('历年真题'),
          const IeltsPastPapersNotice(),
          const SizedBox(height: 16),
          IeltsBankSectionTitle(
            '模拟题库',
            action: TextButton(
              onPressed: sets.isEmpty
                  ? null
                  : () => context.push('/scenario/ielts-speaking/mocks'),
              child: Text('查看全部 ${sets.length} 套 ›'),
            ),
          ),
          for (final mock in preview)
            IeltsMockTile(
              mock: mock,
              onTap: () => context.push('/scenario/ielts-speaking/${mock.id}'),
            ),
          const SizedBox(height: 8),
          const Text(
            '原创模拟题 · $ieltsSpeakingSourceName',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class IeltsSpeakingMockEntry extends ConsumerWidget {
  const IeltsSpeakingMockEntry({required this.mockId, super.key});

  final String mockId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(ieltsSpeakingBankProvider)
      .when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => const IeltsSpeakingBankPage(),
        data: (sets) {
          for (final mock in sets) {
            if (mock.id == mockId) {
              return IeltsSpeakingPracticePage(
                key: ValueKey(mockId),
                mock: mock,
              );
            }
          }
          return const IeltsSpeakingBankPage();
        },
      );
}
