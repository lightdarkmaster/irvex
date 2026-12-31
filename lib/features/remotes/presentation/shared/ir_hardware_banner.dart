import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../application/ir_transmitter.dart';

/// Shows a friendly loading, error, or no-IR-emitter notice.
///
/// Renders nothing when the emitter is available. Screens also watch
/// [irCapabilitiesProvider] directly to decide whether send buttons are
/// enabled.
class IrHardwareBanner extends ConsumerWidget {
  const IrHardwareBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(irCapabilitiesProvider);
    final colors = Theme.of(context).colorScheme;

    return capabilities.when(
      loading: () => _BannerFrame(
        key: const Key('ir-checking-banner'),
        background: colors.surfaceContainerHigh,
        foreground: colors.onSurfaceVariant,
        icon: Icons.sensors_rounded,
        title: 'Checking IR emitter…',
        trailing: SizedBox(
          width: AppSpacing.s16,
          height: AppSpacing.s16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colors.onSurfaceVariant,
          ),
        ),
      ),
      error: (error, _) => _BannerFrame(
        key: const Key('ir-error-banner'),
        background: colors.errorContainer,
        foreground: colors.onErrorContainer,
        icon: Icons.error_outline_rounded,
        title: 'IR bridge unavailable',
        message: error is Exception
            ? '$error'
            : 'Could not check the IR hardware on this phone.',
        action: TextButton(
          key: const Key('retry-ir-capabilities'),
          onPressed: () => ref.invalidate(irCapabilitiesProvider),
          style: TextButton.styleFrom(foregroundColor: colors.onErrorContainer),
          child: const Text('Retry'),
        ),
      ),
      data: (capabilities) {
        if (capabilities.hasEmitter) {
          return const SizedBox.shrink();
        }
        return _BannerFrame(
          key: const Key('no-ir-emitter-banner'),
          background: colors.errorContainer,
          foreground: colors.onErrorContainer,
          icon: Icons.sensors_off_rounded,
          title: 'No IR emitter detected',
          message: 'Android reports no infrared blaster on this phone. You can browse the flow, but buttons that send IR are disabled.',
        );
      },
    );
  }
}

class _BannerFrame extends StatelessWidget {
  const _BannerFrame({
    super.key,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.title,
    this.message,
    this.trailing,
    this.action,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String title;
  final String? message;
  final Widget? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 22),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    message!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: foreground,
                      height: 1.35,
                    ),
                  ),
                ],
                if (action != null) ...[const SizedBox(height: AppSpacing.s8), action!],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpacing.s8), trailing!],
        ],
      ),
    );
  }
}
