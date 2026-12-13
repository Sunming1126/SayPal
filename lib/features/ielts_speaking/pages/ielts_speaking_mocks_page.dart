import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/ielts_speaking_bank.dart';
import '../widgets/ielts_speaking_bank_cards.dart';

class IeltsSpeakingMocksPage extends ConsumerStatefulWidget {
  const IeltsSpeakingMocksPage({super.key});

  @override
  ConsumerState<IeltsSpeakingMocksPage> createState() =>
      _IeltsSpeakingMocksPageState();
}

class _IeltsSpeakingMocksPageState
    extends ConsumerState<IeltsSpeakingMocksPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7FAFF),
    appBar: AppBar(
      title: const Text('模拟题库'),
      centerTitle: false,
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
          data: (sets) {
            final matches = sets
                .where((mock) {
                  final title = ieltsPreviewTitles[mock.id] ?? '';
                  return '$title ${mock.title} ${mock.cue}'
                      .toLowerCase()
                      .contains(_query);
                })
                .toList(growable: false);
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Column(
                  children: [
                    TextField(
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: '搜索套题或话题',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: matches.isEmpty
                          ? const Center(child: Text('没有找到相关套题'))
                          : ListView.builder(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: matches.length,
                              itemBuilder: (context, index) {
                                final mock = matches[index];
                                return IeltsMockTile(
                                  mock: mock,
                                  onTap: () => context.push(
                                    '/scenario/ielts-speaking/${mock.id}',
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
  );
}
