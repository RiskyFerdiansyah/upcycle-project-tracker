import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/firebase/firebase_environment.dart';
import '../../../core/firebase/trusted_callable.dart';

final class TrustedProjectStructure {
  TrustedProjectStructure(
    FirebaseAuth auth,
    FirebaseEmulatorConfiguration config,
  ) : _call = TrustedCallable(
        auth,
        config,
        LocalCommand.privateProjectStructure,
      );

  final TrustedCallable _call;

  Future<Map<String, Object?>> run({
    required String uid,
    required String operation,
    required String projectId,
    int? revision,
    Map<String, Object?> fields = const {},
  }) => _call.run(
    uid: uid,
    operation: operation,
    projectId: projectId,
    revision: revision,
    fields: fields,
  );
}
