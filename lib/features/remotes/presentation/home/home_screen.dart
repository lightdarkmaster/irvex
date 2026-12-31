import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../app/theme/theme_mode_provider.dart';
import '../../../../app/widgets/app_backdrop.dart';
import '../../../../app/widgets/device_artwork.dart';
import '../../../../app/widgets/glass_surface.dart';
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
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../custom/custom_remote_screens.dart';
import '../remote_destination.dart';
import '../setup/category_screen.dart';
import '../shared/remote_page_route.dart';
import '../shared/remote_screen_support.dart';

part 'home_cards.dart';
part 'home_dock.dart';
part 'home_sections.dart';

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
          final titleFontSize = 20 + 12 * t;
          final titleHeight = titleFontSize * (1.3 - 0.175 * t);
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
                    bottom: AppSpacing.s64,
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
          0,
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
          0,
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
            child: Container(
              width: AppSpacing.s40,
              height: AppSpacing.s40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.04),
                border: Border.all(
                  color: AppColors.glassBorder(brightness),
                  width: 0.9,
                ),
              ),
              child: LucideIcon(icon, size: 18, color: colors.onSurface),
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
            Container(
              width: AppSpacing.s40,
              height: AppSpacing.s40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.onAccent.withValues(alpha: 0.12),
              ),
              child: const LucideIcon(
                AppLucide.plus,
                size: 20,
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
              size: 20,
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
