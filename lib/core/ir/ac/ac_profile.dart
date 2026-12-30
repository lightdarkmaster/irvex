import '../encoders/midea_ac_encoder.dart';
import '../ir_signal.dart';
import 'ac_state.dart';

/// Brand-specific full-state air-conditioner encoders.
enum AcProfile {
  midea('midea', 'Midea 48-bit');

  const AcProfile(this.id, this.label);

  final String id;
  final String label;

  static AcProfile? tryFromId(String id) {
    for (final profile in values) {
      if (profile.id == id) {
        return profile;
      }
    }
    return null;
  }

  /// Encodes the complete AC state. [previousState] lets protocols with
  /// separate toggle functions (Midea swing/turbo) append the right frames.
  IrSignal encodeState(AcState state, {AcState? previousState}) {
    return switch (this) {
      AcProfile.midea => MideaAcEncoder.encode(
        state,
        previousState: previousState,
      ),
    };
  }

  /// Whether the profile supports sleep and off-timer fields.
  bool get supportsSleep => true;

  /// Whether the profile exposes swing as a toggle function.
  bool get supportsSwing => true;

  /// Whether the profile exposes a turbo toggle.
  bool get supportsTurbo => true;
}
