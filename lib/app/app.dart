import 'package:material_ui/material_ui.dart';

import '../features/ir_test/presentation/ir_test_screen.dart';
import 'theme/app_theme.dart';

/// Root widget for IRVEX.
class IrvexApp extends StatelessWidget {
  const IrvexApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IRVEX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const IrTestScreen(),
    );
  }
}
