import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/device_category.dart';
import '../../domain/saved_remote.dart';
import 'category_visuals.dart';
import 'glass.dart';
import 'remote_settings_sheet.dart';

/// Shared translucent app bar used by every remote screen: glass fill, back
/// button, favorite/edit actions for saved remotes and the settings button.
class RemoteGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RemoteGlassAppBar({
    super.key,
    required this.title,
    required this.flatMode,
    required this.currentSaved,
    required this.onToggleFavorite,
    required this.onEdit,
  });

  final String title;
  final bool flatMode;
  final SavedRemote? currentSaved;
  final VoidCallback onToggleFavorite;
  final VoidCallback onEdit;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final glassFill = flatMode
        ? (dark ? const Color(0xFF101319) : colors.surfaceContainerLow)
        : (dark
              ? const Color(0xFF0D1118).withValues(alpha: 0.6)
              : Colors.white.withValues(alpha: 0.62));
    final appBarFill = Container(
      decoration: BoxDecoration(
        color: glassFill,
        border: Border(
          bottom: BorderSide(
            color: flatMode
                ? colors.outlineVariant.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: dark ? 0.1 : 0.6),
            width: 0.7,
          ),
        ),
      ),
    );
    final saved = currentSaved;

    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: const BackButton(),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: colors.onSurface,
        ),
      ),
      flexibleSpace: ClipRect(
        child: flatMode
            ? appBarFill
            : BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: appBarFill,
              ),
      ),
      actions: [
        if (saved != null) ...[
          IconButton(
            key: const Key('remote-favorite-button'),
            tooltip: saved.isFavorite
                ? 'Remove from favorites'
                : 'Add to favorites',
            onPressed: onToggleFavorite,
            icon: Icon(
              saved.isFavorite
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              color: saved.isFavorite ? const Color(0xFFF5B942) : null,
            ),
          ),
          IconButton(
            key: const Key('remote-edit-button'),
            tooltip: 'Edit name and room',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_rounded),
          ),
        ],
        IconButton(
          key: const Key('remote-settings-button'),
          tooltip: 'Remote settings',
          onPressed: () => showRemoteSettingsSheet(context),
          icon: const Icon(Icons.tune_rounded),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// Shared device summary card at the top of remote screens.
class RemoteDeviceHeader extends StatelessWidget {
  const RemoteDeviceHeader({
    super.key,
    required this.category,
    required this.displayName,
    required this.subtitle,
    required this.accent,
    required this.isSending,
    this.meta,
    this.heroTag,
    this.heroEnabled = true,
  });

  final DeviceCategory category;
  final String displayName;
  final String subtitle;
  final String? meta;
  final Color accent;
  final bool isSending;
  final Object? heroTag;
  final bool heroEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final emblem = CategoryIconBubble(
      category: category,
      size: 46,
      filled: true,
    );
    final headerEmblem = heroTag == null
        ? emblem
        : HeroMode(
            enabled: heroEnabled,
            child: Hero(
              tag: heroTag!,
              child: Material(type: MaterialType.transparency, child: emblem),
            ),
          );

    return GlassPanel(
      padding: const EdgeInsets.all(13),
      borderRadius: 24,
      blur: 20,
      child: Row(
        children: [
          headerEmblem,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (meta != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          RemoteSendIndicator(
            isSending: isSending,
            accent: accent,
            onAccent: category.onAccent,
          ),
        ],
      ),
    );
  }
}

/// Animated "IR sending" pill shown while a native transmission is in flight.
class RemoteSendIndicator extends StatelessWidget {
  const RemoteSendIndicator({
    super.key,
    required this.isSending,
    required this.accent,
    required this.onAccent,
  });

  final bool isSending;
  final Color accent;
  final Color onAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: isSending
          ? Container(
              key: const Key('remote-sending-indicator'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: onAccent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'IR sending',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: onAccent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(key: ValueKey('remote-sending-idle')),
    );
  }
}

/// Inline error card shown under the IR hardware banner.
class RemoteSendErrorCard extends StatelessWidget {
  const RemoteSendErrorCard({
    super.key,
    required this.message,
    this.showIcon = false,
  });

  final String message;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = Text(
      message,
      style: theme.textTheme.bodySmall?.copyWith(
        color: colors.onErrorContainer,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: showIcon
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 20,
                  color: colors.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Expanded(child: text),
              ],
            )
          : text,
    );
  }
}

/// Note listing controls that are absent from a limited code set.
class RemoteLimitedCodeSetNote extends StatelessWidget {
  const RemoteLimitedCodeSetNote({super.key, required this.missing});

  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return GlassPanel(
      key: const Key('remote-limited-note'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      borderRadius: 18,
      blur: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Not in this code set: ${missing.join(', ')}. Those buttons are hidden.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
