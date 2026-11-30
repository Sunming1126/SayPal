import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/local_store.dart';
import 'app_theme.dart';

enum PagePalette {
  mist('雾白', Color(0xFFDFE7F3), Color(0xFFFDFEFF)),
  sky('晴空蓝', Color(0xFFD8E9F9), Color(0xFFF7FBFF)),
  mint('薄荷绿', Color(0xFFD9EBE3), Color(0xFFF9FDFB)),
  lavender('淡薰衣草', Color(0xFFE7DEF4), Color(0xFFFDFBFF)),
  peach('蜜桃米白', Color(0xFFF3E3D8), Color(0xFFFFFCF8));

  const PagePalette(this.label, this.top, this.bottom);
  final String label;
  final Color top, bottom;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, Color.lerp(top, bottom, .72)!, bottom],
    stops: const [0, .45, 1],
  );
}

final pagePaletteProvider =
    AsyncNotifierProvider<PagePaletteController, PagePalette>(
      PagePaletteController.new,
    );

class PagePaletteController extends AsyncNotifier<PagePalette> {
  static const _key = 'saypal.appearance.background';

  @override
  Future<PagePalette> build() async {
    final name = await ref.watch(localStoreProvider).getString(_key);
    return PagePalette.values
            .where((palette) => palette.name == name)
            .firstOrNull ??
        PagePalette.mist;
  }

  Future<void> select(PagePalette palette) async {
    if (state.valueOrNull == palette) return;
    await ref.read(localStoreProvider).setString(_key, palette.name);
    state = AsyncData(palette);
  }
}

class PageBackground extends ConsumerWidget {
  const PageBackground({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette =
        ref.watch(pagePaletteProvider).valueOrNull ?? PagePalette.mist;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.gradient),
        child: child,
      ),
    );
  }
}

class PageBackgroundPicker extends ConsumerWidget {
  const PageBackgroundPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(pagePaletteProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('页面背景', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final palette in PagePalette.values)
                  ChoiceChip(
                    label: Text(palette.label),
                    selected:
                        (selected.valueOrNull ?? PagePalette.mist) == palette,
                    selectedColor: AppColors.primarySoft,
                    avatar: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: palette.gradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.outline),
                      ),
                      child: const SizedBox.square(dimension: 22),
                    ),
                    onSelected: selected.isLoading
                        ? null
                        : (_) async {
                            try {
                              await ref
                                  .read(pagePaletteProvider.notifier)
                                  .select(palette);
                            } on Exception {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('背景暂时无法保存')),
                                );
                              }
                            }
                          },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
