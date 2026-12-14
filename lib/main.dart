import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/firebase_bootstrap.dart';

export 'app/app.dart' show UpcycleApp;

void main() {
  runApp(const ProviderScope(child: FirebaseBootstrap(child: UpcycleApp())));
}
