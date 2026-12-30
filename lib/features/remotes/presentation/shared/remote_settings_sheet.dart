import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/settings/ui_settings.dart';
import 'glass.dart';

/// Opens the glass settings sheet for reduced motion and flat low-power mode.
Future<void> showRemoteSettingsSheet(BuildContext context) {
  return showGlassSheet<void>(
    context: context,
    builder: (_) => const RemoteSettingsSheet(),
  );
}

/// Settings for the redesigned remote experience.
class RemoteSettingsSheet extends ConsumerWidget {
  const RemoteSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(uiSettingsProvider);
    final controller = ref.read(uiSettingsProvider.notifier);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget toggleTile({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) {
      return Material(
        color: Color.alphaBlend(
          colors.surfaceContainerHigh.withValues(alpha: 0.55),
          Colors.transparent,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          key: key,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 2,
          ),
          secondary: Icon(icon, color: colors.onSurfaceVariant),
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          value: value,
          onChanged: onChanged,
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, 22 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Remote feel',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tune motion and visual effects. IR commands are sent the same way in every mode.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          toggleTile(
            key: const Key('setting-reduce-motion'),
            icon: Icons.motion_photos_off_rounded,
            title: 'Reduce motion',
            subtitle: 'Disables spring presses, tilt reflections and staggered entrances.',
            value: settings.reduceMotion,
            onChanged: controller.setReduceMotion,
          ),
          const SizedBox(height: 10),
          toggleTile(
            key: const Key('setting-flat-mode'),
            icon: Icons.bolt_rounded,
            title: 'Flat low-power mode',
            subtitle: 'No blur, shaders, glows, bevels or shadows. Fastest and lowest power.',
            value: settings.flatMode,
            onChanged: controller.setFlatMode,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const Key('settings-done'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}
