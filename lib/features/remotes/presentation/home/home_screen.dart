import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../app/theme/theme_mode_provider.dart';
import '../../../../app/widgets/app_backdrop.dart';
import '../../../../app/widgets/device_artwork.dart';
import '../../../../app/widgets/glass_surface.dart';
import '../../../../app/widgets/icon_container.dart';
import '../../../../app/widgets/lucide_icon.dart';
import '../../../../app/widgets/pressable.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../../backup/presentation/backup_screen.dart';
import '../../../ir_test/presentation/ir_test_screen.dart';
import '../../../macros/presentation/macros_screen.dart';
import '../../application/code_catalog_providers.dart';
import '../../application/saved_remotes_controller.dart';
import '../../application/setup_controller.dart';
import '../../domain/code_catalog.dart';
import '../../domain/code_set.dart';
import '../../domain/device_category.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../custom/custom_remote_screens.dart';
import '../remote_destination.dart';
import '../setup/category_screen.dart';
import '../shared/remote_page_route.dart';

/// Home: bento-style remote hub with a collapsing glass navigation bar,
/// large favorite cards, compact room cards and a floating glass dock.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Decode the small bundled 3D category icons after the first frame so
    // opening a remote or scrolling Home does not hitch on image decode.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      for (final category in DeviceCategory.values) {
        precacheImage(
          AssetImage(AppIcons3d.forCategory(category)),
          context,
          onError: (_, _) {},
        );
      }
      precacheImage(
        const AssetImage(AppIcons3d.emptyRemote),
        context,
        onError: (_, _) {},
      );
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: AppMotion.medium,
        curve: AppMotion.emphasized,
      );
    }
  }

  void _startAddRemote() {
    ref.read(setupControllerProvider.notifier).reset();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const CategoryScreen()));
  }

  void _openMacros() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MacrosScreen()));
  }

  void _openBackup() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
  }

  void _openIrTest() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const IrTestScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final catalogAsync = ref.watch(codeCatalogProvider);
    final remotesAsync = ref.watch(savedRemotesProvider);
    final themeMode = ref.watch(themeModeProvider);

    final isLoading = catalogAsync.isLoading || remotesAsync.isLoading;
    final hasError = catalogAsync.hasError || remotesAsync.hasError;
    final remotes = remotesAsync.value;
    final showData = !isLoading && !hasError && remotes != null;

    String? subtitle;
    if (showData) {
      final rooms = remotes.map((remote) => remote.room).toSet().length;
      subtitle =
          '${remotes.length} ${remotes.length == 1 ? 'remote' : 'remotes'} · '
          '$rooms ${rooms == 1 ? 'room' : 'rooms'}';
    }

    final slivers = <Widget>[
      _buildNavBar(context: context, themeMode: themeMode, subtitle: subtitle),
      if (isLoading)
        const SliverFillRemaining(hasScrollBody: false, child: _HomeLoading())
      else if (hasError)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _HomeError(
            onRetry: () {
              ref.invalidate(codeCatalogProvider);
              ref.invalidate(savedRemotesProvider);
            },
          ),
        )
      else
        ..._buildHomeSlivers(
          context,
          catalogAsync.requireValue,
          remotesAsync.requireValue,
        ),
    ];

    return Scaffold(
      extendBody: true,
      backgroundColor: colors.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackdrop()),
          CustomScrollView(
            key: const Key('home-scroll'),
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: slivers,
          ),
          Positioned(
            left: AppSpacing.s16,
            right: AppSpacing.s16,
            bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.s16,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _FloatingDock(
                  onHome: _scrollToTop,
                  onMacros: _openMacros,
                  onBackup: _openBackup,
                  onIrTest: _openIrTest,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavBar({
    required BuildContext context,
    required ThemeMode themeMode,
    required String? subtitle,
  }) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    return SliverAppBar(
      pinned: true,
      stretch: false,
      expandedHeight: AppSizes.navExpandedHeight,
      toolbarHeight: AppSizes.navToolbarHeight,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: 0,
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final topPadding = MediaQuery.paddingOf(context).top;
          final collapsed = AppSizes.navToolbarHeight + topPadding;
          final expanded = AppSizes.navExpandedHeight + topPadding;
          final t =
              ((constraints.maxHeight - collapsed) / (expanded - collapsed))
                  .clamp(0.0, 1.0);
          final colors = Theme.of(context).colorScheme;
          final brandOpacity = ((t - 0.25) / 0.6).clamp(0.0, 1.0);
          final subtitleOpacity = ((t - 0.45) / 0.55).clamp(0.0, 1.0);

          // One title travels from the expanded baseline into the compact
          // toolbar while scaling from 32 to 20 — no duplicate hidden text.
          // Account for the user's text scale so the title, subtitle and
          // brand mark never overlap when text is enlarged.
          final textScaler = MediaQuery.textScalerOf(context);
          final titleFontSize = 20 + 12 * t;
          final titleHeight =
              textScaler.scale(titleFontSize) * (1.3 - 0.175 * t);
          final collapsedCenterY = topPadding + AppSizes.navToolbarHeight / 2;
          final collapsedTop = collapsedCenterY - titleHeight / 2;
          final expandedTop =
              constraints.maxHeight - AppSpacing.s16 - titleHeight;
          final titleTop = collapsedTop + (expandedTop - collapsedTop) * t;
          final titleStyle = AppTypography.title.copyWith(
            color: colors.onSurface,
            fontSize: titleFontSize,
            height: 1.3 - 0.175 * t,
            fontWeight: FontWeight.lerp(FontWeight.w700, FontWeight.w800, t),
            letterSpacing: -0.3 - 0.5 * t,
          );

          return GlassBarFill(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  top: topPadding + AppSpacing.s16,
                  left: AppSpacing.s16,
                  right: AppSpacing.s64,
                  child: Opacity(
                    opacity: brandOpacity,
                    child: const _BrandMark(),
                  ),
                ),
                if (subtitle != null)
                  Positioned(
                    left: AppSpacing.s16,
                    right: AppSpacing.s16,
                    bottom: (constraints.maxHeight - titleTop) + AppSpacing.s8,
                    child: Opacity(
                      opacity: subtitleOpacity,
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * AppSpacing.s8),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: titleTop,
                  left: AppSpacing.s16,
                  right: AppSpacing.s64,
                  child: Text(
                    'Remotes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                ),
                Positioned(
                  top: topPadding + (AppSizes.navToolbarHeight - 48) / 2,
                  right: AppSpacing.s8,
                  child: _NavIconButton(
                    key: const Key('theme-mode-toggle'),
                    tooltip: themeMode == ThemeMode.dark
                        ? 'Switch to light theme'
                        : 'Switch to dark theme',
                    icon: themeMode == ThemeMode.dark
                        ? AppLucide.sun
                        : AppLucide.moon,
                    onTap: () => ref.read(themeModeProvider.notifier).toggle(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildHomeSlivers(
    BuildContext context,
    CodeCatalog catalog,
    List<SavedRemote> remotes,
  ) {
    final slivers = <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s0,
        ),
        sliver: SliverToBoxAdapter(
          child: _AddRemoteTile(
            key: const Key('add-remote-button'),
            onTap: _startAddRemote,
          ),
        ),
      ),
    ];

    if (remotes.isEmpty) {
      slivers.add(const SliverToBoxAdapter(child: _EmptyHomeState()));
      return slivers;
    }

    slivers.add(
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s0,
          AppSpacing.s16,
          AppSizes.listBottomInset,
        ),
        sliver: SliverToBoxAdapter(
          child: _HomeSections(catalog: catalog, remotes: remotes),
        ),
      ),
    );
    return slivers;
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: AppSpacing.s8,
          height: AppSpacing.s8,
          decoration: const BoxDecoration(
            color: AppColors.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Text(
          'IRVEX',
          style: AppTypography.overline.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final AppLucide icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        onTap: onTap,
        semanticLabel: tooltip,
        pressedScale: 0.94,
        child: SizedBox(
          width: AppSizes.touchTarget,
          height: AppSizes.touchTarget,
          child: Center(
            child: IconContainer(
              size: AppSizes.iconContainerSm,
              circular: true,
              backgroundColor: dark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
              borderColor: AppColors.glassBorder(brightness),
              child: LucideIcon(
                icon,
                size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddRemoteTile extends ConsumerWidget {
  const _AddRemoteTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    return PressableScale(
      onTap: onTap,
      semanticLabel: 'Add a remote',
      child: Container(
        height: AppSizes.addTileHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: flatMode
              ? null
              : [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.24),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
        ),
        child: Row(
          children: [
            IconContainer(
              size: AppSizes.iconContainerSm,
              circular: true,
              backgroundColor: AppColors.onAccent.withValues(alpha: 0.12),
              child: const LucideIcon(
                AppLucide.plus,
                size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
                color: AppColors.onAccent,
              ),
            ),
            const SizedBox(width: AppSpacing.s16),
            Expanded(
              child: Text(
                'Add a remote',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title.copyWith(color: AppColors.onAccent),
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            const LucideIcon(
              AppLucide.arrowUpRight,
              size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
              color: AppColors.onAccent,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeLoading extends StatelessWidget {
  const _HomeLoading();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s16,
        AppSizes.listBottomInset,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: AppSpacing.s24,
            height: AppSpacing.s24,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Loading your remotes…',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _HomeError extends StatelessWidget {
  const _HomeError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s32,
        AppSpacing.s16,
        AppSizes.listBottomInset,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Couldn’t load your remotes',
            textAlign: TextAlign.center,
            style: AppTypography.title.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'The local code library or saved remotes could not be read.',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.s24),
          FilledButton(
            key: const Key('retry-button'),
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _EmptyHomeState extends StatelessWidget {
  const _EmptyHomeState();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      key: const Key('home-empty-state'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s48,
        AppSpacing.s16,
        AppSizes.listBottomInset,
      ),
      child: Column(
        children: [
          const EmptyRemoteArtwork(),
          const SizedBox(height: AppSpacing.s24),
          Text(
            'No remotes yet',
            textAlign: TextAlign.center,
            style: AppTypography.title.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Add your first remote to get started.',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _HomeSections extends ConsumerWidget {
  const _HomeSections({required this.catalog, required this.remotes});

  final CodeCatalog catalog;
  final List<SavedRemote> remotes;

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

  Future<void> _openRemote(
    BuildContext context,
    WidgetRef ref,
    SavedRemote remote,
    Object heroTag,
  ) async {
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
    final direct = catalog.codeSetById(remote.codeSetId);
    final CodeSet? codeSet = direct != null && !direct.isMetadataOnly
        ? direct
        : await ref.read(codeSetByIdProvider(remote.codeSetId).future);
    if (!context.mounted) {
      return;
    }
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
            child: IconContainer(
              size: AppSizes.iconContainerSm,
              circular: true,
              backgroundColor: isFavorite
                  ? AppColors.accent.withValues(alpha: 0.14)
                  : colors.surfaceContainerHigh.withValues(alpha: 0.5),
              borderColor: isFavorite
                  ? AppColors.accent.withValues(alpha: 0.35)
                  : colors.outlineVariant,
              child: LucideIcon(
                isFavorite ? AppLucide.starFilled : AppLucide.star,
                size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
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
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppSizes.favoriteCardHeight - AppSpacing.s32,
          ),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                right: -AppSpacing.s24,
                top: -AppSpacing.s24,
                child: _CardTintBloom(tint: tint, size: 168),
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.s48),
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
                top: 0,
                right: 0,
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
                const SizedBox(height: AppSpacing.s8),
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

class _FloatingDock extends StatelessWidget {
  const _FloatingDock({
    required this.onHome,
    required this.onMacros,
    required this.onBackup,
    required this.onIrTest,
  });

  final VoidCallback onHome;
  final VoidCallback onMacros;
  final VoidCallback onBackup;
  final VoidCallback onIrTest;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: AppRadii.lg,
      padding: const EdgeInsets.all(AppSpacing.s8),
      child: IntrinsicHeight(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.dockHeight - AppSpacing.s16,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DockItem(
                  key: const Key('dock-home'),
                  icon: AppLucide.house,
                  label: 'Home',
                  active: true,
                  onTap: onHome,
                ),
              ),
              Expanded(
                child: _DockItem(
                  key: const Key('open-macros'),
                  icon: AppLucide.workflow,
                  label: 'Macros',
                  onTap: onMacros,
                ),
              ),
              Expanded(
                child: _DockItem(
                  key: const Key('open-backup'),
                  icon: AppLucide.backup,
                  label: 'Backup',
                  onTap: onBackup,
                ),
              ),
              Expanded(
                child: _DockItem(
                  key: const Key('open-ir-test'),
                  icon: AppLucide.radioTower,
                  label: 'IR test',
                  onTap: onIrTest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final AppLucide icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = active ? AppColors.accent : colors.onSurfaceVariant;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      pressedScale: 0.96,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.emphasized,
        decoration: BoxDecoration(
          color: active
              ? AppColors.accent.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LucideIcon(
              icon,
              size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
              color: foreground,
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelStrong.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}
