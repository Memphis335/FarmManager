import 'package:flutter/material.dart';

import 'core/bootstrap/app_dependencies.dart';
import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = await AppDependencies.create();
  runApp(FarmManagerApp(deps: deps));
}

class FarmManagerApp extends StatelessWidget {
  const FarmManagerApp({super.key, required this.deps});

  final AppDependencies deps;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      theme: AppTheme.light(),
      routerConfig: AppRouter.create(deps),
    );
  }
}
