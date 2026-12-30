import 'package:material_ui/material_ui.dart';

import 'setup_step_indicator.dart';

/// Shared scaffold for the Category, Brand and Test steps: back button,
/// title, and the compact step indicator.
class SetupPageScaffold extends StatelessWidget {
  const SetupPageScaffold({
    super.key,
    required this.title,
    required this.step,
    required this.accentColor,
    required this.child,
    this.actions = const <Widget>[],
  });

  final String title;
  final int step;
  final Color accentColor;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: SetupStepIndicator(
                currentStep: step,
                accentColor: accentColor,
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
