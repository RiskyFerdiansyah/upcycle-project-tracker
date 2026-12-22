part of 'local_education.dart';

Json _key(AssignmentKey key) => {
  'classId': key.classId,
  'assignmentId': key.assignmentId,
  'role': key.role.name,
};
ProjectChoice _project(Json d) => (
  id: d['id'] as String,
  title: d['title'] as String,
  origin: d['origin'] as String,
  progress: d['progress'] as String,
  revision: d['revision'] as int,
);
Receipt _receipt(Json row) => (
  version: row['version'] as int,
  projectRevision: row['projectRevision'] as int,
  submittedAt: DateTime.fromMillisecondsSinceEpoch(
    row['submittedAt'] as int,
    isUtc: true,
  ),
);
Evidence _evidence(Json row) {
  final d = row['evidence'] as Json;
  final source = d['source'] as Json?;
  return (
    title: d['title'] as String,
    description: d['description'] as String,
    origin: d['origin'] as String,
    progress: d['progress'] as String,
    attribution: source == null
        ? null
        : '${source['title']} by ${source['creatorName']} · Version ${source['version']}',
    materials: [
      for (final m in (d['materials'] as List).cast<Json>())
        '${m['quantity']} ${m['unit']} · ${m['name']}',
    ],
    tools: (d['tools'] as List).cast<String>(),
    steps: [
      for (final s in (d['steps'] as List).cast<Json>())
        "${s['title']} · ${s['isRequired'] == true ? 'Required' : 'Optional'} · ${s['isChecked'] == true ? 'Done' : 'Unchecked'}\n${s['instruction']}",
    ],
  );
}

Json _attempt(Assignment a) => {
  ...a.change,
  'role': a.key.role.name,
  'projectRevision': a.work!.revision,
  'expectedVersion': a.latestVersion,
};
mixin _AssignmentCommands implements AssignmentRepository {
  @override
  Future<Preview> previewSubmission(Assignment a) async {
    final d = await _run('previewSubmission', _attempt(a));
    if (d['version'] != a.latestVersion + 1 ||
        d['projectRevision'] != a.work!.revision) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return (
      version: d['version'] as int,
      projectRevision: d['projectRevision'] as int,
      digest: d['digest'] as String,
      evidence: _evidence(d),
    );
  }

  @override
  Future<Receipt> submit(Assignment a, String digest) async =>
      _receipt(await _run('submit', {..._attempt(a), 'digest': digest}));
  @override
  Future<ClassPage<SubmissionRow>> submissions(
    AssignmentKey key,
    String? after,
  ) async => _page(
    await _run('submissions', {..._key(key), 'after': after}),
    (row) => (
      id: row['id'] as String,
      name: row['name'] as String,
      version: row['latestVersion'] as int,
      status: row['status'] as String,
    ),
  );
  @override
  Future<HistoryPage> history(
    AssignmentKey key,
    String? target,
    int? before,
  ) async {
    final d = await _run('history', {
      ..._key(key),
      'target': target,
      'before': before,
    });
    return (
      rows: (d['rows'] as List).cast<Json>().map(_receipt).toList(),
      next: d['next'] as int?,
    );
  }

  @override
  Future<Snapshot> snapshot(
    AssignmentKey key,
    String? target,
    int version,
  ) async {
    final d = await _run('snapshot', {
      ..._key(key),
      'target': target,
      'version': version,
    });
    if (d['version'] != version) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    final review = d['review'] as Json;
    final permission = review['permission'] as Json;
    final result = review['assessment'] as Json?;
    RubricScore score(Json r) =>
        (points: r['points'] as int, maximum: r['maximum'] as int);
    return (
      receipt: _receipt(d),
      evidence: _evidence(d),
      canAssess: review['canAssess'] == true,
      permission: (
        eligible: permission['eligible'] == true,
        approved: permission['approved'] == true,
        consented: permission['consented'] == true,
        revision: permission['revision'] as int,
      ),
      assessment: result == null
          ? null
          : (
              releasedAt: DateTime.fromMillisecondsSinceEpoch(
                result['releasedAt'] as int,
                isUtc: true,
              ),
              feedback: result['feedback'] as String,
              scores: (result['scores'] as List)
                  .cast<Json>()
                  .map(score)
                  .toList(),
              grade: result['grade'] == null
                  ? null
                  : score(result['grade'] as Json),
            ),
    );
  }

  @override
  Future<void> release(
    Assignment a,
    String target,
    Receipt receipt,
    String feedback,
    List<RubricScore>? scores,
  ) => _run(scores == null ? 'requestRevision' : 'assess', {
    ...a.change,
    'role': a.key.role.name,
    'target': target,
    'version': receipt.version,
    'projectRevision': receipt.projectRevision,
    'feedback': feedback,
    if (scores != null)
      'scores': [
        for (final s in scores) {'points': s.points, 'maximum': s.maximum},
      ],
  });

  Future<Json> _run(String op, Json fields);
  ClassPage<T> _page<T>(Json data, T Function(Json) parse);
  @override
  Future<AssignmentPage> assignments(
    String id,
    ClassRole role,
    String? after,
  ) async {
    final d = await _run('assignments', {
      'classId': id,
      'role': role.name,
      'after': after,
    });
    final page = _page(d, AssignmentSummary.parse);
    if (role == ClassRole.student &&
        page.rows.any((s) => s.status == AssignmentStatus.draft)) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return (
      name: d['name'] as String,
      archived: d['archived'] as bool,
      rows: page.rows,
      next: page.next,
    );
  }

  @override
  Future<Assignment> assignment(AssignmentKey key) async {
    final d = await _run('assignment', _key(key));
    final s = AssignmentSummary.parse(d);
    if (s.id != key.assignmentId ||
        (key.role == ClassRole.student && s.status == AssignmentStatus.draft) ||
        (key.role == ClassRole.educator && d.containsKey('work'))) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return Assignment(
      key: key,
      summary: s,
      className: d['className'] as String,
      archived: d['archived'] as bool,
      open: d['open'] as bool,
      brief: AssignmentBrief(
        title: s.title,
        type: s.type,
        deadline: s.deadline,
        instructions: d['instructions'] as String,
        objectives: (d['objectives'] as List).cast<String>(),
        rubric: (d['rubric'] as List).cast<String>(),
        requirements: d['requirements'] as String,
      ),
      work: d['work'] == null ? null : _project(d['work'] as Json),
      latestVersion: d['latestVersion'] as int? ?? 0,
      submissionStatus: d['submissionStatus'] as String?,
    );
  }

  @override
  Future<String> saveAssignment(
    String classId,
    AssignmentBrief brief,
    String requestId,
    Assignment? previous,
  ) async {
    if (previous != null) {
      await _run('editAssignment', {
        ...previous.change,
        'brief': brief.toMap(),
      });
      return previous.summary.id;
    }
    return (await _run('createAssignment', {
          'classId': classId,
          'requestId': requestId,
          'brief': brief.toMap(),
        }))['id']
        as String;
  }

  @override
  Future<void> publishAssignment(Assignment item) =>
      _run('publishAssignment', item.change);
  @override
  Future<void> closeAssignment(Assignment item) =>
      _run('closeAssignment', item.change);
  @override
  Future<ClassPage<ProjectChoice>> candidates(
    AssignmentKey key,
    String? after,
  ) async => _page(
    await _run('candidates', {..._key(key), 'cursor': after}),
    _project,
  );
  @override
  Future<void> linkProject(Assignment item, ProjectChoice project) =>
      _run('linkProject', {
        ...item.change,
        'role': 'student',
        'projectId': project.id,
        'projectRevision': project.revision,
      });
  @override
  Future<ProjectLink> projectState(String projectId) async {
    final state = await _run('projectState', {'projectId': projectId});
    final p = state['permission'] as Json?;
    return (
      linked: state['linked'] as bool,
      permission: p == null
          ? null
          : (
              version: p['version'] as int,
              projectRevision: p['projectRevision'] as int,
              decisionRevision: p['decisionRevision'] as int,
            ),
    );
  }

  @override
  Future<void> decide(
    Assignment a,
    String? target,
    Snapshot saved,
    PublicationDecision action,
  ) => _run(action.name, {
    ...a.change,
    'role': a.key.role.name,
    'target': target,
    'version': saved.receipt.version,
    'projectRevision': saved.receipt.projectRevision,
    'decisionRevision': saved.permission.revision,
  });

  @override
  Future<void> withdrawProjectConsent(
    String projectId,
    ProjectPermission permission,
  ) => _run('withdrawProjectConsent', {
    'projectId': projectId,
    'version': permission.version,
    'decisionRevision': permission.decisionRevision,
  });
}
