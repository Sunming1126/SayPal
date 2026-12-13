import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/main_shell.dart';
import '../../app/voice_chat_providers.dart';
import '../../features/auth/pages/auth_page.dart';
import '../../features/chat/pages/voice_chat_page.dart';
import '../../features/chat/pages/chat_page.dart';
import '../../features/home/home_page.dart';
import '../../features/ielts_speaking/pages/ielts_speaking_bank_page.dart';
import '../../features/ielts_speaking/pages/ielts_speaking_mocks_page.dart';
import '../../features/home/recent_practice_page.dart';
import '../../features/learning/pages/lesson_cover_page.dart';
import '../../features/learning/pages/lesson_play_page.dart';
import '../../features/learning/pages/learning_map_page.dart';
import '../../features/learning/pages/theme_course_page.dart';
import '../../features/membership/pages/membership_page.dart';
import '../../features/profile/pages/profile_page.dart';
import '../../features/scenario/data/seed_scenarios.dart';
import '../../features/scenario/data/tutoring_catalog.dart';
import '../../features/scenario/models/scenario_models.dart';
import '../../features/scenario/pages/scenario_intro_page.dart';
import '../../features/scenario/pages/scenario_session_page.dart';
import '../../features/scenario/pages/custom_roleplay_page.dart';
import '../../features/scenario/pages/oral_practice_entry_page.dart';
import '../../features/scenario/pages/dialogue_page.dart';
import '../../features/scenario/pages/practice_library_page.dart';
import '../../features/scenario/pages/roleplay_collection_page.dart';
import '../../features/scenario/pages/roleplay_session_page.dart';
import '../../features/scenario/pages/tutoring_theme_page.dart';
import '../../features/scenario/pages/translation_page.dart';
import '../../features/scenario/pages/video_roleplay_page.dart';
import '../../features/statistics/pages/statistics_page.dart';
import '../../features/vocabulary/pages/dictionary_search_page.dart';
import '../../features/vocabulary/pages/vocabulary_page.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// 应用路由。四个底部导航分支使用 StatefulNavigationShell 保持各页状态；
/// 二级页（课程/情景会话/生词本/统计）在根导航器上全屏打开。
GoRouter buildAppRouter(Ref ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) => MainShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/home',
                builder: (BuildContext context, GoRouterState state) =>
                    const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/scenario',
                builder: (BuildContext context, GoRouterState state) =>
                    const DialoguePage(),
                routes: [
                  GoRoute(
                    path: 'free-chat',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const _FreeChatEntry(),
                  ),
                  GoRoute(
                    path: 'ielts-speaking',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => const IeltsSpeakingBankPage(),
                    routes: [
                      GoRoute(
                        path: 'mocks',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, _) => const IeltsSpeakingMocksPage(),
                      ),
                      GoRoute(
                        path: ':mockId',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, state) => IeltsSpeakingMockEntry(
                          mockId: state.pathParameters['mockId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'dictionary',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const DictionarySearchPage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/review',
                builder: (BuildContext context, GoRouterState state) =>
                    const ReviewPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/profile',
                builder: (BuildContext context, GoRouterState state) =>
                    const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
      // —— 二级页面（根导航器全屏） ——
      GoRoute(
        path: '/learning',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const LearningMapPage(),
      ),
      GoRoute(path: '/chat', redirect: (_, _) => '/scenario/free-chat'),
      GoRoute(
        path: '/home/recent',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const RecentPracticePage(),
      ),
      GoRoute(
        path: '/scenario/tutoring',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const PracticeLibraryPage(tutoring: true),
      ),
      GoRoute(
        path: '/scenario/tutoring/:themeId',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (context, state) {
          final id = state.pathParameters['themeId'];
          return tutoringThemes.any((theme) => theme.id == id)
              ? null
              : '/scenario/tutoring';
        },
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: TutoringThemePage(
            initialLessonId: state.uri.queryParameters['lesson'],
            theme: tutoringThemes.firstWhere(
              (theme) => theme.id == state.pathParameters['themeId'],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/scenario/video-practice',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => hasNativeOralPractice
            ? const OralPracticeEntryPage()
            : const VideoRoleplayCatalogPage(),
        routes: [
          GoRoute(
            path: ':lessonId',
            builder: (context, state) =>
                hasNativeOralPractice &&
                    !isStandaloneTutoringVideo(state.pathParameters['lessonId'])
                ? const OralPracticeEntryPage()
                : VideoRoleplayLessonPage(
                    key: state.pageKey,
                    lessonId: state.pathParameters['lessonId']!,
                  ),
          ),
        ],
      ),
      GoRoute(
        path: '/scenario/roleplay',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const PracticeLibraryPage(),
      ),
      GoRoute(
        path: '/scenario/roleplay/custom',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const CustomRoleplayPage(),
      ),
      GoRoute(
        path: '/scenario/roleplay/custom/saved',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            CustomRoleplayPage(
              showSaved: true,
              initialSceneId: state.uri.queryParameters['scene'],
            ),
      ),
      GoRoute(
        path: '/scenario/roleplay/recommended',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const RoleplayCollectionPage.recommended(),
      ),
      GoRoute(
        path: '/scenario/roleplay/category/:categoryId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            RoleplayCollectionPage.category(
              categoryId: state.pathParameters['categoryId']!,
            ),
      ),
      GoRoute(
        path: '/scenario/roleplay/:scenarioId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            RoleplaySessionPage(
              scenarioId: state.pathParameters['scenarioId']!,
              level: state.uri.queryParameters['level'],
            ),
      ),
      GoRoute(
        path: '/scenario/tutor',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (BuildContext context, GoRouterState state) =>
            '/learning?tab=theme',
      ),
      GoRoute(
        path: '/scenario/tutor/:courseId/practice/:stage',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (BuildContext context, GoRouterState state) =>
            '/learning/theme/${state.pathParameters['courseId']}'
            '/practice/${state.pathParameters['stage']}',
      ),
      GoRoute(
        path: '/scenario/tutor/:courseId',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (BuildContext context, GoRouterState state) =>
            '/learning/theme/${state.pathParameters['courseId']}',
      ),
      GoRoute(
        path: '/learning/lesson/:lessonId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            LessonCoverPage(lessonId: state.pathParameters['lessonId']!),
        routes: <RouteBase>[
          GoRoute(
            path: 'play',
            parentNavigatorKey: rootNavigatorKey,
            builder: (BuildContext context, GoRouterState state) =>
                LessonPlayPage(lessonId: state.pathParameters['lessonId']!),
          ),
        ],
      ),
      GoRoute(
        path: '/scenario/translate',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const TranslationPage(),
      ),
      GoRoute(
        path: '/scenario/:scenarioId',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (BuildContext context, GoRouterState state) {
          final LifeScenario? scenario = findScenario(
            state.pathParameters['scenarioId'] ?? '',
          );
          if (scenario == null) {
            return '/scenario';
          }
          return null;
        },
        builder: (BuildContext context, GoRouterState state) =>
            ScenarioIntroPage(
              scenario: findScenario(state.pathParameters['scenarioId']!)!,
            ),
        routes: <RouteBase>[
          GoRoute(
            path: 'session',
            parentNavigatorKey: rootNavigatorKey,
            builder: (BuildContext context, GoRouterState state) =>
                ScenarioSessionPage(
                  scenarioId: state.pathParameters['scenarioId']!,
                ),
          ),
        ],
      ),
      GoRoute(
        path: '/learning/theme/:courseId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            ThemeCoursePage(courseId: state.pathParameters['courseId']!),
        routes: <RouteBase>[
          GoRoute(
            path: 'practice/:stage',
            parentNavigatorKey: rootNavigatorKey,
            builder: (BuildContext context, GoRouterState state) =>
                ThemeCoursePracticePage(
                  courseId: state.pathParameters['courseId']!,
                  stage: state.pathParameters['stage']!,
                ),
          ),
        ],
      ),
      GoRoute(
        path: '/vocabulary',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const VocabularyPage(),
      ),
      GoRoute(
        path: '/profile/vocabulary',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (BuildContext context, GoRouterState state) => '/vocabulary',
      ),
      GoRoute(
        path: '/profile/statistics',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const StatisticsPage(),
      ),
      // —— 登录与会员（不强制登录；会员详情页可浏览，购买前才要求登录） ——
      GoRoute(
        path: '/auth',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage<void>(fullscreenDialog: true, child: AuthPage()),
      ),
      GoRoute(
        path: '/profile/membership',
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) =>
            const MembershipPage(),
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return buildAppRouter(ref);
});

class _FreeChatEntry extends ConsumerWidget {
  const _FreeChatEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(tutoringCallPausedProvider)) {
      return Scaffold(
        appBar: AppBar(title: const Text('自由对话')),
        body: const Center(child: Text('请先返回并结束当前家教通话')),
      );
    }
    return websocketChatEnabled ? const VoiceChatPage() : const ChatPage();
  }
}
