import 'package:flutter_riverpod/flutter_riverpod.dart';

const publicDemo = String.fromEnvironment('UPCYCLE_FIREBASE_ENV') == 'demo';
const betaLabel = 'Upcycle v0.1.0-beta.1';

class AppConfiguration {
  const AppConfiguration({this.initialLocation});

  final String? initialLocation;
  static const title = 'Upcycle Project Tracker';
}

final appConfigurationProvider = Provider<AppConfiguration>(
  (ref) => const AppConfiguration(),
);
