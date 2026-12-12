import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/theme/app_theme.dart';
import '../features/learning_mode/providers/learning_mode_providers.dart';
import 'voice_chat_providers.dart';

final tutoringCallPausedProvider = StateProvider<bool>((ref) => false);

/// 四栏主壳：底部导航使用液态玻璃（玻璃只属于导航与控制层）。
class MainShell extends ConsumerStatefulWidget {
  const MainShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  /// 测试钩子：纯 Dart 测试环境关闭玻璃渲染（着色器不可用时）。
  static bool disableGlass = false;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _tutoringChannel = MethodChannel('saypal/tutoring_navigation');

  StatefulNavigationShell get navigationShell => widget.navigationShell;
  bool _tutoringCallPaused = false;
  bool _returningToTutoring = false;
  bool get _supportsTutoringNavigation =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const List<_TabSpec> _tabs = <_TabSpec>[
    _TabSpec(
      route: '/home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: '首页',
    ),
    _TabSpec(
      route: '/scenario',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
      label: '对话',
    ),
    _TabSpec(
      route: '/review',
      icon: Icons.book_outlined,
      selectedIcon: Icons.book_rounded,
      label: '复习',
    ),
    _TabSpec(
      route: '/profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: '我的',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (_supportsTutoringNavigation) {
      _tutoringChannel.setMethodCallHandler((call) async {
        if (call.method == 'navigationChanged') await _readTutoringNavigation();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_readTutoringNavigation());
      });
    }
    if (rtcChatEnabled) {
      ref.listenManual(learningModeProvider, (_, next) {
        if (!next.isLoading && !next.hasError) {
          ref.read(rtcVoiceSessionApiProvider).prefetchFreeChat(next.valueOrNull);
        }
      }, fireImmediately: true);
    }
  }

  @override
  void dispose() {
    if (_supportsTutoringNavigation) {
      _tutoringChannel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  Future<void> _readTutoringNavigation() async {
    try {
      final state = await _tutoringChannel.invokeMapMethod<String, Object?>(
        'navigationState',
      );
      if (!mounted || state == null) return;
      final paused = state['hasPausedCall'] == true;
      if (paused != _tutoringCallPaused) {
        setState(() => _tutoringCallPaused = paused);
      }
      ref.read(tutoringCallPausedProvider.notifier).state = paused;
      final tab = state['tab'];
      if (tab is int && tab >= 0 && tab < _tabs.length) {
        context.go(_tabs[tab].route);
      }
    } on MissingPluginException {
      // Other hosts do not expose the Android tutoring activity.
    } on PlatformException {
      // A subsequent Android navigation event can refresh the state.
    }
  }

  Future<void> _resumeTutoring() async {
    if (_returningToTutoring) return;
    _returningToTutoring = true;
    try {
      final opened = await _tutoringChannel.invokeMethod<bool>('resumeCall');
      if (!mounted) return;
      if (opened != true) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('家教通话已结束')));
      }
      await _readTutoringNavigation();
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('暂时无法返回家教通话')));
      }
    } finally {
      _returningToTutoring = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bar = MainShell.disableGlass
        ? _buildFallbackBar()
        : GlassTabBar.bottom(
            tabs: <GlassTab>[
              for (final _TabSpec tab in _tabs)
                GlassTab(
                  icon: Icon(tab.icon),
                  activeIcon: Icon(tab.selectedIcon),
                  label: tab.label,
                ),
            ],
            selectedIndex: navigationShell.currentIndex,
            onTabSelected: _selectTab,
            selectedIconColor: AppColors.primary,
            unselectedIconColor: AppColors.textSecondary,
            selectedLabelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
          );
    return Scaffold(
      extendBody: !_tutoringCallPaused,
      body: navigationShell,
      bottomNavigationBar: _tutoringCallPaused
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Material(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.mic_off_outlined),
                      title: const Text('家教通话已收起'),
                      subtitle: const Text('麦克风已暂停'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _resumeTutoring,
                    ),
                  ),
                ),
                bar,
              ],
            )
          : bar,
    );
  }

  Widget _buildFallbackBar() {
    return NavigationBar(
      selectedIndex: navigationShell.currentIndex,
      onDestinationSelected: _selectTab,
      destinations: <Widget>[
        for (final _TabSpec tab in _tabs)
          NavigationDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.selectedIcon),
            label: tab.label,
          ),
      ],
    );
  }

  void _selectTab(int index) {
    final int previousIndex = navigationShell.currentIndex;
    navigationShell.goBranch(index, initialLocation: index == previousIndex);
  }
}

class _TabSpec {
  const _TabSpec({
    required this.route,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}
