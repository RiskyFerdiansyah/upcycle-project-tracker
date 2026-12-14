enum EducationContext { learning, teaching }

enum StudentActivationMethod {
  classJoinCode('Class Join Code'),
  individualInvitation('Individual Invitation');

  const StudentActivationMethod(this.label);

  final String label;
}

/// Entry to the workspace shell. Class access requires its own membership.
typedef WorkspaceAccess = ({bool learning, bool teaching});

const noEducationAccess = (learning: false, teaching: false);

abstract interface class WorkspaceAccessSource {
  Future<WorkspaceAccess> readCurrent(String uid);
}

WorkspaceAccess workspaceAccessFromClaims(Map<String, Object?>? claims) => (
  learning: claims?['studentEligible'] == true,
  teaching: claims?['educatorVerified'] == true,
);

extension WorkspaceAccessChecks on WorkspaceAccess {
  bool allows(EducationContext context) => switch (context) {
    EducationContext.learning => learning,
    EducationContext.teaching => teaching,
  };

  EducationContext? authorizedContext(EducationContext? preferred) {
    if (preferred != null && allows(preferred)) return preferred;
    if (learning) return EducationContext.learning;
    if (teaching) return EducationContext.teaching;
    return null;
  }
}
