import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firebase/firebase_services.dart';
import '../features/demo/demo_scope.dart';
import '../theme/app_theme.dart';
import 'app_configuration.dart';
import 'router.dart';

class UpcycleApp extends ConsumerWidget {
  const UpcycleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: publicDemo ? betaLabel : AppConfiguration.title,
      theme: AppTheme.light,
      // The Auth emulator injects a fixed safety notice over the Web view.
      // Reserve its space so navigation and form actions stay reachable.
      builder: publicDemo
          ? (_, child) => DemoNotice(child: child!)
          : kIsWeb && !ref.watch(firebaseEnvironmentProvider).isPrototype
          ? (context, child) => Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.sizeOf(context).width < 420 ? 40 : 24,
              ),
              child: child,
            )
          : null,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
