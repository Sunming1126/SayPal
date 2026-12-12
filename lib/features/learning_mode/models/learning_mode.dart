enum LearningMode {
  beginner('初级', '适合刚学英语的小学生', '慢慢说，用短句和提示练习开口。'),
  intermediate('中级', '适合初高中生', '练习用完整句子描述、比较和说明原因。'),
  advanced('高级', '适合大学生', '练习讨论、论证和更自然的表达。');

  const LearningMode(this.label, this.audience, this.description);

  final String label;
  final String audience;
  final String description;

  static LearningMode? parse(Object? value) {
    for (final mode in values) {
      if (mode.name == value) return mode;
    }
    return null;
  }
}
