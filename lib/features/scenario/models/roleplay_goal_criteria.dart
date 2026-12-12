/// The catalog supplies one group of required expressions per goal.
/// Learners may complete several consecutive goals in one natural utterance.
final class RoleplayGoalCriteria {
  RoleplayGoalCriteria.fromJson(List<dynamic> groups)
    : _groups = [
        for (final group in groups)
          [
            for (final pattern in group as List<dynamic>)
              RegExp(pattern as String, caseSensitive: false),
          ],
      ];

  final List<List<RegExp>> _groups;

  int advance(int completed, String transcript) {
    if (transcript.trim().isEmpty) return completed;
    while (completed < _groups.length &&
        _groups[completed].isNotEmpty &&
        _groups[completed].every((pattern) => pattern.hasMatch(transcript))) {
      completed++;
    }
    return completed;
  }
}
