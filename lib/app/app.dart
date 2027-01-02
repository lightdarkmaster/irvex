import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/remotes/presentation/home/home_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode_provider.dart';

/// Root widget for IRVEX.
class IrvexApp extends ConsumerWidget {
  const IrvexApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'IRVEX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      // Share one backdrop layer across all glass surfaces so multiple
      // BackdropFilters in a route do not each sample the same backdrop.
      builder: (context, child) =>
          BackdropGroup(child: child ?? const SizedBox.shrink()),
      home: const HomeScreen(),
    );
  }
}
