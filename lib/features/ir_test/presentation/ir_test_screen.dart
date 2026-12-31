import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ir/frequency_format.dart';
import '../../../core/ir/ir_bridge.dart';
import '../application/ir_test_controller.dart';
import '../domain/diagnostic_burst.dart';

part 'ir_test_widgets.dart';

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
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.settings_remote_rounded,
                size: 20,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            const Text('IRVEX'),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('refresh-ir-hardware'),
            tooltip: 'Re-check IR hardware',
            onPressed: () => ref.invalidate(irTestControllerProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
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
          SizedBox(height: 16),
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
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        const _ScreenHeading(),
        const SizedBox(height: 24),
        Container(
          key: const Key('ir-probe-error'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.errorContainer,
            borderRadius: BorderRadius.circular(20),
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
                  const SizedBox(width: 10),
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
              const SizedBox(height: 10),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
              const SizedBox(height: 16),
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
