import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/ir/ac/ac_state.dart';
import '../../../../core/ir/ir_signal.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/code_catalog_providers.dart';
import '../../application/ir_transmitter.dart';
import '../../application/setup_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/device_category.dart';
import '../../domain/remote_action_spec.dart';
import '../../domain/remote_template.dart';
import '../remote_destination.dart';
import '../shared/category_visuals.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_page_route.dart';
import '../shared/setup_page_scaffold.dart';
import '../shared/status_views.dart';

enum _TestStage { power, confirm, exhausted }

/// Step 3 of Add remote: test code sets one at a time.
///
/// Flow: tap Power → answer "Did your device respond?" → if Yes, test one
/// confirmation button (Volume + where available) → open the TV remote.
class TestScreen extends ConsumerStatefulWidget {
  const TestScreen({super.key});

  @override
  ConsumerState<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends ConsumerState<TestScreen> {
  _TestStage _stage = _TestStage.power;
  String? _confirmActionId;
  bool _hasSentInStep = false;
  bool _isSending = false;
  String? _sendingActionId;
  String? _sendError;
  AcState _acTestState = const AcState.initial();

  int _safeIndex(int requested, int length) {
    if (requested < 0) {
      return 0;
    }
    if (requested >= length) {
      return length - 1;
    }
    return requested;
  }

  /// Resolves the real IR signal for a setup test action. For AC profiles the
  /// signal is generated from the full test state; for fixed remotes it is the
  /// code-set action itself.
  IrSignal? _resolveTestSignal(CodeSet codeSet, String actionId) {
    final profile = codeSet.acProfile;
    if (profile != null) {
      final previous = _acTestState;
      final AcState next;
      if (actionId == 'power') {
        next = previous.copyWith(power: !previous.power);
      } else if (actionId == 'tempUp') {
        next = previous.copyWith(
          power: true,
          temperatureC: previous.temperatureC + 1,
        );
      } else {
        return null;
      }
      _acTestState = next;
      return profile.encodeState(next, previousState: previous);
    }
    return codeSet.signalFor(actionId);
  }

  Future<void> _sendAction(CodeSet codeSet, String actionId) async {
    if (_isSending) {
      return;
    }
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
    if (!canSend) {
      return;
    }
    final signal = _resolveTestSignal(codeSet, actionId);
    if (signal == null) {
      return;
    }

    setState(() {
      _isSending = true;
      _sendingActionId = actionId;
      _sendError = null;
    });

    try {
      await ref.read(irTransmitterProvider).send(signal);
      if (!mounted) {
        return;
      }
      setState(() => _hasSentInStep = true);
    } on IrSendException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _sendError = error.message);
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _sendingActionId = null;
        });
      }
    }
  }

  void _advanceToNext(CodeSet codeSet, List<CodeSet> codeSets, int index) {
    if (index + 1 < codeSets.length) {
      ref.read(setupControllerProvider.notifier).setCodeSetIndex(index + 1);
      setState(() {
        _stage = _TestStage.power;
        _confirmActionId = null;
        _hasSentInStep = false;
        _sendError = null;
      });
    } else {
      setState(() {
        _stage = _TestStage.exhausted;
        _confirmActionId = null;
        _hasSentInStep = false;
        _sendError = null;
      });
    }
  }

  void _answerPower(
    bool responded,
    CodeSet codeSet,
    List<CodeSet> codeSets,
    int index,
    RemoteTemplate template,
    String primaryActionId,
  ) {
    if (!responded) {
      _advanceToNext(codeSet, codeSets, index);
      return;
    }
    final confirmAction = template.confirmActionFor(
      codeSet,
      excludeActionId: primaryActionId,
    );
    if (confirmAction == null) {
      // Some code sets only have a single usable button. They can still be
      // saved after the primary button worked.
      _openRemote(codeSet);
      return;
    }
    setState(() {
      _stage = _TestStage.confirm;
      _confirmActionId = confirmAction;
      _hasSentInStep = false;
      _sendError = null;
    });
  }

  void _openRemote(CodeSet codeSet) {
    ref.read(confirmedCodeSetsProvider.notifier).confirm(codeSet.id);
    Navigator.of(context).pushReplacement(
      RemotePageRoute<void>(
        reduceMotion: ref.read(uiSettingsProvider).reduceMotion,
        builder: (_) => buildRemoteScreenFor(
          codeSet: codeSet,
          offerSave: true,
          initialAcState: codeSet.isAc ? _acTestState : null,
        ),
      ),
    );
  }

  void _answerConfirm(
    bool responded,
    CodeSet codeSet,
    List<CodeSet> codeSets,
    int index,
  ) {
    if (responded) {
      _openRemote(codeSet);
      return;
    }
    _advanceToNext(codeSet, codeSets, index);
  }

  void _restart() {
    ref.read(setupControllerProvider.notifier).setCodeSetIndex(0);
    setState(() {
      _stage = _TestStage.power;
      _confirmActionId = null;
      _hasSentInStep = false;
      _sendError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(setupControllerProvider);
    final capabilitiesAsync = ref.watch(irCapabilitiesProvider);
    final canSend = capabilitiesAsync.value?.hasEmitter ?? false;
    final category = draft.category;
    final accent = category?.accent ?? Theme.of(context).colorScheme.primary;
    final brand = draft.brand;
    final codeSetsAsync = category != null && brand != null
        ? ref.watch(brandCodeSetsProvider((category: category, brand: brand)))
        : const AsyncValue<List<CodeSet>>.data(<CodeSet>[]);

    return SetupPageScaffold(
      title: 'Test code set',
      step: 2,
      accentColor: accent,
      child: codeSetsAsync.when(
        loading: () =>
            const FriendlyLoadingView(message: 'Loading test code sets…'),
        error: (error, _) => FriendlyErrorView(
          title: 'Couldn’t load code sets',
          message:
              'The local IR catalog could not be read. Try loading it again.',
          onRetry: () {
            ref.invalidate(codeCatalogProvider);
            if (category != null && brand != null) {
              ref.invalidate(
                brandCodeSetsProvider((category: category, brand: brand)),
              );
            }
          },
        ),
        data: (codeSets) {
          if (category == null || brand == null) {
            return FriendlyEmptyView(
              icon: Icons.touch_app_rounded,
              title: 'Choose a brand first',
              message:
                  'Go back and pick a category and brand to start testing.',
              action: FilledButton.tonal(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Back'),
              ),
            );
          }
          if (codeSets.isEmpty) {
            return FriendlyEmptyView(
              icon: Icons.search_off_rounded,
              iconColor: accent,
              title: 'No code sets available',
              message:
                  'No testable code sets were found for ${draft.brand} ${category.label}.',
              action: FilledButton.tonal(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Choose another brand'),
              ),
            );
          }
          final index = _safeIndex(draft.codeSetIndex, codeSets.length);
          final codeSet = codeSets[index];

          if (_stage == _TestStage.exhausted) {
            return _ExhaustedView(
              brand: draft.brand!,
              codeSetCount: codeSets.length,
              accent: accent,
              onBackToBrands: () => Navigator.of(context).maybePop(),
              onRestart: _restart,
            );
          }

          final template = RemoteTemplateRegistry.forCategory(category);
          final primaryAction = template.primaryTestActionFor(codeSet);
          if (primaryAction == null) {
            return FriendlyEmptyView(
              icon: Icons.search_off_rounded,
              iconColor: accent,
              title: 'No testable button in this code set',
              message:
                  '${codeSet.brand} ${codeSet.model} has no ${template.specFor(template.primaryTestPriority.first).label} code. Try another code set or brand.',
              action: FilledButton.tonal(
                onPressed: () => _advanceToNext(codeSet, codeSets, index),
                child: const Text('Try next code set'),
              ),
            );
          }
          final confirmAction =
              _confirmActionId != null &&
                  _confirmActionId != primaryAction &&
                  template.isAvailable(codeSet, _confirmActionId!)
              ? _confirmActionId!
              : template.confirmActionFor(
                  codeSet,
                  excludeActionId: primaryAction,
                );
          final isConfirm =
              _stage == _TestStage.confirm && confirmAction != null;
          final actionId = isConfirm ? confirmAction : primaryAction;
          final spec = template.specFor(actionId);

          final confirmed = ref
              .watch(confirmedCodeSetsProvider)
              .contains(codeSet.id);
          return _TestBody(
            category: category,
            codeSet: codeSet,
            codeSets: codeSets,
            index: index,
            isConfirm: isConfirm,
            actionSpec: spec,
            verificationLabel: confirmed
                ? 'Confirmed on this device'
                : codeSet.verificationStatus.label,
            canSend: canSend,
            isSending: _isSending && _sendingActionId == actionId,
            hasSent: _hasSentInStep,
            sendError: _sendError,
            onSend: () => _sendAction(codeSet, actionId),
            onAnswerYes: () => isConfirm
                ? _answerConfirm(true, codeSet, codeSets, index)
                : _answerPower(
                    true,
                    codeSet,
                    codeSets,
                    index,
                    template,
                    primaryAction,
                  ),
            onAnswerNo: () => isConfirm
                ? _answerConfirm(false, codeSet, codeSets, index)
                : _answerPower(
                    false,
                    codeSet,
                    codeSets,
                    index,
                    template,
                    primaryAction,
                  ),
          );
        },
      ),
    );
  }
}

class _TestBody extends StatelessWidget {
  const _TestBody({
    required this.category,
    required this.codeSet,
    required this.codeSets,
    required this.index,
    required this.isConfirm,
    required this.actionSpec,
    required this.verificationLabel,
    required this.canSend,
    required this.isSending,
    required this.hasSent,
    required this.sendError,
    required this.onSend,
    required this.onAnswerYes,
    required this.onAnswerNo,
  });

  final DeviceCategory category;
  final CodeSet codeSet;
  final List<CodeSet> codeSets;
  final int index;
  final bool isConfirm;
  final RemoteActionSpec actionSpec;
  final String verificationLabel;
  final bool canSend;
  final bool isSending;
  final bool hasSent;
  final String? sendError;
  final Future<void> Function() onSend;
  final VoidCallback onAnswerYes;
  final VoidCallback onAnswerNo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = category.accent;
    final foregroundOnAccent = category.onAccent;
    final isPower = !isConfirm;
    final buttonLabel = actionSpec.label;
    final buttonSemantics = 'Send ${actionSpec.semanticLabel} test signal';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s8,
        AppSpacing.s16,
        AppSpacing.s32,
      ),
      children: [
        Text(
          isPower ? 'Let’s find the right code set' : 'One more check',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          isPower
              ? 'Point your phone at the ${category.shortLabel} and tap ${actionSpec.label}. We’ll try each ${codeSet.brand} code set until one responds.'
              : 'That worked. Test one more button to confirm this is the right code set.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        const IrHardwareBanner(),
        if (canSend) const SizedBox(height: AppSpacing.s16),
        _ProgressCard(
          brand: codeSet.brand,
          model: codeSet.model,
          index: index,
          total: codeSets.length,
          accent: accent,
          verificationLabel: verificationLabel,
        ),
        const SizedBox(height: AppSpacing.s16),
        SurfaceCard(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            children: [
              Text(
                'Test ${actionSpec.label}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                isPower
                    ? 'Tap the big button while aiming at your ${category.shortLabel}.'
                    : 'Tap the button while aiming at your ${category.shortLabel}.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              RemoteButton(
                key: const Key('test-send-button'),
                label: buttonLabel,
                semanticLabel: buttonSemantics,
                icon: actionSpec.icon,
                accentColor: accent,
                size: 112,
                emphasized: true,
                isBusy: isSending,
                onPressed: canSend ? onSend : null,
              ),
              const SizedBox(height: AppSpacing.s16),
              if (sendError != null)
                Container(
                  key: const Key('test-send-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Text(
                    sendError!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  isSending
                      ? 'IR sending…'
                      : hasSent
                      ? 'Signal sent. Check your ${category.shortLabel}.'
                      : canSend
                      ? 'Tap once to send the test signal.'
                      : 'Sending is disabled until an IR emitter is available.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (hasSent && canSend) ...[
                const SizedBox(height: AppSpacing.s16),
                Divider(color: colors.outlineVariant.withValues(alpha: 0.4)),
                const SizedBox(height: AppSpacing.s16),
                Text(
                  'Did your device respond?',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  isPower
                      ? 'Yes if it responded. No moves to the next code set.'
                      : 'Yes confirms this code set. No moves to the next code set.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const Key('test-answer-yes'),
                        onPressed: onAnswerYes,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: foregroundOnAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s8,
                          ),
                          minimumSize: const Size(48, 56),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Yes'),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('test-answer-no'),
                        onPressed: onAnswerNo,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s8,
                          ),
                          minimumSize: const Size(48, 56),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('No · Try next'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.s8),
            Flexible(
              child: Text(
                'Keep the phone pointed at the device for each test tap.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.brand,
    required this.model,
    required this.index,
    required this.total,
    required this.accent,
    required this.verificationLabel,
  });

  final String brand;
  final String model;
  final int index;
  final int total;
  final Color accent;
  final String verificationLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.s16),
      borderRadius: AppRadii.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Code set ${index + 1} of $total',
                  key: const Key('test-code-set-progress'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s8,
                  ),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      accent.withValues(alpha: 0.16),
                      colors.surfaceContainerHigh,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    brand,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            '$brand $model',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            verificationLabel,
            key: const Key('test-verification-status'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: LinearProgressIndicator(
              value: (index + 1) / total,
              minHeight: 5,
              color: accent,
              backgroundColor: colors.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExhaustedView extends StatelessWidget {
  const _ExhaustedView({
    required this.brand,
    required this.codeSetCount,
    required this.accent,
    required this.onBackToBrands,
    required this.onRestart,
  });

  final String brand;
  final int codeSetCount;
  final Color accent;
  final VoidCallback onBackToBrands;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return FriendlyEmptyView(
      key: const Key('test-exhausted'),
      icon: Icons.search_off_rounded,
      iconColor: accent,
      title: 'No response from those code sets',
      message:
          'You tried all $codeSetCount $brand ${codeSetCount == 1 ? 'code set' : 'code sets'}. Try another brand, or start over if you changed something on the device.',
      action: FilledButton.icon(
        key: const Key('test-choose-brand'),
        onPressed: onBackToBrands,
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Choose another brand'),
      ),
      secondaryAction: TextButton(
        key: const Key('test-start-over'),
        onPressed: onRestart,
        child: const Text('Start over from code set 1'),
      ),
    );
  }
}
