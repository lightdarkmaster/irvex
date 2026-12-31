part of 'home_screen.dart';

class _HomeSections extends ConsumerWidget {
  const _HomeSections({required this.catalog, required this.remotes});

  final CodeCatalog catalog;
  final List<SavedRemote> remotes;

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    SavedRemote remote,
  ) => toggleRemoteFavorite(context: context, ref: ref, remote: remote);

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

    final sections = <Widget>[];

    if (favorites.isNotEmpty) {
      sections
        ..add(const SizedBox(height: AppSpacing.s24))
        ..add(
          _SectionHeader(
            title: 'Favorites',
            count: favorites.length,
            accent: AppColors.accent,
          ),
        )
        ..add(const SizedBox(height: AppSpacing.s8));

      for (var index = 0; index < favorites.length; index++) {
        final remote = favorites[index];
        final heroTag = 'remote-favorite-${remote.id}';
        if (index > 0) {
          sections.add(const SizedBox(height: AppSpacing.s16));
        }
        sections.add(
          _FavoriteRemoteCard(
            remote: remote,
            heroTag: heroTag,
            onTap: () => _openRemote(context, ref, remote, heroTag),
            onToggleFavorite: () => _toggleFavorite(context, ref, remote),
          ),
        );
      }
    }

    for (final room in orderedRooms) {
      final roomRemotes = grouped[room]!;
      sections
        ..add(const SizedBox(height: AppSpacing.s24))
        ..add(
          _SectionHeader(
            title: room,
            count: roomRemotes.length,
            accent: AppColors.categoryTint(roomRemotes.first.category),
          ),
        )
        ..add(const SizedBox(height: AppSpacing.s8));

      if (roomRemotes.length == 1) {
        final remote = roomRemotes.first;
        final heroTag = 'remote-room-${remote.id}';
        sections.add(
          _CompactRemoteRow(
            remote: remote,
            heroTag: heroTag,
            onTap: () => _openRemote(context, ref, remote, heroTag),
            onToggleFavorite: () => _toggleFavorite(context, ref, remote),
          ),
        );
      } else {
        sections.add(
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - AppSpacing.s16) / 2;
              return Wrap(
                spacing: AppSpacing.s16,
                runSpacing: AppSpacing.s16,
                children: [
                  for (final remote in roomRemotes)
                    Builder(
                      builder: (context) {
                        final heroTag = 'remote-room-${remote.id}';
                        return SizedBox(
                          width: tileWidth,
                          height: AppSizes.compactTileHeight,
                          child: _CompactRemoteTile(
                            remote: remote,
                            heroTag: heroTag,
                            onTap: () =>
                                _openRemote(context, ref, remote, heroTag),
                            onToggleFavorite: () =>
                                _toggleFavorite(context, ref, remote),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.accent,
  });

  final String title;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: AppSpacing.s8,
          height: AppSpacing.s8,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Text(
          '$count',
          style: AppTypography.labelStrong.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({
    super.key,
    required this.isFavorite,
    required this.remoteName,
    required this.onTap,
  });

  final bool isFavorite;
  final String remoteName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tooltip = isFavorite
        ? 'Remove $remoteName from favorites'
        : 'Add $remoteName to favorites';
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        onTap: onTap,
        semanticLabel: tooltip,
        pressedScale: 0.9,
        child: SizedBox(
          width: AppSizes.touchTarget,
          height: AppSizes.touchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.fast,
              curve: AppMotion.emphasized,
              width: AppSpacing.s40,
              height: AppSpacing.s40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFavorite
                    ? AppColors.accent.withValues(alpha: 0.14)
                    : colors.surfaceContainerHigh.withValues(alpha: 0.5),
                border: Border.all(
                  color: isFavorite
                      ? AppColors.accent.withValues(alpha: 0.35)
                      : colors.outlineVariant,
                  width: 0.9,
                ),
              ),
              child: LucideIcon(
                isFavorite ? AppLucide.starFilled : AppLucide.star,
                size: 18,
                color: isFavorite ? AppColors.accent : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardTintBloom extends StatelessWidget {
  const _CardTintBloom({required this.tint, required this.size});

  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              tint.withValues(alpha: 0.20),
              tint.withValues(alpha: 0.05),
              Colors.transparent,
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
      ),
    );
  }
}
