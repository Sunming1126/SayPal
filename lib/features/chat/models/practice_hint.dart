/// Keep a legacy free-form hint readable. Only an isolated English line may
/// be spoken, saved or inserted into a learner's answer.
class PracticeHint {
  const PracticeHint({required this.guidance, required this.english});

  final String guidance;
  final String english;

  factory PracticeHint.parse(String raw) {
    final text = raw.trim();
    final lines = text.split(RegExp(r'[\n\r]+|(?<=[。！？])\s*'));
    final last = lines.last
        .trim()
        .replaceFirst(
          RegExp(
            r'^(?:英文(?:示例|表达|开头)?|示例|English)\s*[:：]\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp("^['\"“‘]|['\"”’]\$"), '')
        .trim();
    final usable =
        RegExp(r'[a-zA-Z]{2,}').hasMatch(last) &&
        !RegExp(r'[\u3400-\u9fff]').hasMatch(last) &&
        last.length <= 500;
    if (!usable) return PracticeHint(guidance: text, english: '');
    return PracticeHint(
      guidance: lines.take(lines.length - 1).join('\n').trim(),
      english: last,
    );
  }
}
