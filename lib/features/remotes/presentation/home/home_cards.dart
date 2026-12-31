part of 'home_screen.dart';

class _FavoriteRemoteCard extends StatelessWidget {
  const _FavoriteRemoteCard({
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
    final colors = Theme.of(context).colorScheme;
    final category = remote.category;
    final tint = AppColors.categoryTint(category);
    return PressableScale(
      key: Key('remote-card-${remote.id}'),
      onTap: onTap,
      semanticLabel:
          '${remote.name}, ${category.label}, ${remote.brand} ${remote.model}, ${remote.room}${remote.isFavorite ? ', favorite' : ''}',
      child: GlassSurface(
        radius: AppRadii.lg,
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: SizedBox(
          height: AppSizes.favoriteCardHeight - AppSpacing.s32,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                right: -AppSpacing.s24,
                top: -AppSpacing.s24,
                child: _CardTintBloom(tint: tint, size: 168),
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.s40),
                child: Row(
                  children: [
                    Hero(
                      tag: heroTag,
                      child: Material(
                        type: MaterialType.transparency,
                        child: DeviceArtwork(
                          category: category,
                          size: AppSizes.artworkHero,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: AppSpacing.s8,
                                height: AppSpacing.s8,
                                decoration: BoxDecoration(
                                  color: tint,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s8),
                              Expanded(
                                child: Text(
                                  remote.room,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            remote.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            '${remote.brand} · ${remote.model}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.label.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -AppSpacing.s8,
                right: -AppSpacing.s8,
                child: _FavoriteButton(
                  key: Key('favorite-button-${remote.id}'),
                  isFavorite: remote.isFavorite,
                  remoteName: remote.name,
                  onTap: onToggleFavorite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactRemoteRow extends StatelessWidget {
  const _CompactRemoteRow({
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
    final colors = Theme.of(context).colorScheme;
    final category = remote.category;
    final tint = AppColors.categoryTint(category);
    return PressableScale(
      key: Key('remote-card-${remote.id}'),
      onTap: onTap,
      pressedScale: 0.99,
      semanticLabel:
          '${remote.name}, ${category.label}, ${remote.brand} ${remote.model}, ${remote.room}${remote.isFavorite ? ', favorite' : ''}',
      child: GlassSurface(
        radius: AppRadii.lg,
        padding: const EdgeInsets.only(
          left: AppSpacing.s16,
          right: AppSpacing.s8,
        ),
        child: SizedBox(
          height: AppSizes.compactRowHeight,
          child: Row(
            children: [
              Hero(
                tag: heroTag,
                child: Material(
                  type: MaterialType.transparency,
                  child: DeviceArtwork(
                    category: category,
                    size: AppSizes.artworkCard,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      remote.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Row(
                      children: [
                        Container(
                          width: AppSpacing.s8,
                          height: AppSpacing.s8,
                          decoration: BoxDecoration(
                            color: tint,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Expanded(
                          child: Text(
                            '${remote.brand} · ${remote.model}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.label.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _FavoriteButton(
                key: Key('favorite-button-${remote.id}'),
                isFavorite: remote.isFavorite,
                remoteName: remote.name,
                onTap: onToggleFavorite,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactRemoteTile extends StatelessWidget {
  const _CompactRemoteTile({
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
    final colors = Theme.of(context).colorScheme;
    final category = remote.category;
    final tint = AppColors.categoryTint(category);
    return PressableScale(
      key: Key('remote-card-${remote.id}'),
      onTap: onTap,
      semanticLabel:
          '${remote.name}, ${category.label}, ${remote.brand} ${remote.model}, ${remote.room}${remote.isFavorite ? ', favorite' : ''}',
      child: GlassSurface(
        radius: AppRadii.lg,
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              right: -AppSpacing.s24,
              top: -AppSpacing.s24,
              child: _CardTintBloom(tint: tint, size: 96),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Hero(
                      tag: heroTag,
                      child: Material(
                        type: MaterialType.transparency,
                        child: DeviceArtwork(
                          category: category,
                          size: AppSizes.artworkSmall,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _FavoriteButton(
                      key: Key('favorite-button-${remote.id}'),
                      isFavorite: remote.isFavorite,
                      remoteName: remote.name,
                      onTap: onToggleFavorite,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  remote.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyStrong.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  '${remote.brand} · ${remote.model}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
