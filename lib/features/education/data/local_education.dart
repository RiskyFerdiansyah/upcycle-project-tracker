import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../domain/classroom.dart';
import '../domain/analytics.dart';
import '../domain/assignment.dart';
import '../domain/learning.dart';

part 'assignment_commands.dart';
part 'learning_commands.dart';
part 'quiz_commands.dart';

typedef Json = Map<String, Object?>;

final class LocalEducation
    with _AssignmentCommands, _LearningCommands, _QuizCommands
    implements EducationRepository {
  LocalEducation(this._monitor, this._scope, this._command);
  final EducationMonitor _monitor;
  final DatabaseAccountScope _scope;
  final TrustedCallable _command;

  @override
  Future<AnalyticsReport> analytics(AnalyticsQuery query) async {
    final memberId = query.memberId;
    final result = await _run(
      memberId == null ? 'classAnalytics' : 'learnerAnalytics',
      {
        'classId': query.id,
        if (memberId != null) ...{'memberId': memberId, 'cursor': query.cursor},
      },
    );
    return AnalyticsReport.parse(result, query);
  }

  @override
  Stream<EducationAccess?> watchAccess() => _monitor
      .educationAccess(_scope.uid)
      .asyncMap((data) => _scope.run(() async => parseAccess(data)))
      .distinct();

  @override
  Future<Json> _run(String operation, Json fields) => _scope.run(
    () => _command.run(uid: _scope.uid, operation: operation, fields: fields),
  );

  @override
  Future<String> create(ClassFields fields, String requestId) async =>
      (await _run('create', {...fields.toMap(), 'requestId': requestId}))['id']
          as String;

  @override
  Future<void> edit(Classroom room, ClassFields fields) =>
      _run('edit', {...room.change, ...fields.toMap()});
  @override
  Future<void> archive(Classroom room) => _run('archive', room.change);
  @override
  Future<void> delete(Classroom room) => _run('delete', room.change);
  @override
  Future<String> redeem(String token) async =>
      (await _run('redeem', {'token': token}))['id'] as String;

  DateTime _date(Object? value) =>
      DateTime.fromMillisecondsSinceEpoch(value as int);
  IssuedToken _issued(Json row) =>
      (token: row['token'] as String, expiresAt: _date(row['expiresAt']));

  @override
  Future<IssuedToken> issueCode(
    String id,
    int days,
    int uses,
    String requestId,
  ) async => _issued(
    await _run('issueCode', {
      'classId': id,
      'days': days,
      'maxUses': uses,
      'requestId': requestId,
    }),
  );
  @override
  Future<IssuedToken> invite(
    String id,
    String recipient,
    String requestId,
  ) async => _issued(
    await _run('invite', {
      'classId': id,
      'recipient': recipient,
      'requestId': requestId,
    }),
  );
  @override
  Future<void> remove(String id, String memberId) =>
      _run('remove', {'classId': id, 'memberId': memberId});
  @override
  Future<void> revoke(String id, Panel panel, String credentialId) =>
      _run('revoke', {'classId': id, 'kind': panel.name, 'id': credentialId});

  @override
  ClassPage<T> _page<T>(Json data, T Function(Json) parse) => (
    next: data['next'] as String?,
    rows: (data['rows'] as List)
        .cast<Json>()
        .map(parse)
        .toList(growable: false),
  );

  @override
  Future<ClassPage<ClassNotice>> notices(ClassRole role, String? after) async {
    final data = await _run('classNotices', {
      'role': role.name,
      'after': after,
    });
    final cursor = data['next'];
    final rows = data['rows'];
    if (rows is! List ||
        rows.length > 12 ||
        rows.any((row) => row is! Json) ||
        (cursor != null &&
            (cursor is! String ||
                !RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(cursor)))) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return _page(data, parseClassNotice);
  }

  @override
  Future<void> readNotice(ClassRole role, String id) =>
      _run('readClassNotice', {'role': role.name, 'id': id});

  @override
  Future<ClassPage<Classroom>> classes(ClassRole role, String? after) async =>
      _page(
        await _run('classes', {'role': role.name, 'after': after}),
        (row) => Classroom.parse(row, role),
      );
  @override
  Future<Classroom> detail(String id, ClassRole role) async {
    final result = Classroom.parse(
      await _run('detail', {'classId': id, 'role': role.name}),
      role,
    );
    if (result.id != id) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return result;
  }

  @override
  Future<ClassPage<ManagementRow>> manage(
    String id,
    Panel panel,
    String? after,
  ) async => _page(
    await _run('manage', {'classId': id, 'kind': panel.name, 'after': after}),
    (row) => (
      id: row['id'] as String,
      name: row['name'] as String?,
      status: row['status'] as String? ?? 'active',
      date: _date(row['joinedAt'] ?? row['createdAt']),
      uses: row['uses'] as int? ?? 0,
      maxUses: row['maxUses'] as int? ?? 0,
      expiresAt: row['expiresAt'] == null ? null : _date(row['expiresAt']),
    ),
  );
}
