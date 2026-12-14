/// An expected failure that presentation code can handle without exposing internals.
abstract class AppFailure implements Exception {
  const AppFailure();
}
