import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../learning_mode/models/learning_mode.dart';
import '../data/free_chat_topics.dart';

class FreeChatTopicCard extends StatelessWidget {
  const FreeChatTopicCard({
    required this.topic,
    required this.mode,
    required this.index,
    required this.onTap,
    super.key,
  });

  final FreeChatTopic topic;
  final LearningMode mode;
  final int index;
  final VoidCallback onTap;

  static const _beginnerColors = [
    (Color(0xFFDFECFA), Color(0xFF567DAA)),
    (Color(0xFFF8EED7), Color(0xFF97713C)),
    (Color(0xFFF8E5DC), Color(0xFFA1614B)),
    (Color(0xFFE3EEDC), Color(0xFF5A785C)),
  ];
  static const _intermediateColors = [
    (Color(0xFFE6EAF0), Color(0xFF53657B)),
    (Color(0xFFF2E7D6), Color(0xFF8C6D45)),
    (Color(0xFFE5EBE2), Color(0xFF63745D)),
    (Color(0xFFF2E3DD), Color(0xFF98675B)),
  ];
  static const _advancedColors = [
    (Color(0xFFDBE4EE), Color(0xFF40566E)),
    (Color(0xFFE8E6DB), Color(0xFF62644A)),
    (Color(0xFFEDE0D7), Color(0xFF775A47)),
    (Color(0xFFE5E0EB), Color(0xFF665575)),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = switch (mode) {
      LearningMode.beginner => _beginnerColors,
      LearningMode.intermediate => _intermediateColors,
      LearningMode.advanced => _advancedColors,
    };
    final (tint, ink) = colors[index % colors.length];
    return Material(
      color: tint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: ink.withValues(alpha: .14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              Positioned.fill(
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color.lerp(tint, Colors.white, .33)!, tint],
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                end: 10,
                bottom: 8,
                width: constraints.maxWidth * .52,
                height: constraints.maxHeight * .55,
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/images/topics/${topic.artwork}.webp',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomRight,
                    cacheWidth: 300,
                  ),
                ),
              ),
              PositionedDirectional(
                start: 12,
                end: 12,
                top: 12,
                child: Text(
                  topic.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    height: 1.24,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
