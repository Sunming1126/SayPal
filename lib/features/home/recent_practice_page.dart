import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/page_background.dart';
import '../scenario/providers/recent_practice_provider.dart';
import '../scenario/widgets/practice_catalog_cards.dart';

class RecentPracticePage extends ConsumerWidget {
  const RecentPracticePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(allRecentPracticeProvider);
    final palette =
        ref.watch(pagePaletteProvider).valueOrNull ?? PagePalette.mist;
    return Scaffold(
      backgroundColor: palette.top,
      appBar: AppBar(
        backgroundColor: palette.top,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const Text('最近练习'),
      ),
      body: PageBackground(
        child: SafeArea(
          top: false,
          child: entries.isEmpty
              ? const Center(child: Text('还没有练习记录'))
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final accent = practiceAccent(entry.tutoring);
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => context.push(entry.route),
                        leading: CircleAvatar(
                          backgroundColor: accent.withValues(alpha: .12),
                          child: Icon(
                            entry.isIelts
                                ? Icons.record_voice_over_rounded
                                : practiceIcon(entry.tutoring),
                            color: accent,
                          ),
                        ),
                        title: Text(entry.title),
                        subtitle: Text(entry.featureLabel),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
