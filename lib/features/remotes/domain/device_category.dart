import 'package:material_ui/material_ui.dart';

/// Device categories shown on the home "Add remote" flow.
///
/// Each category owns one accent colour used consistently across its card,
/// setup chrome, test screen and remote controls.
enum DeviceCategory {
  tv(
    id: 'tv',
    label: 'TV',
    shortLabel: 'TV',
    description: 'Televisions & smart TVs',
    icon: Icons.tv_rounded,
    accent: Color(0xFFFF7A45),
  ),
  airConditioner(
    id: 'air_conditioner',
    label: 'Air Conditioner',
    shortLabel: 'Aircon',
    description: 'Split & window air conditioners',
    icon: Icons.ac_unit_rounded,
    accent: Color(0xFF38BDF8),
  ),
  light(
    id: 'light',
    label: 'Light / LED',
    shortLabel: 'Light',
    description: 'Bulbs & LED strips',
    icon: Icons.lightbulb_rounded,
    accent: Color(0xFFFACC15),
  ),
  fan(
    id: 'fan',
    label: 'Fan',
    shortLabel: 'Fan',
    description: 'Ceiling & pedestal fans',
    icon: Icons.wind_power_rounded,
    accent: Color(0xFF34D399),
  ),
  setTopBox(
    id: 'set_top_box',
    label: 'Set-top Box',
    shortLabel: 'Set-top',
    description: 'Cable, satellite & streaming boxes',
    icon: Icons.settings_input_hdmi_rounded,
    accent: Color(0xFFA78BFA),
  ),
  projector(
    id: 'projector',
    label: 'Projector',
    shortLabel: 'Projector',
    description: 'Home cinema & office projectors',
    icon: Icons.videocam_rounded,
    accent: Color(0xFF60A5FA),
  ),
  speaker(
    id: 'speaker',
    label: 'Speaker / Soundbar',
    shortLabel: 'Speaker',
    description: 'Speakers, receivers & soundbars',
    icon: Icons.speaker_rounded,
    accent: Color(0xFFF472B6),
  ),
  dvd(
    id: 'dvd',
    label: 'DVD Player',
    shortLabel: 'DVD',
    description: 'DVD & Blu-ray players',
    icon: Icons.album_rounded,
    accent: Color(0xFFF87171),
  ),
  custom(
    id: 'custom',
    label: 'Other',
    shortLabel: 'Other',
    description: 'Custom remote from a blank grid',
    icon: Icons.widgets_rounded,
    accent: Color(0xFF94A3B8),
  );

  const DeviceCategory({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.icon,
    required this.accent,
  });

  /// Stable ID shared with the code database manifest.
  final String id;
  final String label;
  final String shortLabel;
  final String description;
  final IconData icon;
  final Color accent;

  /// A readable foreground colour on top of [accent].
  Color get onAccent =>
      ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
      ? Colors.white
      : const Color(0xFF11141B);

  static DeviceCategory? tryFromId(String id) {
    for (final category in values) {
      if (category.id == id) {
        return category;
      }
    }
    return null;
  }
}
