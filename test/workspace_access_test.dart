import 'package:dart_application/features/workspace/domain/workspace_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the independent trusted boolean claims can enable contexts', () {
    expect(workspaceAccessFromClaims(null), noEducationAccess);
    expect(
      workspaceAccessFromClaims({
        'studentEligible': 'true',
        'educatorVerified': 1,
        'role': 'educator',
        'admin': true,
        'lastWorkspace': 'education',
        'lastEducationContext': 'teaching',
      }),
      noEducationAccess,
    );
    expect(workspaceAccessFromClaims({'studentEligible': true}), (
      learning: true,
      teaching: false,
    ));
    expect(workspaceAccessFromClaims({'educatorVerified': true}), (
      learning: false,
      teaching: true,
    ));
    expect(
      workspaceAccessFromClaims({
        'studentEligible': true,
        'educatorVerified': true,
      }),
      (learning: true, teaching: true),
    );
  });

  test('the requested context is restored only while entitled', () {
    const dual = (learning: true, teaching: true);
    expect(
      dual.authorizedContext(EducationContext.teaching),
      EducationContext.teaching,
    );
    const learner = (learning: true, teaching: false);
    expect(
      learner.authorizedContext(EducationContext.teaching),
      EducationContext.learning,
    );
    expect(
      noEducationAccess.authorizedContext(EducationContext.teaching),
      isNull,
    );
  });
}
