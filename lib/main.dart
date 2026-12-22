import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/app_configuration.dart';
import 'app/firebase_bootstrap.dart';
import 'features/demo/demo_scope.dart';
import 'theme/app_typography.dart';

export 'app/app.dart' show UpcycleApp;

void main() {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks([AppTypography.family], license);
  });
  if (publicDemo) {
    runApp(const DemoScope(child: UpcycleApp()));
    return;
  }
  runApp(const ProviderScope(child: FirebaseBootstrap(child: UpcycleApp())));
}
