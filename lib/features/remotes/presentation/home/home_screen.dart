import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/theme_mode_provider.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../../backup/presentation/backup_screen.dart';
import '../../../ir_test/presentation/ir_test_screen.dart';
import '../../../macros/presentation/macros_screen.dart';
import '../../application/code_catalog_providers.dart';
import '../../application/saved_remotes_controller.dart';
import '../../application/setup_controller.dart';
import '../../domain/code_catalog.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../custom/custom_remote_screens.dart';
import '../remote_destination.dart';
import '../setup/category_screen.dart';
import '../shared/category_visuals.dart';
import '../shared/remote_page_route.dart';
import '../shared/status_views.dart';

/// Home: large "Add remote" button, favorites, and saved remote cards grouped
/// by room.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final catalogAsync = ref.watch(codeCatalogProvider);
    final remotesAsync = ref.watch(savedRemotesProvider);
    final themeMode = ref.watch(themeModeProvider);

    Widget body;
    if (catalogAsync.isLoading || remotesAsync.isLoading) {
      body = const FriendlyLoadingView(message: 'Loading your remotes…');
    } else if (catalogAsync.hasError || remotesAsync.hasError) {
      body = FriendlyErrorView(
        title: 'Couldn’t load your remotes',
        message: 'The local code library or saved remotes could not be loaded. Check the bundled sample catalog or try again.',
        onRetry: () {
          ref.invalidate(codeCatalogProvider);
          ref.invalidate(savedRemotesProvider);
        },
      );
    } else {
      body = _HomeContent(
        catalog: catalogAsync.requireValue,
        remotes: remotesAsync.requireValue,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primary, colors.tertiary],
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                Icons.settings_remote_rounded,
                size: 20,
                color: colors.onPrimary,
              ),
            ),
            const SizedBox(width: 10),
            const Text('IRVEX'),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('theme-mode-toggle'),
            tooltip: themeMode == ThemeMode.dark
                ? 'Switch to light theme'
                : 'Switch to dark theme',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              themeMode == ThemeMode.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          IconButton(
            key: const Key('open-ir-test'),
            tooltip: 'IR hardware test',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const IrTestScreen()),
              );
            },
            icon: const Icon(Icons.sensors_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent({required this.catalog, required this.remotes});

  final CodeCatalog catalog;
  final List<SavedRemote> remotes;

  void _startAddRemote(BuildContext context, WidgetRef ref) {
    ref.read(setupControllerProvider.notifier).reset();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const CategoryScreen()));
  }

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    SavedRemote remote,
  ) async {
    try {
      await ref.read(savedRemotesProvider.notifier).toggleFavorite(remote.id);
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Couldn’t update favorites: $error')),
      );
    }
  }

  void _openRemote(
    BuildContext context,
    WidgetRef ref,
    SavedRemote remote,
    Object heroTag,
  ) {
    final reduceMotion = ref.read(uiSettingsProvider).reduceMotion;
    if (remote.isCustom) {
      Navigator.of(context).push(
        RemotePageRoute<void>(
          reduceMotion: reduceMotion,
          builder: (_) => CustomRemoteScreen(savedRemote: remote),
        ),
      );
      return;
    }
    final codeSet = catalog.codeSetById(remote.codeSetId);
    if (codeSet == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This remote’s code set is not in the local database any more.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      RemotePageRoute<void>(
        reduceMotion: reduceMotion,
        builder: (_) => buildRemoteScreenFor(
          codeSet: codeSet,
          savedRemote: remote,
          heroTag: heroTag,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final favorites = remotes.where((remote) => remote.isFavorite).toList();
    final grouped = <String, List<SavedRemote>>{};
    for (final remote in remotes) {
      grouped.putIfAbsent(remote.room, () => <SavedRemote>[]).add(remote);
    }
    final extraRooms =
        grouped.keys.where((room) => !roomPresets.contains(room)).toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final orderedRooms = <String>[
      for (final room in roomPresets)
        if (grouped.containsKey(room)) room,
      ...extraRooms,
    ];

    final children = <Widget>[
      Text(
        'My remotes',
        style: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        remotes.isEmpty
            ? 'Your smart-home remotes live here, grouped by room.'
            : '${remotes.length} ${remotes.length == 1 ? 'remote' : 'remotes'} across ${orderedRooms.length} ${orderedRooms.length == 1 ? 'room' : 'rooms'} · tap a card to open it.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
          height: 1.4,
        ),
      ),
      const SizedBox(height: 18),
      SizedBox(
        height: 58,
        width: double.infinity,
        child: FilledButton.icon(
          key: const Key('add-remote-button'),
          onPressed: () => _startAddRemote(context, ref),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
            ),
          ),
          icon: const Icon(Icons.add_rounded, size: 25),
          label: const Text('Add remote'),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('open-macros'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MacrosScreen()),
              ),
              icon: const Icon(Icons.auto_awesome_motion_rounded, size: 19),
              label: const Text('Macros'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('open-backup'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
              ),
              icon: const Icon(Icons.inventory_2_outlined, size: 19),
              label: const Text('Backup'),
            ),
          ),
        ],
      ),
    ];

    if (remotes.isEmpty) {
      children.add(
        FriendlyEmptyView(
          key: const Key('home-empty-state'),
          icon: Icons.settings_remote_rounded,
          iconColor: colors.primary,
          title: 'No remotes yet',
          message: 'Tap the big Add remote button to pick a device, test real code sets, and save your first remote to a room.',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 34),
        ),
      );
    } else {
      if (favorites.isNotEmpty) {
        children
          ..add(const SizedBox(height: 24))
          ..add(
            const _SectionHeader(
              icon: Icons.star_rounded,
              iconColor: Color(0xFFF5B942),
              title: 'Favorites',
            ),
          )
          ..add(const SizedBox(height: 10))
          ..add(
            _RemoteGrid(
              remotes: favorites,
              heroTagPrefix: 'favorite',
              onTap: (remote, heroTag) =>
                  _openRemote(context, ref, remote, heroTag),
              onToggleFavorite: (remote) =>
                  _toggleFavorite(context, ref, remote),
            ),
          );
      }

      for (final room in orderedRooms) {
        final roomRemotes = grouped[room]!;
        children
          ..add(const SizedBox(height: 24))
          ..add(
            _SectionHeader(
              icon: Icons.meeting_room_rounded,
              iconColor: colors.primary,
              title: room,
              count: roomRemotes.length,
            ),
          )
          ..add(const SizedBox(height: 10))
          ..add(
            _RemoteGrid(
              remotes: roomRemotes,
              heroTagPrefix: 'room',
              onTap: (remote, heroTag) =>
                  _openRemote(context, ref, remote, heroTag),
              onToggleFavorite: (remote) =>
                  _toggleFavorite(context, ref, remote),
            ),
          );
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: children,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.count,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 21),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
            ),
          ),
        ),
        if (count != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    );
  }
}

class _RemoteGrid extends StatelessWidget {
  const _RemoteGrid({
    required this.remotes,
    required this.heroTagPrefix,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final List<SavedRemote> remotes;
  final String heroTagPrefix;
  final void Function(SavedRemote remote, Object heroTag) onTap;
  final ValueChanged<SavedRemote> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: remotes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 158,
      ),
      itemBuilder: (context, index) {
        final remote = remotes[index];
        final heroTag = 'remote-$heroTagPrefix-${remote.id}';
        return _RemoteCard(
          remote: remote,
          heroTag: heroTag,
          onTap: () => onTap(remote, heroTag),
          onToggleFavorite: () => onToggleFavorite(remote),
        );
      },
    );
  }
}

class _RemoteCard extends StatelessWidget {
  const _RemoteCard({
    required this.remote,
    required this.heroTag,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final SavedRemote remote;
  final Object heroTag;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final category = remote.category;
    return SurfaceCard(
      key: Key('remote-card-${remote.id}'),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 12),
      borderRadius: 22,
      onTap: onTap,
      semanticLabel:
          '${remote.name}, ${category.label}, ${remote.brand} ${remote.model}, ${remote.room}${remote.isFavorite ? ', favorite' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Hero(
                  tag: heroTag,
                  child: Material(
                    type: MaterialType.transparency,
                    child: CategoryIconBubble(
                      category: category,
                      size: 38,
                      iconSize: 20,
                      filled: true,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                key: Key('favorite-button-${remote.id}'),
                tooltip: remote.isFavorite
                    ? 'Remove ${remote.name} from favorites'
                    : 'Add ${remote.name} to favorites',
                onPressed: onToggleFavorite,
                icon: Icon(
                  remote.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: remote.isFavorite
                      ? const Color(0xFFF5B942)
                      : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              remote.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${remote.brand} · ${remote.model}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
