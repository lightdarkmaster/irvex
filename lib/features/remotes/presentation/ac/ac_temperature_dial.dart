import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/ac/ac_state.dart';
import '../shared/remote_button.dart';

/// Rotating temperature dial with discrete +/- buttons for accessibility.
class TemperatureDial extends StatefulWidget {
  const TemperatureDial({
    super.key,
    required this.temperatureC,
    required this.accentColor,
    required this.enabled,
    required this.flatMode,
    required this.onChanged,
    required this.onChangeEnd,
    required this.onStepDown,
    required this.onStepUp,
    this.stepDownKey,
    this.stepUpKey,
  });

  final int temperatureC;
  final Color accentColor;
  final bool enabled;
  final bool flatMode;
  final ValueChanged<int> onChanged;
  final VoidCallback onChangeEnd;
  final VoidCallback onStepDown;
  final VoidCallback onStepUp;
  final Key? stepDownKey;
  final Key? stepUpKey;

  static const double size = 176;
  static const double startAngle = -225 * math.pi / 180; // -225°
  static const double sweepAngle = 270 * math.pi / 180; // 270°

  @override
  State<TemperatureDial> createState() => _TemperatureDialState();
}

class _TemperatureDialState extends State<TemperatureDial> {
  bool _dragging = false;

  int _temperatureFor(Offset local) {
    final center = const Offset(
      TemperatureDial.size / 2,
      TemperatureDial.size / 2,
    );
    final vector = local - center;
    var angle = math.atan2(vector.dy, vector.dx);
    var delta = (angle - TemperatureDial.startAngle) % (2 * math.pi);
    double t;
    if (delta <= TemperatureDial.sweepAngle) {
      t = delta / TemperatureDial.sweepAngle;
    } else {
      // In the open gap at the bottom: snap to the nearest end.
      final toEnd = delta - TemperatureDial.sweepAngle;
      final toStart = 2 * math.pi - delta;
      t = toEnd < toStart ? 1.0 : 0.0;
    }
    t = t.clamp(0.0, 1.0);
    return (AcState.minTemperatureC +
            (t * (AcState.maxTemperatureC - AcState.minTemperatureC)).round())
        .clamp(AcState.minTemperatureC, AcState.maxTemperatureC);
  }

  void _updateFromLocal(Offset local) {
    if (!widget.enabled) {
      return;
    }
    final temperature = _temperatureFor(local);
    if (temperature != widget.temperatureC) {
      HapticFeedback.selectionClick();
      widget.onChanged(temperature);
    }
  }

  void _endDrag() {
    if (_dragging) {
      _dragging = false;
      if (widget.enabled) {
        widget.onChangeEnd();
      }
    }
  }

  void _stepBy(int delta) {
    if (!widget.enabled) {
      return;
    }
    final next = (widget.temperatureC + delta).clamp(
      AcState.minTemperatureC,
      AcState.maxTemperatureC,
    );
    if (next == widget.temperatureC) {
      return;
    }
    widget.onChanged(next);
    // The parent commits after the previewed value has been laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChangeEnd());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      slider: true,
      enabled: widget.enabled,
      label: 'Temperature',
      value: '${widget.temperatureC} degrees Celsius',
      increasedValue:
          '${(widget.temperatureC + 1).clamp(AcState.minTemperatureC, AcState.maxTemperatureC)} degrees Celsius',
      decreasedValue:
          '${(widget.temperatureC - 1).clamp(AcState.minTemperatureC, AcState.maxTemperatureC)} degrees Celsius',
      onIncrease: widget.enabled ? () => _stepBy(1) : null,
      onDecrease: widget.enabled ? () => _stepBy(-1) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RemoteButton(
                key: widget.stepDownKey,
                label: 'Temp −',
                semanticLabel: 'Decrease temperature',
                icon: Icons.remove_rounded,
                accentColor: widget.accentColor,
                size: 48,
                showLabel: false,
                onPressed: widget.enabled
                    ? () async {
                        _stepBy(-1);
                      }
                    : null,
              ),
              const SizedBox(width: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  _dragging = true;
                  _updateFromLocal(details.localPosition);
                },
                onTapUp: (_) => _endDrag(),
                onTapCancel: _endDrag,
                onPanStart: (details) {
                  _dragging = true;
                  _updateFromLocal(details.localPosition);
                },
                onPanUpdate: (details) =>
                    _updateFromLocal(details.localPosition),
                onPanEnd: (_) => _endDrag(),
                onPanCancel: _endDrag,
                child: RepaintBoundary(
                  child: SizedBox(
                    width: TemperatureDial.size,
                    height: TemperatureDial.size,
                    child: CustomPaint(
                      painter: _TemperatureDialPainter(
                        temperatureC: widget.temperatureC,
                        accentColor: widget.accentColor,
                        flatMode: widget.flatMode,
                        enabled: widget.enabled,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${widget.temperatureC}°',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.5,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'TARGET',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.52),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              RemoteButton(
                key: widget.stepUpKey,
                label: 'Temp +',
                semanticLabel: 'Increase temperature',
                icon: Icons.add_rounded,
                accentColor: widget.accentColor,
                size: 48,
                showLabel: false,
                onPressed: widget.enabled
                    ? () async {
                        _stepBy(1);
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Drag around the dial',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '17–30 °C',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _TemperatureDialPainter extends CustomPainter {
  _TemperatureDialPainter({
    required this.temperatureC,
    required this.accentColor,
    required this.flatMode,
    required this.enabled,
  });

  final int temperatureC;
  final Color accentColor;
  final bool flatMode;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (!flatMode) {
      canvas.drawCircle(
        center + const Offset(0, 10),
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      );
      canvas.drawCircle(
        center + const Offset(0, 4),
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // Physical dial body.
    final bodyPaint = Paint()
      ..shader = flatMode
          ? null
          : ui.Gradient.linear(
              rect.topLeft,
              rect.bottomRight,
              const [Color(0xFF3C4451), Color(0xFF1A1F27), Color(0xFF0A0D12)],
              const [0.0, 0.55, 1.0],
            )
      ..color = flatMode ? const Color(0xFF171C23) : const Color(0xFF11151B);
    canvas.drawCircle(center, radius, bodyPaint);

    // Inner glass face.
    final faceRadius = radius - 22;
    canvas.drawCircle(
      center,
      faceRadius,
      Paint()
        ..shader = flatMode
            ? null
            : ui.Gradient.radial(
                center - Offset(faceRadius * 0.35, faceRadius * 0.4),
                faceRadius * 1.3,
                const [Color(0xFF1D3040), Color(0xFF0B1722), Color(0xFF050B11)],
                const [0.0, 0.58, 1.0],
              )
        ..color = flatMode ? const Color(0xFF0D131A) : const Color(0xFF0B1722),
    );
    if (!flatMode) {
      canvas.drawCircle(
        center,
        faceRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.1),
      );
    }

    // Tick marks around the 270° sweep.
    final selectedT =
        ((temperatureC - AcState.minTemperatureC) /
                (AcState.maxTemperatureC - AcState.minTemperatureC))
            .clamp(0.0, 1.0);
    final selectedAngle =
        TemperatureDial.startAngle + selectedT * TemperatureDial.sweepAngle;
    for (var i = 0; i <= 13; i++) {
      final t = i / 13;
      final angle = TemperatureDial.startAngle + t * TemperatureDial.sweepAngle;
      final outer =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 7);
      final inner =
          center +
          Offset(math.cos(angle), math.sin(angle)) *
              (radius - (i.isEven ? 17 : 13));
      final isSelected = (t - selectedT).abs() < 0.02;
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = isSelected ? 3.2 : 1.6
          ..color = isSelected
              ? accentColor
              : Colors.white.withValues(alpha: enabled ? 0.36 : 0.2),
      );
    }

    // Accent progress arc, drawn with a gradient from cool to warm accent.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.2
      ..shader = ui.Gradient.sweep(
        center,
        [
          accentColor.withValues(alpha: 0.25),
          accentColor,
          const Color(0xFFFFB36B),
        ],
        const [0.0, 0.55, 0.8],
        TileMode.clamp,
        TemperatureDial.startAngle,
        TemperatureDial.startAngle + TemperatureDial.sweepAngle,
      );
    // Canvas arc angles are measured clockwise from 3 o'clock, matching atan2.
    canvas.drawArc(
      rect,
      TemperatureDial.startAngle,
      selectedT * TemperatureDial.sweepAngle,
      false,
      arcPaint,
    );

    // Knob at the selected temperature.
    final knobCenter =
        center +
        Offset(math.cos(selectedAngle), math.sin(selectedAngle)) *
            (radius - 22);
    if (!flatMode) {
      canvas.drawCircle(
        knobCenter + const Offset(0, 3),
        13,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawCircle(
      knobCenter,
      12,
      Paint()
        ..shader = flatMode
            ? null
            : ui.Gradient.radial(
                knobCenter - const Offset(3, 4),
                18,
                [
                  Colors.white,
                  Color.lerp(accentColor, Colors.white, 0.35)!,
                  accentColor,
                ],
                const [0.0, 0.45, 1.0],
              )
        ..color = flatMode ? accentColor : accentColor,
    );
    canvas.drawCircle(
      knobCenter,
      12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      knobCenter,
      3.2,
      Paint()..color = Colors.white.withValues(alpha: 0.7),
    );

    if (!flatMode) {
      // Top-left rim highlight.
      canvas.drawArc(
        rect,
        math.pi * 0.82,
        math.pi * 0.52,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.32),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TemperatureDialPainter oldDelegate) {
    return oldDelegate.temperatureC != temperatureC ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.enabled != enabled;
  }
}
