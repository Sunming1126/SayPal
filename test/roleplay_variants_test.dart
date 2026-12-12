import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';
import 'package:saypal/features/scenario/domain/practice_recommendations.dart';
import 'package:saypal/features/scenario/widgets/roleplay_artwork.dart';
import 'package:saypal/features/scenario/widgets/roleplay_scenario_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'each level recommends the same café theme with its own content',
    () async {
      final catalog = await PracticeCatalogRepository().catalog();
      final theme = catalog.scenarios.firstWhere(
        (item) => item.id == 'cafe-order',
      );
      expect(theme.variants.keys, unorderedEquals(LearningMode.values));
      expect(
        theme.variants.values.map((item) => item.imageAsset).toSet(),
        hasLength(3),
      );
      expect(
        theme.variants.values.map((item) => item.opening).toSet(),
        hasLength(3),
      );
      for (final level in LearningMode.values) {
        final results = recommendedRoleplays(
          catalog.scenarios,
          level,
        ).where((item) => item.id == 'cafe-order');
        expect(
          results.single.practiceRoute,
          '/scenario/roleplay/cafe-order?level=${level.name}',
        );
      }
      expect(theme.forLevel(null)!.variantLevel, LearningMode.beginner);
      final beginner = theme.forLevel(LearningMode.beginner)!.goalCriteria!;
      expect(beginner.advance(0, 'Hello!'), 0);
      expect(beginner.advance(0, 'Milk, please.'), 1);
      expect(beginner.advance(1, 'Milk, please.'), 1);
      expect(beginner.advance(1, 'A small one, thank you.'), 3);
      final intermediate = theme
          .forLevel(LearningMode.intermediate)!
          .goalCriteria!;
      expect(intermediate.advance(0, 'Milk, please.'), 0);
      expect(intermediate.advance(0, 'Could I have a medium latte?'), 1);
      expect(intermediate.advance(1, 'Less sugar, please.'), 1);
      expect(
        intermediate.advance(1, 'Less sugar because I prefer it bitter.'),
        2,
      );
      expect(intermediate.advance(2, 'To go, please.'), 3);
      final advanced = theme.forLevel(LearningMode.advanced)!.goalCriteria!;
      expect(advanced.advance(0, 'Could I have a medium latte?'), 0);
      expect(
        advanced.advance(0, 'Could you recommend a dairy-free alternative?'),
        1,
      );
      expect(
        advanced.advance(
          1,
          'I would choose soy over regular milk because I avoid dairy, whereas dairy is in the latte.',
        ),
        2,
      );
      expect(
        advanced.advance(2, 'I’ll go with the soy latte. What’s the total?'),
        3,
      );
    },
  );

  testWidgets(
    'switching a café card changes its cover and opens the chosen level',
    (tester) async {
      final catalog = (await tester.runAsync(
        PracticeCatalogRepository().catalog,
      ))!;
      final theme = catalog.scenarios.firstWhere(
        (item) => item.id == 'cafe-order',
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: Center(
                child: SizedBox(
                  width: 325,
                  height: 490,
                  child: RoleplayScenarioCard(
                    initialScenario: theme.forLevel(LearningMode.beginner)!,
                    variants: theme.variants,
                  ),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/scenario/roleplay/:id',
            builder: (_, state) => Scaffold(
              body: Text('level: ${state.uri.queryParameters['level']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();
      final artwork = find.byType(RoleplayArtwork);
      expect(
        tester.widget<RoleplayArtwork>(artwork).asset,
        endsWith('cafe-order-beginner.webp'),
      );
      await tester.tap(find.byKey(const ValueKey('variant-advanced')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<RoleplayArtwork>(artwork).asset,
        endsWith('cafe-order-advanced.webp'),
      );
      await tester.tap(find.text('开始练习'));
      await tester.pumpAndSettle();
      expect(find.text('level: advanced'), findsOneWidget);
    },
  );
}
