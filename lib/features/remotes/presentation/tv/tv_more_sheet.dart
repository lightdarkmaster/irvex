import 'package:material_ui/material_ui.dart';

import '../../domain/code_set.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/remote_button.dart';

/// Bottom sheet with less-used TV controls (menu and number pad).
class TvMoreSheet extends StatefulWidget {
  const TvMoreSheet({
    super.key,
    required this.codeSet,
    required this.accent,
    required this.canSend,
    required this.sheetActions,
    required this.onSend,
  });

  final CodeSet codeSet;
  final Color accent;
  final bool canSend;
  final List<String> sheetActions;
  final Future<void> Function(String actionId) onSend;

  @override
  State<TvMoreSheet> createState() => _TvMoreSheetState();
}

class _TvMoreSheetState extends State<TvMoreSheet> {
  String? _busyActionId;

  Future<void> _send(String actionId) async {
    if (_busyActionId != null || !widget.canSend) {
      return;
    }
    setState(() => _busyActionId = actionId);
    try {
      await widget.onSend(actionId);
    } finally {
      if (mounted) {
        setState(() => _busyActionId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final codeSet = widget.codeSet;
    final hasMenu = codeSet.hasAction(TvActions.menu);
    final hasAnyDigit = TvRemoteTemplate.hasAny(codeSet, TvActions.digits);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, 22 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'More controls',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: widget.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Less-used buttons for ${codeSet.brand} ${codeSet.model}.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          if (hasMenu) ...[
            Center(
              child: RemoteButton(
                key: const Key('sheet-action-menu'),
                label: 'Menu',
                semanticLabel: 'Menu',
                icon: Icons.menu_rounded,
                accentColor: widget.accent,
                size: 72,
                showLabel: true,
                finish: RemoteButtonFinish.glass,
                isBusy: _busyActionId == TvActions.menu,
                onPressed: widget.canSend ? () => _send(TvActions.menu) : null,
              ),
            ),
            if (hasAnyDigit) const SizedBox(height: 22),
          ],
          if (hasAnyDigit)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final row in TvRemoteTemplate.numberPadRows) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var index = 0; index < row.length; index++) ...[
                          _digitCell(row[index]),
                          if (index != row.length - 1)
                            const SizedBox(width: 14),
                        ],
                      ],
                    ),
                    if (row != TvRemoteTemplate.numberPadRows.last)
                      const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _digitCell(String? actionId) {
    const size = 64.0;
    if (actionId == null || !widget.codeSet.hasAction(actionId)) {
      return const SizedBox(width: size, height: size);
    }
    final spec = TvRemoteTemplate.specFor(actionId);
    return RemoteButton(
      key: Key('sheet-action-$actionId'),
      label: spec.label,
      semanticLabel: spec.semanticLabel,
      accentColor: widget.accent,
      size: size,
      borderRadius: 20,
      finish: RemoteButtonFinish.glass,
      isBusy: _busyActionId == actionId,
      onPressed: widget.canSend ? () => _send(actionId) : null,
    );
  }
}
