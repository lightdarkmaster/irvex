import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/ac/ac_state.dart';

/// Glossy LCD-style display of the complete AC state.
class AcLcdDisplay extends StatelessWidget {
  const AcLcdDisplay({
    super.key,
    required this.state,
    required this.accentColor,
    required this.flatMode,
  });

  final AcState state;
  final Color accentColor;
  final bool flatMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = Container(
      key: const Key('ac-lcd'),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.9,
        ),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: flatMode
              ? const [Color(0xFF0B1A20), Color(0xFF0B1A20)]
              : const [Color(0xFF12303A), Color(0xFF0A1B22), Color(0xFF061116)],
        ),
        boxShadow: flatMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: flatMode ? null : _LcdGlossPainter(accentColor: accentColor),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: state.power
                          ? accentColor.withValues(alpha: 0.24)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: state.power
                                ? const Color(0xFF7CFFCB)
                                : Colors.white.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          state.power ? 'ON' : 'OFF',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    state.mode.label.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${state.temperatureC}°',
                        key: const Key('ac-lcd-temperature'),
                        style: theme.textTheme.displayMedium?.copyWith(
                          color: const Color(0xFFE9FBFF),
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                          height: 0.95,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      state.fan.label,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  _LcdTag(
                    label: 'Swing',
                    active: state.swing,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: state.timerHours == 0
                        ? 'Timer off'
                        : 'Timer ${state.timerHours}h',
                    active: state.timerHours > 0,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: 'Sleep',
                    active: state.sleep,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: 'Turbo',
                    active: state.turbo,
                    accentColor: accentColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return display;
  }
}

class _LcdTag extends StatelessWidget {
  const _LcdTag({
    required this.label,
    required this.active,
    required this.accentColor,
  });

  final String label;
  final bool active;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: active
            ? accentColor.withValues(alpha: 0.26)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: active
              ? accentColor.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.09),
          width: 0.7,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: active ? 0.96 : 0.46),
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LcdGlossPainter extends CustomPainter {
  _LcdGlossPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Glossy curved reflection, lit from the top-left.
    final gloss = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.72, 0)
      ..quadraticBezierTo(
        size.width * 0.46,
        size.height * 0.62,
        0,
        size.height * 0.82,
      )
      ..close();
    canvas.drawPath(
      gloss,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width * 0.7, size.height * 0.8),
          [
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.015),
          ],
        ),
    );
    // Subtle accent glow from the lower-right edge.
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.95),
      size.shortestSide * 0.55,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.92, size.height * 0.95),
          size.shortestSide * 0.55,
          [accentColor.withValues(alpha: 0.18), Colors.transparent],
        ),
    );
    // Faint scanline highlight across the top edge.
    canvas.drawLine(
      Offset(10, 1.4),
      Offset(size.width - 10, 1.4),
      Paint()
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.24),
    );
  }

  @override
  bool shouldRepaint(covariant _LcdGlossPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
