import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/session_controller.dart';
import '../data/prototype_project_store.dart';

/// Community demo content in Firebase mode, with editable samples in prototype mode.
final projectStoreProvider = Provider<PrototypeProjectStore>((ref) {
  ref.watch(activeSessionProvider.select((session) => session?.accountId));
  final store = PrototypeProjectStore(
    includePrivateSamples: ref.watch(prototypeIdentityProvider),
  );
  ref.onDispose(store.dispose);
  return store;
});
