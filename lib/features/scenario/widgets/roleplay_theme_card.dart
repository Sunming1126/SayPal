import 'package:flutter/material.dart';

class RoleplayThemeCard extends StatelessWidget {
  const RoleplayThemeCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.artwork,
    required this.onTap,
    this.maxWidth = 318,
    this.foreground,
    this.textBackdrop,
    super.key,
  });

  final String title;
  final String subtitle;
  final Color color;
  final double maxWidth;
  final Color? foreground;
  final Color? textBackdrop;
  final Widget artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 40).clamp(0.0, maxWidth);
    final backdrop = textBackdrop ?? color;
    final titleSize = width < 270 && title.characters.length > 4 ? 19.0 : 22.0;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(25),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Stack(
            fit: StackFit.expand,
            children: [
              artwork,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      backdrop,
                      backdrop.withValues(alpha: 0),
                    ],
                    stops: const [0.33, 0.74],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(22, 22, width * 0.48, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontSize: titleSize,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground ?? const Color(0xFF42516A),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
