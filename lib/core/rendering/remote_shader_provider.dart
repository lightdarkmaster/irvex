import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Loads the compiled brushed-metal / glass sheen fragment shader.
///
/// Returns null when shaders are unavailable (for example on an unsupported
/// test host). Callers fall back to painted gradients, so the remote remains
/// usable even without the shader.
final remoteBodyShaderProvider = FutureProvider<ui.FragmentShader?>((
  ref,
) async {
  try {
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/remote_body.frag',
    );
    return program.fragmentShader();
  } catch (_) {
    return null;
  }
}, retry: (retryCount, error) => null);
