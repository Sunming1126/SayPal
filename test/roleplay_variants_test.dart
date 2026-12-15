import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:saypal/features/learning_mode/models/learning_mode.dart';
import 'package:saypal/features/learning_mode/providers/learning_mode_providers.dart';
import 'package:saypal/features/scenario/data/practice_catalog_repository.dart';
import 'package:saypal/features/scenario/domain/practice_recommendations.dart';
import 'package:saypal/features/scenario/pages/roleplay_collection_page.dart';
import 'package:saypal/features/scenario/providers/practice_providers.dart';
import 'package:saypal/features/scenario/widgets/learning_mode_filter.dart';
import 'package:saypal/features/scenario/widgets/roleplay_artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'each category has six unique cards with level-specific practice',
    () async {
      final catalog = await PracticeCatalogRepository().catalog();
      final assets = (await AssetManifest.loadFromAssetBundle(
        rootBundle,
      )).listAssets().toSet();
      expect(catalog.scenarios.map((scene) => scene.id).toSet(), hasLength(30));
      final covers = <String>{};
      for (final scene in catalog.scenarios) {
        final variants = scene.variants.values;
        if (variants.isNotEmpty) {
          expect(
            scene.variants.keys,
            unorderedEquals(LearningMode.values),
            reason: scene.id,
          );
          expect(
            variants.map((v) => v.opening).toSet(),
            hasLength(3),
            reason: scene.id,
          );
          expect(
            variants.map((v) => v.objectives.join()).toSet(),
            hasLength(3),
            reason: scene.id,
          );
          expect(scene.forLevel(null)!.learningMode, scene.learningMode);
        }
        for (final item in variants.isEmpty ? [scene] : variants) {
          expect(assets, contains(item.imageAsset), reason: item.practiceRoute);
          expect(
            covers.add(item.imageAsset),
            isTrue,
            reason: item.practiceRoute,
          );
          expect(item.objectives, hasLength(3));
        }
      }
      expect(covers, hasLength(54));
      for (final level in LearningMode.values) {
        final strip = recommendedRoleplays(
          catalog.scenarios,
          level,
          featuredOnly: true,
        );
        expect(strip.every((scene) => scene.learningMode == level), isTrue);
        expect(strip.map((scene) => scene.id).toSet(), hasLength(strip.length));
        expect(strip.take(3).map((s) => s.categoryId).toSet(), hasLength(3));
        for (final category in catalog.categories) {
          final cards = categoryRoleplays(
            catalog.scenarios,
            category.id,
            level,
          );
          expect(
            cards.map((s) => s.id).toSet(),
            hasLength(6),
            reason: category.id,
          );
          expect(cards.every((s) => s.category == category.title), isTrue);
          final matching = cards.takeWhile((s) => s.learningMode == level);
          expect(
            matching.length,
            strip.where((s) => s.categoryId == category.id).length,
          );
        }
      }
    },
  );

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
    'the café card selects levels, updating its cover and practice route',
    (tester) async {
      final catalog = (await tester.runAsync(
        PracticeCatalogRepository().catalog,
      ))!;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const RoleplayCollectionPage.category(categoryId: 'life'),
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
        ProviderScope(
          overrides: [roleplayCollectionProvider.overrideWith((_) => catalog)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LearningModeFilter), findsNothing);
      final artwork = find.byType(RoleplayArtwork).first;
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
      await tester.tap(find.byKey(const ValueKey('start-roleplay-cafe-order')));
      await tester.pumpAndSettle();
      expect(find.text('level: advanced'), findsOneWidget);
    },
  );

  testWidgets(
    'advanced travel opens on a matching scene and switches levels in place',
    (tester) async {
      final catalog = (await tester.runAsync(
        PracticeCatalogRepository().catalog,
      ))!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            roleplayCollectionProvider.overrideWith((_) => catalog),
            learningModeProvider.overrideWith(
              (_) async => LearningMode.advanced,
            ),
          ],
          child: const MaterialApp(
            home: RoleplayCollectionPage.category(categoryId: 'travel'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(
        const ValueKey('/scenario/roleplay/museum-tickets?level=advanced'),
      );
      expect(card, findsOneWidget);
      final theme = catalog.scenarios.firstWhere(
        (s) => s.id == 'museum-tickets',
      );
      for (final level in [
        LearningMode.advanced,
        LearningMode.beginner,
        LearningMode.intermediate,
      ]) {
        final selected = theme.forLevel(level)!;
        await tester.tap(
          find.descendant(
            of: card,
            matching: find.byKey(ValueKey('variant-${level.name}')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(selected.situation), findsOneWidget);
        final image = find.descendant(
          of: card,
          matching: find.byType(RoleplayArtwork),
        );
        expect(
          tester.widget<RoleplayArtwork>(image).asset,
          selected.imageAsset,
        );
      }
      expect(find.byType(LearningModeFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
