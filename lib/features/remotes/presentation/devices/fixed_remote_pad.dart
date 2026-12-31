import 'package:material_ui/material_ui.dart';

import '../../domain/code_set.dart';
import '../../domain/device_category.dart';
import '../../domain/remote_template.dart';
import '../shared/remote_button.dart';

const Map<String, Color> _lightGlowColors = <String, Color>{
  'colorRed': Color(0xFFFF5A5F),
  'colorGreen': Color(0xFF32D583),
  'colorBlue': Color(0xFF4C8DFF),
  'colorWhite': Color(0xFFF5F7FB),
  'colorOrange': Color(0xFFFF9F43),
  'colorYellow': Color(0xFFFACC15),
  'colorCyan': Color(0xFF22D3EE),
  'colorPurple': Color(0xFFA78BFA),
  'colorPink': Color(0xFFF472B6),
};

/// Data-driven control grid rendered inside the physical remote slab for
/// fixed-action device templates (light, fan, set-top box, projector, speaker,
/// DVD).
class FixedRemotePad extends StatelessWidget {
  const FixedRemotePad({
    super.key,
    required this.codeSet,
    required this.template,
    required this.accentColor,
    required this.canSend,
    required this.sendingActionId,
    required this.onSend,
  });

  final CodeSet codeSet;
  final RemoteTemplate template;
  final Color accentColor;
  final bool canSend;
  final String? sendingActionId;
  final Future<void> Function(String actionId) onSend;

  @override
  Widget build(BuildContext context) {
    final sections = template.sectionsFor(codeSet);
    return LayoutBuilder(
      builder: (context, constraints) {
        final veryCompact = constraints.maxWidth < 270;
        final isLight = template.category == DeviceCategory.light;

        Widget button(
          String actionId, {
          required double size,
          required bool showLabels,
          bool forceEmphasized = false,
          Color? colorOverride,
        }) {
          final spec = template.specFor(actionId);
          final emittingColor = _lightGlowColors[actionId];
          final buttonAccent = emittingColor ?? colorOverride ?? accentColor;
          return RemoteButton(
            key: Key('device-action-$actionId'),
            label: spec.label,
            semanticLabel: spec.semanticLabel,
            icon: spec.icon,
            accentColor: buttonAccent,
            size: size,
            showLabel: showLabels,
            repeatable: spec.repeatable,
            emphasized:
                forceEmphasized ||
                template.emphasizedActions.contains(actionId) ||
                (isLight && emittingColor != null),
            borderRadius: spec.icon == null ? 18 : null,
            finish: RemoteButtonFinish.glass,
            isBusy: !spec.repeatable && sendingActionId == actionId,
            onPressed: canSend ? () => onSend(actionId) : null,
          );
        }

        final children = <Widget>[];
        for (final section in sections) {
          final rows = <Widget>[];
          for (final row in section.rows) {
            final available = row
                .whereType<String>()
                .where(codeSet.hasAction)
                .toList();
            if (available.isEmpty) {
              continue;
            }
            if (section.grid) {
              // Fit the widest grid row inside the slab, so wide layouts such
              // as the 44-key colour grid never overflow narrow phones.
              const spacing = 8.0;
              final fit =
                  ((constraints.maxWidth - row.length * spacing) / row.length)
                      .clamp(38.0, section.buttonSize)
                      .toDouble();
              rows.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final actionId in row) ...[
                        if (actionId != null && codeSet.hasAction(actionId))
                          button(
                            actionId,
                            size: fit,
                            showLabels: section.showLabels,
                          )
                        else
                          SizedBox(width: fit, height: fit),
                        const SizedBox(width: spacing),
                      ],
                    ],
                  ),
                ),
              );
            } else {
              rows.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final actionId in available)
                        button(
                          actionId,
                          size: veryCompact ? 56 : section.buttonSize,
                          showLabels: section.showLabels,
                        ),
                    ],
                  ),
                ),
              );
            }
          }
          if (rows.isEmpty) {
            continue;
          }
          children.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (section.title != null) ...[
                  Text(
                    section.title!.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0x99FFFFFF),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                ...rows,
                const SizedBox(height: 4),
              ],
            ),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, children: children);
      },
    );
  }
}
