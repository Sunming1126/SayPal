import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../data/tutoring_catalog.dart';
import '../models/practice_catalog.dart';
import 'roleplay_artwork.dart';

typedef PracticeCardData = ({
  String title,
  String subtitle,
  String artwork,
  String route,
  bool tutoring,
});

PracticeCardData roleplayCard(RoleplayScenario scenario) => (
  title: scenario.title,
  subtitle: scenario.difficulty,
  artwork: scenario.imageAsset,
  route: '/scenario/roleplay/${scenario.id}',
  tutoring: false,
);

PracticeCardData tutoringCard(TutoringTheme theme, TutoringLesson lesson) => (
  title: lesson.title,
  subtitle: lesson.englishTitle,
  artwork: lesson.artwork,
  route: '${theme.route}?lesson=${lesson.id}',
  tutoring: true,
);

const roleplayAccent = Color(0xFF624AB0);
const tutoringAccent = Color(0xFF255CB9);

IconData practiceIcon(bool tutoring) =>
    tutoring ? Icons.menu_book_rounded : Icons.theater_comedy_outlined;

Color practiceAccent(bool tutoring) =>
    tutoring ? tutoringAccent : roleplayAccent;

class PracticeSectionTitle extends StatelessWidget {
  const PracticeSectionTitle(this.title, {this.action, this.style, super.key});
  final String title;
  final Widget? action;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: style ?? Theme.of(context).textTheme.headlineSmall,
        ),
      ),
      ?action,
    ],
  );
}

class PracticeRecommendationStrip extends StatelessWidget {
  const PracticeRecommendationStrip({required this.items, super.key});
  final List<PracticeCardData> items;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 204,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        return SizedBox(
          width: 144,
          child: Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              onTap: () => context.push(item.route),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 120,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: RoleplayArtwork(
                        asset: item.artwork,
                        fallback: AppColors.primarySoft,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(11, 9, 11, 0),
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(11, 3, 11, 0),
                    child: Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
