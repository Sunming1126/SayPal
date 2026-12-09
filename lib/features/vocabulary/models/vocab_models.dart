/// 生词本中的词条。
class VocabWord {
  const VocabWord({
    required this.word,
    required this.meaningZh,
    this.senses = const <WordSense>[],
    this.phonetic,
    this.exampleEn,
    this.exampleZh,
    required this.addedAt,
    this.source,
  });

  final String word;
  final String meaningZh;
  final List<WordSense> senses;
  final String? phonetic;
  final String? exampleEn;
  final String? exampleZh;
  final DateTime addedAt;

  /// 来源（如"聊一聊"/"学一学"/"角色扮演"）。
  final String? source;

  List<WordSense> get definitions =>
      senses.isEmpty ? [WordSense(null, meaningZh)] : senses;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'word': word,
    'meaningZh': meaningZh,
    if (senses.isNotEmpty)
      'senses': senses.map((sense) => sense.toJson()).toList(),
    if (phonetic != null) 'phonetic': phonetic,
    if (exampleEn != null) 'exampleEn': exampleEn,
    if (exampleZh != null) 'exampleZh': exampleZh,
    'addedAt': addedAt.millisecondsSinceEpoch,
    if (source != null) 'source': source,
  };

  static VocabWord fromJson(Map<String, dynamic> json) => VocabWord(
    word: json['word'] as String,
    meaningZh: json['meaningZh'] as String,
    senses:
        (json['senses'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>()
            .map(WordSense.fromJson)
            .toList(growable: false) ??
        const <WordSense>[],
    phonetic: json['phonetic'] as String?,
    exampleEn: json['exampleEn'] as String?,
    exampleZh: json['exampleZh'] as String?,
    addedAt: DateTime.fromMillisecondsSinceEpoch(json['addedAt'] as int),
    source: json['source'] as String?,
  );
}

class WordLookupResult {
  const WordLookupResult({
    required this.word,
    required this.meaningZh,
    this.phonetic,
    this.exampleEn,
    this.exampleZh,
    this.senses = const <WordSense>[],
  });

  final String word;
  final String meaningZh;
  final String? phonetic;
  final String? exampleEn;
  final String? exampleZh;
  final List<WordSense> senses;
}

class WordSense {
  const WordSense(this.partOfSpeech, this.meaningZh);

  final String? partOfSpeech;
  final String meaningZh;

  Map<String, dynamic> toJson() => {
    'partOfSpeech': partOfSpeech,
    'meaningZh': meaningZh,
  };

  factory WordSense.fromJson(Map<String, dynamic> json) =>
      WordSense(json['partOfSpeech'] as String?, json['meaningZh'] as String);
}
