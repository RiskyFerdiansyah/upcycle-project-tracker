import '../../../core/database/database_types.dart';

typedef AnalyticsQuery = ({String id, String? memberId, String? cursor});
typedef _Json = Map<String, Object?>;
const signals = <String, String>{
  'class_view': 'Class opens',
  'attendance_recorded': 'Attendance records',
  'resource_download': 'Resource transfers',
  'assignment_submitted': 'Submission versions',
  'forum_created': 'Discussion threads',
  'quiz_completed': 'Quiz completions',
  'quiz_attempted': 'Quiz starts',
};
const candidateVersion = 'moodle.app2.ann-initial.v1';

Never _bad() => throw const DatabaseFailure(DatabaseIssue.malformedRecord);
_Json _fields(Object? v, String keys) {
  final expected = keys.split(' ');
  if (v is! _Json ||
      v.length != expected.length ||
      !expected.every(v.containsKey)) {
    _bad();
  }
  return v;
}

String _name(Object? s) =>
    s is String && s.trim().isNotEmpty && s.length <= 256 ? s : _bad();
String _id(Object? s) =>
    s is String && RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(s) ? s : _bad();
DateTime _date(Object? value) {
  if (value case [int seconds, int nano]
      when seconds >= 0 &&
          seconds <= 253402300799 &&
          nano >= 0 &&
          nano < 1000000000) {
    return DateTime.fromMicrosecondsSinceEpoch(
      seconds * 1000000 + nano ~/ 1000,
      isUtc: true,
    );
  }
  _bad();
}

enum Availability {
  insufficient(
    'Insufficient data',
    'Some activity could not be observed for this period.',
  ),
  incompatible(
    'Incompatible data',
    'Class counts cannot be used as Moodle course averages.',
  ),
  integrity('Incompatible data', 'Some records failed source checks.'),
  error(
    'Service unavailable',
    'The compatibility check failed. Refresh to try again.',
  );

  const Availability(this.title, this.detail);
  final String title, detail;
  static Availability parse(Map<String, Object?> value, {bool live = false}) =>
      switch ((value['status'], value['reasonCode'])) {
        ('insufficient_data', 'coverage_gap') => insufficient,
        ('incompatible_data', 'native_units') => incompatible,
        ('incompatible_data', 'source_integrity') => integrity,
        ('service_error', 'unavailable') when live => error,
        _ => _bad(),
      };
}

class LearnerActivity {
  const LearnerActivity(
    this.id,
    this.name,
    this.start,
    this.counts,
    this.coverage,
  );
  final String id, name;
  final DateTime start;
  final Map<String, int?> counts;
  final Map<String, String> coverage;
  int get covered => counts.values.whereType<int>().length;
  int get recorded => counts.values.whereType<int>().fold(0, (a, b) => a + b);
  bool get complete => covered == signals.length;
  Availability get availability => complete
      ? Availability.incompatible
      : coverage.values.any(
          const {
            'invalid_source',
            'conflicting_replay',
            'outside_enrollment',
          }.contains,
        )
      ? Availability.integrity
      : Availability.insufficient;

  factory LearnerActivity.parse(Object? input, DateTime end) {
    final row = _fields(input, 'memberId name start counts coverage');
    final start = _date(row['start']);
    final keys = signals.keys.join(' ');
    final counts = _fields(row['counts'], keys);
    final reasons = _fields(row['coverage'], keys);
    if (start.isAfter(end)) _bad();
    const whole = {
      'invalid_source',
      'outside_enrollment',
      'conflicting_replay',
      'uncovered_window',
      'overflow',
    };
    for (final k in signals.keys) {
      final n = counts[k], reason = reasons[k];
      if (reason == 'covered') {
        if (n is! int || n < 0 || n > 200) _bad();
      } else if (n != null ||
          !(whole.contains(reason) ||
              reason == 'late_commit' ||
              reason == 'missing_signal')) {
        _bad();
      }
    }
    if (reasons.values.any(whole.contains) &&
        reasons.values.toSet().length != 1) {
      _bad();
    }
    final result = LearnerActivity(
      _id(row['memberId']),
      _name(row['name']),
      start,
      Map.unmodifiable(counts.cast<String, int?>()),
      Map.unmodifiable(reasons.cast<String, String>()),
    );
    if (result.recorded > 200) _bad();
    return result;
  }
}

typedef SavedCheck = ({
  DateTime start,
  DateTime end,
  DateTime created,
  Availability outcome,
});

class AnalyticsReport {
  const AnalyticsReport(
    this.name,
    this.end,
    this.size,
    this.learners, {
    this.current,
    this.checks = const [],
    this.next,
  });
  final String name;
  final DateTime end;
  final int size;
  final List<LearnerActivity> learners;
  final Availability? current;
  final List<SavedCheck> checks;
  final String? next;
  int get complete => learners.where((r) => r.complete).length;
  int? total(String key) => learners
      .map((r) => r.counts[key])
      .whereType<int>()
      .fold<int?>(null, (sum, n) => (sum ?? 0) + n);
  int covered(String key) =>
      learners.where((r) => r.counts[key] != null).length;

  factory AnalyticsReport.parse(
    Map<String, Object?> input,
    AnalyticsQuery query,
  ) {
    final single = query.memberId != null;
    final fields = single
        ? 'learner modelVersion current checks next'
        : 'size rows';
    _fields(input, 'classId name cutoff featureSchemaVersion $fields');
    if (_id(input['classId']) != query.id ||
        input['featureSchemaVersion'] != 'upcycle.descriptive.v1') {
      _bad();
    }
    final name = _name(input['name']), end = _date(input['cutoff']);
    if (!single) {
      final size = input['size'], rows = input['rows'];
      if (size is! int || size < 0) _bad();
      if (size > 200 && rows == null) {
        return AnalyticsReport(name, end, size, const []);
      }
      if (size > 200 || rows is! List || rows.length != size) _bad();
      final learners = [for (final r in rows) LearnerActivity.parse(r, end)];
      if (learners.map((r) => r.id).toSet().length != size) _bad();
      return AnalyticsReport(name, end, size, learners);
    }
    final learner = LearnerActivity.parse(input['learner'], end);
    final current = Availability.parse(
      _fields(input['current'], 'status reasonCode'),
      live: true,
    );
    final checks = input['checks'], next = input['next'];
    if (input['modelVersion'] != candidateVersion ||
        learner.id != query.memberId ||
        (current != Availability.error && current != learner.availability) ||
        checks is! List ||
        checks.length > 12 ||
        (next != null &&
            (next is! String ||
                !RegExp(r'^[a-f0-9]{64}$').hasMatch(next) ||
                checks.length != 12))) {
      _bad();
    }
    final parsed = <SavedCheck>[];
    for (final entry in checks) {
      final c = _fields(
        entry,
        'start end createdAt status reasonCode modelVersion',
      );
      final from = _date(c['start']),
          to = _date(c['end']),
          at = _date(c['createdAt']);
      if (c['modelVersion'] != candidateVersion ||
          from != learner.start ||
          to.isBefore(from) ||
          at.isBefore(to) ||
          (parsed.isNotEmpty && to.isAfter(parsed.last.end))) {
        _bad();
      }
      parsed.add((
        start: from,
        end: to,
        created: at,
        outcome: Availability.parse(c),
      ));
    }
    return AnalyticsReport(
      name,
      end,
      1,
      [learner],
      current: current,
      checks: parsed,
      next: next as String?,
    );
  }
}
