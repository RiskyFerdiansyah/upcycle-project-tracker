import '../../../core/database/database_types.dart';
import '../../workspace/domain/workspace_access.dart';
import 'assignment.dart';
import 'analytics.dart';
import 'learning.dart';

enum ClassRole {
  student,
  educator;

  EducationContext get context =>
      this == student ? EducationContext.learning : EducationContext.teaching;
}

enum Panel { roster, code, invitation }

typedef EducationAccess = ({
  bool educator,
  int learningCount,
  int sequence,
  String recipient,
});
typedef ClassPage<T> = ({List<T> rows, String? next});
typedef IssuedToken = ({String token, DateTime expiresAt});
typedef ManagementRow = ({
  String id,
  String? name,
  String status,
  DateTime date,
  int uses,
  int maxUses,
  DateTime? expiresAt,
});

EducationAccess? parseAccess(Map<String, Object?>? fields) {
  if (fields
      case {
        'scope': 'synthetic-education',
        'active': true,
        'schemaVersion': 1,
        'educator': bool educator,
        'learningCount': int count,
        'sequence': int sequence,
        'recipient': String recipient,
      }
      when count >= 0 &&
          sequence >= 0 &&
          RegExp(r'^[a-f0-9]{16}$').hasMatch(recipient)) {
    return (
      educator: educator,
      learningCount: count,
      sequence: sequence,
      recipient: recipient,
    );
  }
  return null;
}

class ClassFields {
  const ClassFields(
    this.name,
    this.description,
    this.institution,
    this.academicPeriod,
    this.coverPath,
  );
  final String name, description, institution, academicPeriod, coverPath;
  static const covers = {
    'garden': 'Garden',
    'tote': 'Denim',
    'organiser': 'Desk',
  };
  Map<String, Object?> toMap() => {
    'name': name,
    'description': description,
    'institution': institution,
    'academicPeriod': academicPeriod,
    'coverPath': coverPath,
  };
}

class Classroom {
  const Classroom(
    this.id,
    this.role,
    this.fields,
    this.revision,
    this.archived,
    this.studentCount,
    this.canDelete,
  );
  final String id;
  final ClassRole role;
  final ClassFields fields;
  final int revision;
  final bool archived;
  final int? studentCount;
  final bool canDelete;
  bool get manages => role == ClassRole.educator && !archived;
  Map<String, Object?> get change => {'classId': id, 'revision': revision};

  factory Classroom.parse(Map<String, Object?> data, ClassRole expected) {
    if (data
        case {
          'id': String id,
          'role': String role,
          'revision': int rev,
          'status': String status,
          'name': String name,
          'description': String description,
          'institution': String school,
          'academicPeriod': String term,
          'coverPath': String cover,
        }
        when role == expected.name &&
            RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(id) &&
            rev >= 1 &&
            ['active', 'archived'].contains(status) &&
            ClassFields.covers.containsKey(cover) &&
            [
              name,
              description,
              school,
              term,
            ].every((s) => s.trim().isNotEmpty) &&
            (expected == ClassRole.educator
                ? data['studentCount'] is int && data['canDelete'] is bool
                : !data.containsKey('studentCount') &&
                      !data.containsKey('canDelete'))) {
      return Classroom(
        id,
        expected,
        ClassFields(name, description, school, term, cover),
        rev,
        status == 'archived',
        data['studentCount'] as int?,
        data['canDelete'] == true,
      );
    }
    throw const DatabaseFailure(DatabaseIssue.malformedRecord);
  }
}

typedef ClassNotice = ({
  String id,
  String classId,
  String assignmentId,
  DateTime createdAt,
  bool read,
});

ClassNotice parseClassNotice(Map<String, Object?> row) {
  if (row
      case {
        'id': String id,
        'classId': String classId,
        'assignmentId': String aid,
        'createdAt': int time,
        'read': bool read,
      }
      when row.length == 5 &&
          time > 0 &&
          time < 253402300800000 &&
          [id, classId, aid].every(RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch)) {
    return (
      id: id,
      classId: classId,
      assignmentId: aid,
      read: read,
      createdAt: DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
    );
  }
  throw const DatabaseFailure(DatabaseIssue.malformedRecord);
}

abstract interface class EducationRepository
    implements AssignmentRepository, LearningRepository {
  Future<ClassPage<ClassNotice>> notices(ClassRole role, String? after);
  Future<void> readNotice(ClassRole role, String id);
  Stream<EducationAccess?> watchAccess();
  Future<AnalyticsReport> analytics(AnalyticsQuery query);
  Future<String> create(ClassFields fields, String requestId);
  Future<void> edit(Classroom room, ClassFields fields);
  Future<void> archive(Classroom room);
  Future<void> delete(Classroom room);
  Future<String> redeem(String token);
  Future<IssuedToken> issueCode(
    String id,
    int days,
    int uses,
    String requestId,
  );
  Future<IssuedToken> invite(String id, String recipient, String requestId);
  Future<void> remove(String id, String memberId);
  Future<void> revoke(String id, Panel panel, String credentialId);
  Future<ClassPage<Classroom>> classes(ClassRole role, String? after);
  Future<Classroom> detail(String id, ClassRole role);
  Future<ClassPage<ManagementRow>> manage(
    String id,
    Panel panel,
    String? after,
  );
}
