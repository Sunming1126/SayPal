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
    final current = selected.valueOrNull ?? PagePalette.mist;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: _PaletteSwatch(current),
        title: const Text(
          '页面背景',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              current.label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        onTap: selected.isLoading ? null : () => _choose(context, ref, current),
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    PagePalette current,
  ) async {
    final palette = await showModalBottomSheet<PagePalette>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                '选择页面背景',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
            ),
            for (final option in PagePalette.values)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                selected: option == current,
                selectedTileColor: AppColors.primarySoft,
                leading: _PaletteSwatch(option),
                title: Text(option.label),
                trailing: option == current
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
          ],
        ),
      ),
    );
    if (palette == null || !context.mounted) return;
    try {
      await ref.read(pagePaletteProvider.notifier).select(palette);
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('背景暂时无法保存')));
      }
    }
  }
}

class _PaletteSwatch extends StatelessWidget {
  const _PaletteSwatch(this.palette);

  final PagePalette palette;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: palette.gradient,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppColors.outline),
    ),
    child: const SizedBox(width: 36, height: 30),
  );
}
