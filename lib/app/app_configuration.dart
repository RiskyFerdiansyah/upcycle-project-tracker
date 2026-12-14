import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppConfiguration {
  const AppConfiguration({this.initialLocation});

  final String? initialLocation;
  static const title = 'Upcycle Project Tracker';
}

final appConfigurationProvider = Provider<AppConfiguration>(
  (ref) => const AppConfiguration(),
);
