import 'package:flutter/material.dart';

Future<void> showPracticeHint(
  BuildContext context, {
  required Future<String> Function() load,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _PracticeHintSheet(load: load),
);

class _PracticeHintSheet extends StatefulWidget {
  const _PracticeHintSheet({required this.load});

  final Future<String> Function() load;

  @override
  State<_PracticeHintSheet> createState() => _PracticeHintSheetState();
}

class _PracticeHintSheetState extends State<_PracticeHintSheet> {
  late Future<String> _hint = widget.load();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('AI 提示', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          FutureBuilder<String>(
            future: _hint,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Row(
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('正在生成提示…'),
                  ],
                );
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('暂时无法生成提示，请重试。'),
                    TextButton(
                      onPressed: () => setState(() => _hint = widget.load()),
                      child: const Text('重试'),
                    ),
                  ],
                );
              }
              return SelectableText(snapshot.requireData);
            },
          ),
        ],
      ),
    ),
  );
}
