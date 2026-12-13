import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/free_chat_topics.dart';

class FreeChatTopicCard extends StatelessWidget {
  const FreeChatTopicCard({
    required this.topic,
    required this.index,
    required this.onTap,
    super.key,
  });

  final FreeChatTopic topic;
  final int index;
  final VoidCallback onTap;

  static const _artwork = {
    'Apples or bananas?': 'fruit',
    'Milk or water?': 'drinks',
    'Do you like eggs?': 'breakfast',
    'What snack would you bring?': 'picnic',
  };
  static const _colors = [
    (Color(0xFFDFECFA), Color(0xFF567DAA)),
    (Color(0xFFF8EED7), Color(0xFF97713C)),
    (Color(0xFFF8E5DC), Color(0xFFA1614B)),
    (Color(0xFFE3EEDC), Color(0xFF5A785C)),
  ];

  @override
  Widget build(BuildContext context) {
    final (tint, ink) = _colors[index % _colors.length];
    final artwork = _artwork[topic.question];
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
                  child: artwork == null
                      ? _TopicGlyph(icon: topic.icon, color: ink)
                      : Image.asset(
                          'assets/images/topics/$artwork.webp',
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

class _TopicGlyph extends StatelessWidget {
  const _TopicGlyph({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomRight,
    child: AspectRatio(
      aspectRatio: 1.18,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              Colors.white.withValues(alpha: .68),
              Colors.white.withValues(alpha: 0),
            ],
          ),
        ),
        child: Center(
          child: Icon(icon, color: color.withValues(alpha: .82), size: 32),
        ),
      ),
    ),
  );
}
