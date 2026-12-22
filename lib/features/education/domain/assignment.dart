import '../../../core/database/database_types.dart';
import 'classroom.dart';

enum AssignmentType { original, remake, open }

enum AssignmentStatus { draft, published, closed }

typedef AssignmentKey = ({String classId, String assignmentId, ClassRole role});
typedef AssignmentPage = ({
  String name,
  bool archived,
  List<AssignmentSummary> rows,
  String? next,
});
typedef ProjectChoice = ({
  String id,
  String title,
  String origin,
  String progress,
  int revision,
});

class AssignmentBrief {
  const AssignmentBrief({
    required this.title,
    required this.type,
    required this.deadline,
    required this.instructions,
    required this.objectives,
    required this.rubric,
    required this.requirements,
  });
  final String title, instructions, requirements;
  final List<String> objectives, rubric;
  final DateTime deadline;
  final AssignmentType type;
  Map<String, Object?> toMap() => {
    'title': title,
    'type': type.name,
    'deadline': deadline.millisecondsSinceEpoch,
    'instructions': instructions,
    'objectives': objectives,
    'rubric': rubric,
    'submissionRequirements': {'instructions': requirements},
  };
}

class AssignmentSummary {
  const AssignmentSummary(
    this.id,
    this.title,
    this.type,
    this.deadline,
    this.status,
    this.revision,
  );
  final String id, title;
  final AssignmentType type;
  final DateTime deadline;
  final AssignmentStatus status;
  final int revision;
  factory AssignmentSummary.parse(Map<String, Object?> data) {
    if (data
        case {
          'id': String id,
          'title': String title,
          'deadline': int due,
          'status': String state,
          'revision': int rev,
          'type': String kind,
        }
        when RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(id) &&
            title.trim().isNotEmpty &&
            rev > 0 &&
            due > 0 &&
            due < 253402300800000 &&
            AssignmentStatus.values.any((s) => s.name == state) &&
            AssignmentType.values.any((t) => t.name == kind)) {
      return AssignmentSummary(
        id,
        title,
        AssignmentType.values.byName(kind),
        DateTime.fromMillisecondsSinceEpoch(due, isUtc: true),
        AssignmentStatus.values.byName(state),
        rev,
      );
    }
    throw const DatabaseFailure(DatabaseIssue.malformedRecord);
  }
}

class Assignment {
  const Assignment({
    required this.key,
    required this.summary,
    required this.brief,
    required this.className,
    required this.open,
    required this.archived,
    this.work,
    this.latestVersion = 0,
    this.submissionStatus,
  });
  final AssignmentKey key;
  final AssignmentSummary summary;
  final AssignmentBrief brief;
  final String className;
  final bool open, archived;
  final ProjectChoice? work;
  final int latestVersion;
  final String? submissionStatus;
  bool get editable =>
      !archived &&
      key.role == ClassRole.educator &&
      summary.status == AssignmentStatus.draft;
  Map<String, Object?> get change => {
    'classId': key.classId,
    'assignmentId': key.assignmentId,
    'revision': summary.revision,
  };
}

typedef SubmissionRow = ({String id, String name, int version, String status});
typedef Receipt = ({int version, int projectRevision, DateTime submittedAt});
typedef HistoryPage = ({List<Receipt> rows, int? next});
typedef Evidence = ({
  String title,
  String description,
  String progress,
  String origin,
  String? attribution,
  List<String> materials,
  List<String> tools,
  List<String> steps,
});
typedef Preview = ({
  int version,
  int projectRevision,
  String digest,
  Evidence evidence,
});
typedef RubricScore = ({int points, int maximum});

enum PublicationDecision {
  approvePublication,
  revokeApproval,
  consentPublication,
  withdrawConsent,
}

typedef SubmissionPermission = ({
  bool eligible,
  bool approved,
  bool consented,
  int revision,
});
typedef ProjectPermission = ({
  int version,
  int projectRevision,
  int decisionRevision,
});
typedef ProjectLink = ({bool linked, ProjectPermission? permission});
typedef Assessment = ({
  DateTime releasedAt,
  String feedback,
  List<RubricScore> scores,
  RubricScore? grade,
});
typedef Snapshot = ({
  Receipt receipt,
  Evidence evidence,
  bool canAssess,
  SubmissionPermission permission,
  Assessment? assessment,
});

abstract interface class AssignmentRepository {
  Future<void> release(
    Assignment a,
    String target,
    Receipt receipt,
    String feedback,
    List<RubricScore>? scores,
  );
  Future<Preview> previewSubmission(Assignment a);
  Future<Receipt> submit(Assignment a, String digest);
  Future<ClassPage<SubmissionRow>> submissions(
    AssignmentKey key,
    String? after,
  );
  Future<HistoryPage> history(AssignmentKey key, String? target, int? before);
  Future<Snapshot> snapshot(AssignmentKey key, String? target, int version);
  Future<AssignmentPage> assignments(String id, ClassRole role, String? after);
  Future<Assignment> assignment(AssignmentKey key);
  Future<String> saveAssignment(
    String classId,
    AssignmentBrief brief,
    String requestId,
    Assignment? previous,
  );
  Future<void> publishAssignment(Assignment item);
  Future<void> closeAssignment(Assignment item);
  Future<ClassPage<ProjectChoice>> candidates(AssignmentKey key, String? after);
  Future<void> linkProject(Assignment item, ProjectChoice project);
  Future<ProjectLink> projectState(String projectId);
  Future<void> decide(
    Assignment a,
    String? target,
    Snapshot saved,
    PublicationDecision action,
  );
  Future<void> withdrawProjectConsent(
    String projectId,
    ProjectPermission permission,
  );
}
