import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../app/widgets/icon_container.dart';
import '../../../core/ir/frequency_format.dart';
import '../../../core/ir/ir_bridge.dart';
import '../application/ir_test_controller.dart';
import '../domain/diagnostic_burst.dart';

/// Phase 1 hardware test screen: checks the native IR bridge and emits a short
/// diagnostic burst at a selectable carrier frequency.
class IrTestScreen extends ConsumerWidget {
  const IrTestScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(irTestControllerProvider);
    final controller = ref.read(irTestControllerProvider.notifier);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            IconContainer.glyph(
              icon: Icons.settings_remote_rounded,
              size: AppSizes.iconContainerSm,
              iconColor: colors.onPrimaryContainer,
              backgroundColor: colors.primaryContainer,
            ),
            const SizedBox(width: AppSpacing.s8),
            const Flexible(
              child: Text('IRVEX', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('refresh-ir-hardware'),
            tooltip: 'Re-check IR hardware',
            onPressed: () => ref.invalidate(irTestControllerProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: asyncState.when(
          loading: () => const _LoadingView(),
          error: (error, _) => _ProbeErrorView(
            message: error is IrException
                ? error.message
                : 'Could not query the IR hardware: $error',
            onRetry: () => ref.invalidate(irTestControllerProvider),
          ),
          data: (state) => _TestView(
            state: state,
            onSelectFrequency: controller.selectFrequency,
            onSend: () {
              HapticFeedback.lightImpact();
              controller.sendTestBurst();
            },
          ),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: AppSpacing.s16),
          Text('Checking IR hardware…'),
        ],
      ),
    );
  }
}

class _ProbeErrorView extends StatelessWidget {
  const _ProbeErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s32,
      ),
      children: [
        const _ScreenHeading(),
        const SizedBox(height: AppSpacing.s24),
        Container(
          key: const Key('ir-probe-error'),
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: colors.errorContainer,
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: colors.onErrorContainer,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      'Could not check the IR hardware',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              FilledButton.tonalIcon(
                key: const Key('retry-ir-probe'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TestView extends StatelessWidget {
  const _TestView({
    required this.state,
    required this.onSelectFrequency,
    required this.onSend,
  });

  final IrTestState state;
  final ValueChanged<int> onSelectFrequency;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final capabilities = state.capabilities;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s8,
        AppSpacing.s16,
        AppSpacing.s32,
      ),
      children: [
        const _ScreenHeading(),
        const SizedBox(height: AppSpacing.s24),
        if (!capabilities.hasEmitter) ...[
          const _NoEmitterBanner(),
          const SizedBox(height: AppSpacing.s16),
        ],
        _EmitterCard(capabilities: capabilities),
        const SizedBox(height: AppSpacing.s16),
        _SignalCard(
          state: state,
          onSelectFrequency: onSelectFrequency,
          onSend: onSend,
        ),
        if (state.lastOutcome case final outcome?) ...[
          const SizedBox(height: AppSpacing.s16),
          _RevealOnMount(child: _ResultCard(outcome: outcome)),
        ],
        const SizedBox(height: AppSpacing.s16),
        const _HowToCard(),
      ],
    );
  }
}

class _ScreenHeading extends StatelessWidget {
  const _ScreenHeading();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'IR bridge test',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Check that Android can see your phone’s IR blaster and fire a test burst.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _NoEmitterBanner extends StatelessWidget {
  const _NoEmitterBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      key: const Key('no-ir-banner'),
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sensors_off_rounded, color: colors.onErrorContainer),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No IR emitter detected',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'The native bridge is working, but Android reports no infrared blaster on this phone. Nothing can be transmitted from this device.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onErrorContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmitterCard extends StatelessWidget {
  const _EmitterCard({required this.capabilities});

  final IrCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasEmitter = capabilities.hasEmitter;

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconContainer.glyph(
                icon: hasEmitter
                    ? Icons.sensors_rounded
                    : Icons.sensors_off_rounded,
                size: AppSizes.iconContainerSm,
                iconColor: hasEmitter
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                backgroundColor: hasEmitter
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
              ),
              const SizedBox(width: AppSpacing.s16),
              Expanded(
                child: Text(
                  'IR emitter',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusPill(
                key: const Key('emitter-status'),
                label: hasEmitter ? 'Available' : 'Not found',
                isPositive: hasEmitter,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          if (!hasEmitter)
            Text(
              'ConsumerIrManager.hasIrEmitter() returned false.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else if (capabilities.ranges.isEmpty)
            Text(
              'An emitter is present, but Android did not report any carrier frequency ranges. The driver will validate a frequency when you send.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else ...[
            Text(
              'Carrier frequency ranges reported by Android',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              key: const Key('carrier-ranges'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final range in capabilities.ranges)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      formatFrequencyRange(range.minHz, range.maxHz),
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SignalCard extends StatelessWidget {
  const _SignalCard({
    required this.state,
    required this.onSelectFrequency,
    required this.onSend,
  });

  final IrTestState state;
  final ValueChanged<int> onSelectFrequency;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final capabilities = state.capabilities;
    final frequencyHz = state.selectedFrequencyHz;
    final canSend = capabilities.hasEmitter && !state.isSending;
    final knownUnsupported = capabilities.isKnownUnsupported(frequencyHz);

    final String helperText;
    if (!capabilities.hasEmitter) {
      helperText = 'Unavailable — no IR emitter was found on this phone.';
    } else if (knownUnsupported) {
      helperText = 'Not in the ranges reported by this phone. Send it to see the bridge’s unsupported-frequency error.';
    } else if (capabilities.ranges.isEmpty) {
      helperText = 'The phone did not report ranges; Android checks the frequency on transmit.';
    } else {
      helperText = 'Within the carrier ranges reported by this phone.';
    }

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Test signal',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'A diagnostic carrier burst for checking the emitter. It is not an encoded remote-control code.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          KeyedSubtree(
            key: const Key('ir-frequency-dropdown'),
            child: DropdownButtonFormField<int>(
              key: ValueKey<int>(frequencyHz),
              initialValue: frequencyHz,
              decoration: InputDecoration(
                labelText: 'Carrier frequency',
                helperText: helperText,
                helperMaxLines: 3,
                helperStyle: knownUnsupported && capabilities.hasEmitter
                    ? TextStyle(color: colors.error)
                    : null,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final hz in commonTestFrequenciesHz)
                  DropdownMenuItem<int>(
                    value: hz,
                    child: Text(formatFrequency(hz)),
                  ),
              ],
              onChanged: state.isSending
                  ? null
                  : (value) {
                      if (value != null) {
                        onSelectFrequency(value);
                      }
                    },
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Container(
            key: const Key('pattern-preview'),
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Diagnostic pattern',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  '${DiagnosticBurst.pulseMicroseconds} µs on / ${DiagnosticBurst.pulseMicroseconds} µs off × ${DiagnosticBurst.pulsePairs} · ${DiagnosticBurst.totalMilliseconds} ms total',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('send-test-burst'),
              onPressed: canSend ? onSend : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSizes.touchTarget),
              ),
              icon: state.isSending
                  ? SizedBox(
                      width: AppSizes.touchTarget / 3,
                      height: AppSizes.touchTarget / 3,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : const Icon(Icons.sensors_rounded),
              label: Text(
                state.isSending
                    ? 'Transmitting…'
                    : 'Send test burst · ${formatFrequency(frequencyHz)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolls a newly inserted result into view so the outcome is visible even
/// when the send button sits near the bottom of a small screen.
class _RevealOnMount extends StatefulWidget {
  const _RevealOnMount({required this.child});

  final Widget child;

  @override
  State<_RevealOnMount> createState() => _RevealOnMountState();
}

class _RevealOnMountState extends State<_RevealOnMount> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final scrollable = Scrollable.maybeOf(context);
      if (scrollable == null) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 0.7,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.outcome});

  final IrTestOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background = outcome.isSuccess
        ? colors.primaryContainer
        : colors.errorContainer;
    final foreground = outcome.isSuccess
        ? colors.onPrimaryContainer
        : colors.onErrorContainer;

    final title = outcome.isSuccess
        ? 'Burst sent at ${formatFrequency(outcome.frequencyHz)}'
        : switch (outcome.failureKind) {
            IrFailureKind.unsupportedFrequency => 'Frequency not supported',
            IrFailureKind.noEmitter => 'No IR emitter',
            IrFailureKind.invalidRequest => 'Invalid test request',
            IrFailureKind.permissionDenied => 'IR permission denied',
            IrFailureKind.unavailable => 'IR bridge unavailable',
            IrFailureKind.transmitFailed ||
            IrFailureKind.unknown ||
            null => 'Transmission failed',
          };

    return Container(
      key: const Key('ir-test-result'),
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            outcome.isSuccess
                ? Icons.check_circle_rounded
                : Icons.error_outline_rounded,
            color: foreground,
          ),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  outcome.message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
                ),
                if (outcome.isSuccess && outcome.elapsedMs != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Native round trip: ${outcome.elapsedMs} ms',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: foreground.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToCard extends StatelessWidget {
  const _HowToCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const steps = <String>[
      'Point the top edge of this phone at another phone’s camera (many front cameras show IR as a faint purple-white flicker) or at a device’s IR window.',
      'Tap Send test burst. Android’s ConsumerIrManager then sends the timing pattern at the selected carrier frequency.',
      'If nothing is visible, try 36 kHz or 40 kHz. Some cameras have IR-blocking filters, so the camera check is a guide rather than proof.',
    ];

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, color: colors.primary),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  'How to check the emitter',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    steps[i],
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            if (i != steps.length - 1) const SizedBox(height: AppSpacing.s16),
          ],
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({super.key, required this.label, required this.isPositive});

  final String label;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = isPositive
        ? colors.primaryContainer
        : colors.errorContainer;
    final foreground = isPositive
        ? colors.onPrimaryContainer
        : colors.onErrorContainer;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
      ),
    );
  }
}
