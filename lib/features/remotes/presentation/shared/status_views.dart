import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../app/widgets/icon_container.dart';

/// Centered loading state with a short friendly message.
class FriendlyLoadingView extends StatelessWidget {
  const FriendlyLoadingView({
    super.key,
    required this.message,
    this.padding = const EdgeInsets.all(AppSpacing.s32),
  });

  final String message;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: AppSpacing.s32,
              height: AppSpacing.s32,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Friendly error state with a Retry action.
class FriendlyErrorView extends StatelessWidget {
  const FriendlyErrorView({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
    this.icon = Icons.error_outline_rounded,
    this.padding = const EdgeInsets.all(AppSpacing.s24),
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final IconData icon;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconContainer.glyph(
              icon: icon,
              size: AppSizes.iconContainerLg,
              iconColor: colors.onErrorContainer,
              backgroundColor: colors.errorContainer,
              circular: true,
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
            FilledButton.tonalIcon(
              key: const Key('retry-button'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Friendly empty / no-results state with optional actions.
class FriendlyEmptyView extends StatelessWidget {
  const FriendlyEmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor,
    this.action,
    this.secondaryAction,
    this.padding = const EdgeInsets.all(AppSpacing.s24),
  });

  final IconData icon;
  final String title;
  final String message;
  final Color? iconColor;
  final Widget? action;
  final Widget? secondaryAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = iconColor ?? colors.primary;
    return Center(
      child: SingleChildScrollView(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconContainer.glyph(
              icon: icon,
              size: AppSizes.iconContainerLg,
              iconColor: accent,
              backgroundColor: Color.alphaBlend(
                accent.withValues(alpha: 0.16),
                colors.surfaceContainerHigh,
              ),
              circular: true,
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.s24),
              action!,
            ],
            if (secondaryAction != null) ...[
              const SizedBox(height: AppSpacing.s8),
              secondaryAction!,
            ],
          ],
        ),
      ),
    );
  }
}
