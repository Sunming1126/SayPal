part 'ielts_speaking_attempt.dart';

enum IeltsSpeakingPart {
  introduction('Part 1', '日常问答'),
  longTurn('Part 2', '题卡陈述'),
  discussion('Part 3', '深入讨论');

  const IeltsSpeakingPart(this.label, this.description);

  final String label;
  final String description;
}

class IeltsSpeakingMock {
  const IeltsSpeakingMock({
    required this.id,
    required this.title,
    required this.part1,
    required this.cue,
    required this.bullets,
    required this.part3,
  });

  factory IeltsSpeakingMock.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) =>
        List<String>.unmodifiable((json[key] as List<dynamic>).cast<String>());
    return IeltsSpeakingMock(
      id: json['id'] as String,
      title: json['title'] as String,
      part1: list('part1'),
      cue: json['cue'] as String,
      bullets: list('bullets'),
      part3: list('part3'),
    );
  }

  final String id;
  final String title;
  final List<String> part1;
  final String cue;
  final List<String> bullets;
  final List<String> part3;

  List<String> questions(IeltsSpeakingPart part) => switch (part) {
    IeltsSpeakingPart.introduction => part1,
    IeltsSpeakingPart.longTurn => [cue],
    IeltsSpeakingPart.discussion => part3,
  };
}
