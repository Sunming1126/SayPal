import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/ielts_speaking_bank.dart';
import '../models/ielts_speaking_mock.dart';

class IeltsBankSectionTitle extends StatelessWidget {
  const IeltsBankSectionTitle(this.title, {this.action, super.key});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}

class IeltsFeaturedMockCard extends StatelessWidget {
  const IeltsFeaturedMockCard({
    required this.mock,
    required this.onTap,
    super.key,
  });

  final IeltsSpeakingMock mock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    excludeFromSemantics: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              ieltsFeaturedCovers[mock.id] ?? ieltsFeaturedArt,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF102653),
                    const Color(0xFF102653).withValues(alpha: .84),
                    const Color(0xFF102653).withValues(alpha: .12),
                  ],
                  stops: const [0, .49, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 19, 17, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '完整模拟 · Part 1–3',
                  style: TextStyle(
                    color: Color(0xFFE0E9FF),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  ieltsTopicTitles[mock.id] ?? mock.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  mock.title,
                  style: const TextStyle(color: Color(0xFFE0E9FF)),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF4F7FF),
                    foregroundColor: const Color(0xFF1A3670),
                  ),
                  child: const Text('开始练习'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class IeltsPastPapersNotice extends StatelessWidget {
  const IeltsPastPapersNotice({super.key});

  @override
  Widget build(BuildContext context) => const _BankTile(
    icon: Icons.inventory_2_outlined,
    title: '历年真题待收录',
    subtitle: '确认题源与转载授权后上线',
  );
}

class IeltsMockTile extends StatelessWidget {
  const IeltsMockTile({required this.mock, required this.onTap, super.key});

  final IeltsSpeakingMock mock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final localized = ieltsTopicTitles[mock.id];
    return _BankTile(
      icon: switch (mock.id) {
        ieltsFeaturedSetId => Icons.celebration_outlined,
        'set_technology_001' => Icons.devices_outlined,
        'set_learning_skills_001' => Icons.school_outlined,
        _ => Icons.record_voice_over_outlined,
      },
      title: localized ?? mock.title,
      subtitle: localized == null ? mock.cue : mock.title,
      onTap: onTap,
    );
  }
}

class _BankTile extends StatelessWidget {
  const _BankTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 7),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
    color: Colors.white,
    elevation: 0,
    child: ListTile(
      leading: Container(
        width: 39,
        height: 39,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 21, color: AppColors.primaryDark),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}
