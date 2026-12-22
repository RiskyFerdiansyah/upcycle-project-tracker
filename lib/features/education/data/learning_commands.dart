part of 'local_education.dart';

Json _scopeOf(LearningScope room) => {
  'classId': room.id,
  'role': room.role.name,
};
Json _itemOf(LearningScope room, ItemKey key) => {
  ..._scopeOf(room),
  'id': key.id,
  'revision': key.revision,
};
Mark _mark(Json row) =>
    (status: row['mark'] as String?, revision: row['recordRevision'] as int);
mixin _LearningCommands implements LearningRepository {
  @override
  Future<void> confirmView(Classroom room, String requestId) async {
    final scope = (id: room.id, role: room.role);
    final d = await _run('viewClass', {
      ..._scopeOf(scope),
      'revision': room.revision,
      'requestId': requestId,
    });
    await _confirm(scope, requestId, d['challenge'] as String, room.id);
  }

  @override
  Future<PersonalProgress> personalProgress(LearningScope room) async {
    final d = await _run('personalProgress', _scopeOf(room));
    final counts = d['counts'] as Json;
    return (
      since: d['since'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(d['since'] as int),
      counts: {
        for (final signal in LearningSignal.values)
          signal:
              (signal == LearningSignal.login
                      ? d['login']
                      : counts[signal.wire])
                  as int?,
      },
    );
  }

  Future<Json> _run(String op, Json fields);
  ClassPage<T> _page<T>(Json data, T Function(Json) parse);
  @override
  Future<ClassPage<LearningItem>> activities(
    LearningScope room,
    ActivityKind kind,
    String? after,
  ) async => _page(
    await _run('learningList', {
      ..._scopeOf(room),
      'kind': kind.name,
      'after': after,
    }),
    (d) => LearningItem(
      (id: d['id'] as String, revision: d['revision'] as int),
      d['title'] as String,
      d['status'] as String,
      description: d['description'] as String?,
      bytes: d['bytes'] as int?,
      author: d['name'] as String?,
      opened: d['opened'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(d['opened'] as int),
      closed: d['closed'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(d['closed'] as int),
      mark: d.containsKey('mark') ? _mark(d) : null,
    ),
  );
  @override
  Future<void> saveSheet(
    LearningScope room,
    Sheet sheet,
    String requestId,
    ItemKey? edit,
  ) => _run(edit == null ? 'addResource' : 'editResource', {
    if (edit == null) ...{
      ..._scopeOf(room),
      'requestId': requestId,
    } else
      ..._itemOf(room, edit),
    'title': sheet.title,
    'description': sheet.description,
    'content': sheet.content,
  });
  Future<void> _confirm(
    LearningScope room,
    String request,
    String challenge,
    String content,
  ) => _run('confirmObservation', {
    ..._scopeOf(room),
    'requestId': request,
    'proof': sha256.convert(utf8.encode('$challenge\n$content')).toString(),
  });
  @override
  Future<String> resourceText(
    LearningScope room,
    ItemKey key, {
    String? transfer,
  }) async {
    final d = await _run(
      transfer == null ? 'readResource' : 'downloadResource',
      {..._itemOf(room, key), 'requestId': ?transfer},
    );
    final content = d['content'] as String;
    if (transfer != null) {
      await _confirm(room, transfer, d['challenge'] as String, content);
    }
    return content;
  }

  @override
  Future<void> changeActivity(
    LearningScope room,
    ItemKey key,
    ActivityChange action, {
    String? replyId,
  }) => _run(action.name, {..._itemOf(room, key), 'replyId': ?replyId});
  @override
  Future<void> openSession(
    LearningScope room,
    String title,
    String requestId,
  ) => _run('openAttendance', {
    ..._scopeOf(room),
    'requestId': requestId,
    'title': title,
  });
  @override
  Future<ClassPage<RosterRow>> attendanceRoster(
    LearningScope room,
    String id,
    String? after,
  ) async => _page(
    await _run('attendanceRoster', {
      ..._scopeOf(room),
      'id': id,
      'after': after,
    }),
    (d) => (id: d['id'] as String, name: d['name'] as String, mark: _mark(d)),
  );
  @override
  Future<void> recordMark(
    LearningScope room,
    ItemKey key,
    RosterRow student,
    String mark,
  ) => _run('markAttendance', {
    ..._itemOf(room, key),
    'memberId': student.id,
    'recordRevision': student.mark.revision,
    'mark': mark,
  });
  @override
  Future<void> postMessage(
    LearningScope room,
    String title,
    String body,
    String requestId,
    ItemKey? thread,
  ) => _run(thread == null ? 'addThread' : 'addReply', {
    if (thread == null) ...{
      ..._scopeOf(room),
      'title': title,
    } else
      ..._itemOf(room, thread),
    'requestId': requestId,
    'body': body,
  });
  @override
  Future<Topic> thread(LearningScope room, String id, String? after) async {
    final d = await _run('threadDetail', {
      ..._scopeOf(room),
      'id': id,
      'after': after,
    });
    return (
      key: (id: id, revision: d['revision'] as int),
      title: d['title'] as String,
      name: d['name'] as String,
      body: d['body'] as String,
      status: d['status'] as String,
      mine: d['mine'] as bool,
      replies: _page(
        d,
        (r) => (
          id: r['id'] as String,
          name: r['name'] as String?,
          body: r['body'] as String,
          mine: r['mine'] as bool,
        ),
      ),
    );
  }
}
