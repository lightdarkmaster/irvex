import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';

/// Physical finish of a TV remote body.
enum RemoteBodyFinish {
  brushedAluminum,
  matteBlack;

  static RemoteBodyFinish forBrand(String brand) {
    switch (brand.toLowerCase()) {
      case 'samsung':
      case 'philips':
      case 'hisense':
      case 'vizio':
      case 'insignia':
        return RemoteBodyFinish.brushedAluminum;
      default:
        return RemoteBodyFinish.matteBlack;
    }
  }
}

/// Wraps the TV control pad in a physical remote slab: curved metal/rubber
/// body, top-left lighting, bevels, layered shadows, moving shader sheen, IR
/// LED, subtle sensor tilt and a tapered thickness edge.
class TvRemoteSlab extends StatelessWidget {
  const TvRemoteSlab({
    super.key,
    required this.brand,
    required this.accentColor,
    required this.ledBlink,
    required this.flatMode,
    required this.child,
    this.tilt,
    this.shader,
  });

  final String brand;
  final Color accentColor;

  /// Drives the tiny IR LED blink; starts at 0 and runs to 1 per send.
  final Animation<double> ledBlink;

  final bool flatMode;

  /// Null disables tilt and moving reflections (reduced motion / flat mode).
  final ValueListenable<Offset>? tilt;

  /// Compiled fragment shader, or null to use the painted gradient fallback.
  final ui.FragmentShader? shader;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final finish = RemoteBodyFinish.forBrand(brand);
    final painter = TvRemoteBodyPainter(
      brand: brand,
      accentColor: accentColor,
      finish: finish,
      ledBlink: ledBlink,
      tilt: tilt,
      shader: flatMode ? null : shader,
      flatMode: flatMode,
    );

    final slab = RepaintBoundary(
      child: CustomPaint(
        key: const Key('tv-remote-body'),
        painter: painter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s8,
            AppSpacing.s48,
            AppSpacing.s8,
            AppSpacing.s48,
          ),
          child: child,
        ),
      ),
    );

    final motion = tilt;
    if (motion == null) {
      return slab;
    }

    return AnimatedBuilder(
      animation: motion,
      child: slab,
      builder: (context, child) {
        final value = motion.value;
        // Single top-left light source: diagonal tilt moves reflections across
        // the body; perspective keeps the motion subtle.
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0011)
            ..rotateX(-value.dy * 0.032)
            ..rotateY(value.dx * 0.042),
          child: child,
        );
      },
    );
  }
}

/// Paints the remote body and repaints directly from [ledBlink]. Sensor tilt
/// is applied as a cheap GPU transform around the cached body layer instead of
/// repainting the shader, gradients and shadows on every accelerometer sample.
class TvRemoteBodyPainter extends CustomPainter {
  TvRemoteBodyPainter({
    required this.brand,
    required this.accentColor,
    required this.finish,
    required this.ledBlink,
    required this.tilt,
    required this.shader,
    required this.flatMode,
  }) : super(repaint: ledBlink);

  final String brand;
  final Color accentColor;
  final RemoteBodyFinish finish;
  final Animation<double> ledBlink;
  final ValueListenable<Offset>? tilt;
  final ui.FragmentShader? shader;
  final bool flatMode;

  TextPainter? _engraving;

  double get ledIntensity {
    final value = ledBlink.value.clamp(0.0, 1.0);
    if (value <= 0 || value >= 1) {
      return 0;
    }
    final wave = math.sin(value * math.pi * 3);
    return wave * wave;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final w = size.width;
    final h = size.height;
    final body = Rect.fromLTWH(6, 2, w - 12, h - 30);
    final radius = math.min(46.0, w * 0.13);
    final bodyRRect = RRect.fromRectAndRadius(body, Radius.circular(radius));
    final tiltValue = tilt?.value ?? Offset.zero;
    final blink = ledIntensity.clamp(0.0, 1.0);

    if (flatMode) {
      _paintFlat(canvas, body, bodyRRect, radius, blink, w, h);
      return;
    }

    // Ambient accent bounce behind the device, kept subtle.
    final ambientPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.1)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 24);
    canvas.drawRRect(
      bodyRRect.inflate(2).shift(const Offset(0, 12)),
      ambientPaint,
    );

    // Layered drop shadows toward the bottom-right of the top-left light.
    final farShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.62)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16);
    canvas.drawRRect(bodyRRect.shift(const Offset(0, 13)), farShadow);
    final nearShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.56)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawRRect(bodyRRect.shift(const Offset(0, 5)), nearShadow);

    // Tapered side wall gives the slab visible thickness at the bottom edge.
    final wallRRect = RRect.fromRectAndRadius(
      body.shift(const Offset(0, 5)),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      wallRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          wallRRect.outerRect.topLeft,
          wallRRect.outerRect.bottomRight,
          finish == RemoteBodyFinish.brushedAluminum
              ? const [Color(0xFF3A414C), Color(0xFF14171D), Color(0xFF040506)]
              : const [Color(0xFF202227), Color(0xFF0B0C0F), Color(0xFF020203)],
          const [0.0, 0.55, 1.0],
        ),
    );

    final bodyColors = finish == RemoteBodyFinish.brushedAluminum
        ? const [
            Color(0xFF646C79),
            Color(0xFF3B424D),
            Color(0xFF1B1F26),
            Color(0xFF111419),
          ]
        : const [
            Color(0xFF2D2F35),
            Color(0xFF181A1F),
            Color(0xFF0B0C0F),
            Color(0xFF070809),
          ];
    final facePaint = Paint()
      ..shader = ui.Gradient.linear(
        body.topLeft + Offset(body.width * 0.1, 0),
        body.bottomRight - Offset(body.width * 0.1, 0),
        bodyColors,
        const [0.0, 0.3, 0.72, 1.0],
      );
    canvas.drawRRect(bodyRRect, facePaint);

    canvas.save();
    canvas.clipRRect(bodyRRect);

    // Broad top-left convex bloom.
    canvas.drawRect(
      body,
      Paint()
        ..shader = ui.Gradient.radial(
          body.topLeft + Offset(body.width * 0.26, body.height * 0.11),
          math.max(body.width, body.height) * 0.72,
          [
            Colors.white.withValues(
              alpha: finish == RemoteBodyFinish.brushedAluminum ? 0.2 : 0.11,
            ),
            Colors.white.withValues(alpha: 0.03),
            Colors.transparent,
          ],
          const [0.0, 0.42, 1.0],
        ),
    );

    // Brushed grain / matte sheen from the fragment shader, or a painted
    // diagonal fallback while the shader loads or on unsupported hosts.
    final fragmentShader = shader;
    if (fragmentShader != null) {
      fragmentShader
        ..setFloat(0, w)
        ..setFloat(1, h)
        ..setFloat(2, tiltValue.dx)
        ..setFloat(3, tiltValue.dy)
        ..setFloat(4, finish == RemoteBodyFinish.matteBlack ? 1 : 0)
        ..setFloat(5, 1);
      canvas.drawRect(
        body,
        Paint()
          ..shader = fragmentShader
          ..blendMode = BlendMode.plus,
      );
    } else {
      final sweep = ui.Gradient.linear(
        body.topLeft +
            Offset(
              body.width * (0.16 + tiltValue.dx * 0.12),
              body.height * (0.04 + tiltValue.dy * 0.04),
            ),
        body.bottomRight,
        [
          Colors.white.withValues(
            alpha: finish == RemoteBodyFinish.brushedAluminum ? 0.15 : 0.075,
          ),
          Colors.transparent,
          Colors.white.withValues(alpha: 0.025),
        ],
        const [0.0, 0.42, 1.0],
      );
      canvas.drawRect(
        body,
        Paint()
          ..shader = sweep
          ..blendMode = BlendMode.plus,
      );
    }

    // Soft darkening at the lower corners away from the light.
    canvas.drawRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(body.center, body.bottomRight, [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.32),
        ]),
    );
    canvas.restore();

    // Outer bevel rim: bright top-left, dark bottom-right.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..shader = ui.Gradient.linear(
        body.topLeft,
        body.bottomRight,
        [
          Colors.white.withValues(
            alpha: finish == RemoteBodyFinish.brushedAluminum ? 0.56 : 0.38,
          ),
          Colors.white.withValues(alpha: 0.06),
          Colors.black.withValues(alpha: 0.74),
        ],
        const [0.0, 0.46, 1.0],
      );
    canvas.drawRRect(bodyRRect, rimPaint);
    canvas.drawRRect(
      bodyRRect.deflate(2.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = Colors.white.withValues(alpha: 0.055),
    );

    _paintLed(canvas, Offset(w / 2, 17), blink, flat: false);
    _paintEngraving(canvas, size, flat: false);
  }

  void _paintFlat(
    Canvas canvas,
    Rect body,
    RRect bodyRRect,
    double radius,
    double blink,
    double w,
    double h,
  ) {
    final fill = finish == RemoteBodyFinish.brushedAluminum
        ? const Color(0xFF1B1F26)
        : const Color(0xFF121419);
    canvas.drawRRect(bodyRRect, Paint()..color = fill);
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.14),
    );
    _paintLed(canvas, Offset(w / 2, 17), blink, flat: true);
    _paintEngraving(canvas, Size(w, h), flat: true);
  }

  void _paintLed(
    Canvas canvas,
    Offset center,
    double blink, {
    required bool flat,
  }) {
    final lensRadius = 3.2;
    if (!flat && blink > 0.01) {
      canvas.drawCircle(
        center,
        11 + blink * 8,
        Paint()
          ..color = Color.lerp(
            accentColor,
            const Color(0xFFFF4A3A),
            0.45,
          )!.withValues(alpha: 0.55 * blink)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    canvas.drawCircle(center, 6.2, Paint()..color = const Color(0xFF040506));
    canvas.drawCircle(
      center,
      6.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: blink > 0.01 ? 0.28 : 0.11),
    );
    final lensColors = blink > 0.01
        ? [
            Color.lerp(const Color(0xFF3B1218), accentColor, blink)!,
            const Color(0xFFFFE7DC),
          ]
        : const [Color(0xFF3A1B20), Color(0xFF160A0C)];
    canvas.drawCircle(
      center,
      lensRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          center - const Offset(1.0, 1.1),
          4.4,
          lensColors,
        ),
    );
    if (!flat) {
      canvas.drawCircle(
        center - const Offset(1.0, 1.1),
        0.9,
        Paint()
          ..color = Colors.white.withValues(alpha: blink > 0.01 ? 0.85 : 0.34),
      );
    }
  }

  void _paintEngraving(Canvas canvas, Size size, {required bool flat}) {
    final painter = _engraving ??= TextPainter(
      text: TextSpan(
        text: '${brand.toUpperCase()}  ·  IR',
        style: AppTypography.overline.copyWith(
          color: Colors.white.withValues(
            alpha: flat
                ? 0.42
                : (finish == RemoteBodyFinish.brushedAluminum ? 0.5 : 0.36),
          ),
          fontWeight: FontWeight.w600,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    painter.layout(maxWidth: size.width - AppSpacing.s32);
    painter.paint(canvas, Offset((size.width - painter.width) / 2, 26.5));
  }

  @override
  bool shouldRepaint(covariant TvRemoteBodyPainter oldDelegate) {
    return oldDelegate.brand != brand ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.finish != finish ||
        oldDelegate.ledBlink != ledBlink ||
        oldDelegate.shader != shader ||
        oldDelegate.flatMode != flatMode;
  }
}
