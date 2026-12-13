import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../data/ielts_speaking_bank.dart';
import 'ielts_speaking_practice_page.dart';

class IeltsSpeakingBankPage extends ConsumerWidget {
  const IeltsSpeakingBankPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: const Color(0xFFF7FAFF),
    appBar: AppBar(title: const Text('雅思口语')),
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
          data: (sets) => ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: sets.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text(
                    '模拟题 · ${sets.length} 套\n$ieltsSpeakingSourceName',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                );
              }
              final mock = sets[index - 1];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: Text(mock.title),
                  subtitle: Text(
                    mock.cue,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      context.push('/scenario/ielts-speaking/${mock.id}'),
                ),
              );
            },
          ),
        ),
  );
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
