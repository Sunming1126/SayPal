import 'ielts_speaking_mock.dart';

class IeltsPracticeReport {
  IeltsPracticeReport({
    required this.scope,
    required this.createdAt,
    required this.count,
    required this.feedback,
  });

  final String scope;
  final DateTime createdAt;
  final int count;
  final String feedback;

  Map<String, dynamic> toJson() => {
    'scope': scope,
    'date': createdAt.toIso8601String(),
    'count': count,
    'feedback': feedback,
  };

  static IeltsPracticeReport? decode(dynamic row) {
    if (row is! Map ||
        row['scope'] is! String ||
        row['count'] is! int ||
        row['feedback'] is! String) {
      return null;
    }
    final date = DateTime.tryParse('${row['date']}');
    if (date == null) return null;
    return IeltsPracticeReport(
      scope: row['scope'],
      createdAt: date,
      count: row['count'],
      feedback: row['feedback'],
    );
  }
}

class IeltsPracticeProgress {
  IeltsPracticeProgress(this.attempt);

  static const maxReports = 10;
  final IeltsSpeakingAttempt attempt;
  final reports = <IeltsPracticeReport>[];
  final _active = <String, String>{};
  DateTime? updatedAt;
  bool get hasDraft => attempt.hasDraft;

  String get feedback {
    if (attempt.finished) {
      final date = _active[attempt.scope];
      for (final report in reports) {
        if (report.scope == attempt.scope &&
            report.createdAt.toIso8601String() == date) {
          return report.feedback;
        }
      }
    }
    return '';
  }

  void addReport(String feedback) {
    final entry = IeltsPracticeReport(
      scope: attempt.scope,
      createdAt: DateTime.now(),
      count: attempt.reportAnswers.length,
      feedback: feedback,
    );
    reports.insert(0, entry);
    _active[entry.scope] = entry.createdAt.toIso8601String();
    if (reports.length > maxReports) reports.removeLast();
  }

  void restart() {
    if (attempt.singlePart) {
      _active.remove(attempt.scope);
      _active.remove('整套模拟');
    } else {
      _active.clear();
    }
    attempt.restart();
  }

  Map<String, dynamic> toJson() => {
    'attempt': attempt.toJson(),
    'updatedAt': updatedAt?.toIso8601String(),
    'reports': [for (final entry in reports) entry.toJson()],
    'active': Map.of(_active),
  };

  factory IeltsPracticeProgress.restore(IeltsSpeakingMock mock, Map? data) {
    final current = data?['attempt'];
    final progress = IeltsPracticeProgress(
      current is Map
          ? IeltsSpeakingAttempt.restore(mock, current)
          : IeltsSpeakingAttempt(mock),
    );
    progress.updatedAt = DateTime.tryParse('${data?['updatedAt']}');
    final reports = data?['reports'];
    if (reports is List) {
      progress.reports.addAll(
        reports
            .map(IeltsPracticeReport.decode)
            .whereType<IeltsPracticeReport>()
            .take(maxReports),
      );
    }
    final active = data?['active'];
    if (active is Map) {
      for (final report in progress.reports) {
        final date = report.createdAt.toIso8601String();
        if (active[report.scope] == date) progress._active[report.scope] = date;
      }
    }
    return progress;
  }
}
