import 'package:material_ui/material_ui.dart';

import '../../domain/code_set.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/remote_button.dart';
import 'rocker_switch.dart';
import 'tv_dpad.dart';

export 'rocker_switch.dart';
export 'tv_dpad.dart';

/// Data-driven TV control pad for the redesigned physical remote.
///
/// Top utility buttons, metal D-pad, volume/channel rockers and bottom
/// navigation are all built from [TvRemoteTemplate] plus the selected
/// [CodeSet]. Missing actions are omitted or disabled.
class TvRemotePad extends StatelessWidget {
  const TvRemotePad({
    super.key,
    required this.codeSet,
    required this.accentColor,
    required this.canSend,
    required this.sendingActionId,
    required this.sheetActions,
    required this.onSend,
    required this.onMore,
  });

  final CodeSet codeSet;
  final Color accentColor;
  final bool canSend;
  final String? sendingActionId;
  final List<String> sheetActions;
  final Future<void> Function(String actionId) onSend;
  final Future<void> Function() onMore;

  @override
  Widget build(BuildContext context) {
    final topActions = <String>[
      for (final id in TvRemoteTemplate.topRow)
        if (codeSet.hasAction(id)) id,
    ];
    final navActions = <String>[
      for (final id in TvRemoteTemplate.navRow)
        if (codeSet.hasAction(id)) id,
    ];
    final hasDpad = TvRemoteTemplate.hasDpad(codeSet);
    final hasVolume = TvRemoteTemplate.hasVolume(codeSet);
    final hasChannel = TvRemoteTemplate.hasChannel(codeSet);

    return LayoutBuilder(
      builder: (context, constraints) {
        // The slab is capped at 360 dp and has 14 dp inner padding, so the
        // inner width is at most 332 dp. Two compact sizes keep the D-pad
        // cluster and every target >= 48 dp inside 320 dp phones.
        final veryCompact = constraints.maxWidth < 285;
        final topSize = veryCompact ? 64.0 : 72.0;
        final navSize = veryCompact ? 56.0 : 64.0;
        final sideWidth = veryCompact ? 48.0 : 54.0;
        final rockerHeight = veryCompact ? 108.0 : 126.0;
        final dpadSize = veryCompact ? 156.0 : 174.0;
        final rowGap = veryCompact ? 10.0 : 14.0;
        final columnGap = veryCompact ? 4.0 : 8.0;

        Widget rockerFor({
          required String title,
          required String upAction,
          required String downAction,
        }) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0x99FFFFFF),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  height: 1,
                ),
              ),
              const SizedBox(height: 7),
              RockerSwitch(
                width: sideWidth,
                height: rockerHeight,
                accentColor: accentColor,
                canSend: canSend,
                upActionId: upAction,
                downActionId: downAction,
                onUp: codeSet.hasAction(upAction)
                    ? () => onSend(upAction)
                    : null,
                onDown: codeSet.hasAction(downAction)
                    ? () => onSend(downAction)
                    : null,
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (topActions.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: rowGap,
                runSpacing: 10,
                children: [
                  for (final actionId in topActions)
                    _topOrNavButton(
                      actionId,
                      size: topSize,
                      emphasized: actionId == TvActions.power,
                      finish: actionId == TvActions.power
                          ? RemoteButtonFinish.glass
                          : RemoteButtonFinish.glass,
                    ),
                ],
              ),
            if (topActions.isNotEmpty) const SizedBox(height: 16),
            if (hasDpad)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasVolume) ...[
                    rockerFor(
                      title: 'VOL',
                      upAction: TvActions.volumeUp,
                      downAction: TvActions.volumeDown,
                    ),
                    SizedBox(width: columnGap + 2),
                  ],
                  MetallicDpad(
                    size: dpadSize,
                    accentColor: accentColor,
                    canSend: canSend,
                    onUp: codeSet.hasAction(TvActions.dpadUp)
                        ? () => onSend(TvActions.dpadUp)
                        : null,
                    onDown: codeSet.hasAction(TvActions.dpadDown)
                        ? () => onSend(TvActions.dpadDown)
                        : null,
                    onLeft: codeSet.hasAction(TvActions.dpadLeft)
                        ? () => onSend(TvActions.dpadLeft)
                        : null,
                    onRight: codeSet.hasAction(TvActions.dpadRight)
                        ? () => onSend(TvActions.dpadRight)
                        : null,
                    onOk: codeSet.hasAction(TvActions.ok)
                        ? () => onSend(TvActions.ok)
                        : null,
                  ),
                  if (hasChannel) ...[
                    SizedBox(width: columnGap + 2),
                    rockerFor(
                      title: 'CH',
                      upAction: TvActions.channelUp,
                      downAction: TvActions.channelDown,
                    ),
                  ],
                ],
              )
            else if (hasVolume || hasChannel)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasVolume)
                    rockerFor(
                      title: 'VOL',
                      upAction: TvActions.volumeUp,
                      downAction: TvActions.volumeDown,
                    ),
                  if (hasVolume && hasChannel) const SizedBox(width: 42),
                  if (hasChannel)
                    rockerFor(
                      title: 'CH',
                      upAction: TvActions.channelUp,
                      downAction: TvActions.channelDown,
                    ),
                ],
              ),
            if (navActions.isNotEmpty || sheetActions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: rowGap,
                runSpacing: 10,
                children: [
                  for (final actionId in navActions)
                    _topOrNavButton(
                      actionId,
                      size: navSize,
                      emphasized: false,
                      finish: RemoteButtonFinish.rubber,
                    ),
                  if (sheetActions.isNotEmpty)
                    RemoteButton(
                      key: const Key('tv-more-button'),
                      label: 'More',
                      semanticLabel: 'More controls',
                      icon: Icons.more_horiz_rounded,
                      accentColor: accentColor,
                      size: navSize,
                      showLabel: true,
                      finish: RemoteButtonFinish.glass,
                      onPressed: onMore,
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _topOrNavButton(
    String actionId, {
    required double size,
    required bool emphasized,
    required RemoteButtonFinish finish,
  }) {
    final spec = TvRemoteTemplate.specFor(actionId);
    final isSending = sendingActionId == actionId;
    return RemoteButton(
      key: Key('tv-action-$actionId'),
      label: spec.label,
      semanticLabel: spec.semanticLabel,
      icon: spec.icon,
      accentColor: accentColor,
      size: size,
      showLabel: true,
      repeatable: spec.repeatable,
      emphasized: emphasized,
      finish: finish,
      borderRadius: spec.icon == null ? 20 : null,
      isBusy: !spec.repeatable && isSending,
      onPressed: canSend ? () => onSend(actionId) : null,
    );
  }
}
