import 'package:material_ui/material_ui.dart';

/// Compact "Step n of 4" progress indicator shown across the Add remote flow.
class SetupStepIndicator extends StatelessWidget {
  const SetupStepIndicator({
    super.key,
    required this.currentStep,
    required this.accentColor,
  }) : assert(currentStep >= 0 && currentStep <= 3);

  /// 0 = Category, 1 = Brand, 2 = Test, 3 = Remote.
  final int currentStep;
  final Color accentColor;

  static const List<String> stepLabels = <String>[
    'Category',
    'Brand',
    'Test',
    'Remote',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      label: 'Step ${currentStep + 1} of 4: ${stepLabels[currentStep]}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Step ${currentStep + 1} of 4',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  stepLabels[currentStep],
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var index = 0; index < stepLabels.length; index++) ...[
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: 4,
                      decoration: BoxDecoration(
                        color: index <= currentStep
                            ? accentColor
                            : colors.outlineVariant.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  if (index != stepLabels.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
