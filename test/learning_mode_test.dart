import 'package:app_auth/app_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/auth/pages/auth_page.dart';
import 'package:saypal/features/auth/providers/auth_providers.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/learning_mode/providers/learning_mode_providers.dart';
import 'package:saypal/features/learning_mode/widgets/learning_mode_tile.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';
import 'package:saypal/features/scenario/domain/practice_recommendations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('email registration asks for a learning mode before returning', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AuthPage()),
                ),
                child: const Text('打开注册'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开注册'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('注册账号'));
    await tester.tap(find.text('注册账号'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );
    await tester.enterText(field('显示名称'), 'Test learner');
    await tester.enterText(field('邮箱'), 'student@example.test');
    await tester.enterText(field('密码'), 'test-password');
    await tester.enterText(field('确认密码'), 'test-password');
    await tester.ensureVisible(find.text('发送验证码'));
    await tester.tap(find.text('发送验证码'));
    await tester.pumpAndSettle();
    await tester.enterText(field('六位数字验证码'), '123456');
    await tester.ensureVisible(find.text('验证并注册'));
    await tester.tap(find.text('验证并注册'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('初级 · 适合刚学英语的小学生'));
    await tester.pumpAndSettle();
    final user = await container.read(authServiceProvider).restore();
    expect(user, isNotNull);
    expect(find.text('打开注册'), findsOneWidget);
    expect(
      await container.read(learningModeRepositoryProvider).load(user!.userId),
      LearningMode.beginner,
    );
  });

  test('all mode recommendations match the catalog difficulty', () async {
    final catalog = await PracticeCatalogRepository().catalog();
    final beginnerScenes = recommendedRoleplays(
      catalog.scenarios,
      LearningMode.beginner,
    );
    expect(
      beginnerScenes.where((scene) => scene.categoryId == 'family'),
      hasLength(6),
    );
    for (final mode in LearningMode.values) {
      final recommendations = recommendedRoleplays(catalog.scenarios, mode);
      expect(recommendations, isNotEmpty);
      expect(
        recommendations.every((scene) => scene.learningMode == mode),
        isTrue,
      );
      expect(
        recommendedTutoring(
          mode,
        ).every((item) => item.lesson.learningMode == mode),
        isTrue,
      );
    }
    expect(
      beginnerScenes.map((scene) => scene.id),
      isNot(contains('hotel-checkin')),
    );
    expect(
      catalog.scenarios.map((scene) => scene.id),
      contains('hotel-checkin'),
    );
    expect(
      recommendedTutoring(
        LearningMode.beginner,
      ).map((entry) => entry.lesson.id),
      contains('my-school'),
    );
  });

  testWidgets('profile picker saves and applies only the active account mode', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith(
          (_) => Stream.value(
            const AuthSession(userId: 'a', displayName: 'A', email: ''),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final repository = container.read(learningModeRepositoryProvider);
    await repository.save(null, LearningMode.beginner);
    await repository.save('b', LearningMode.intermediate);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: LearningModeTile())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('学习模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('高级 · 适合大学生'));
    await tester.pumpAndSettle();

    expect(find.text('高级'), findsOneWidget);
    expect(await repository.load('a'), LearningMode.advanced);
    expect(await repository.load('b'), LearningMode.intermediate);
    expect(await repository.load(null), LearningMode.beginner);
  });
}
