import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../app/widgets/icon_container.dart';
import '../../application/code_catalog_providers.dart';
import '../../application/setup_controller.dart';
import '../../domain/code_catalog.dart';
import '../../domain/device_category.dart';
import '../shared/category_visuals.dart';
import '../shared/setup_page_scaffold.dart';
import '../shared/status_views.dart';
import 'brand_screen.dart';

/// Step 1 of Add remote: choose a device category from the grid.
class CategoryScreen extends ConsumerWidget {
  const CategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(setupControllerProvider);
    final catalogAsync = ref.watch(codeCatalogProvider);
    final accent =
        draft.category?.accent ?? Theme.of(context).colorScheme.primary;

    return SetupPageScaffold(
      title: 'Add remote',
      step: 0,
      accentColor: accent,
      child: catalogAsync.when(
        loading: () =>
            const FriendlyLoadingView(message: 'Loading device categories…'),
        error: (error, _) => FriendlyErrorView(
          title: 'Couldn’t load device codes',
          message: 'The bundled IR catalog could not be read. Check the asset bundle or run the sample catalog builder again.',
          onRetry: () => ref.invalidate(codeCatalogProvider),
        ),
        data: (catalog) =>
            _CategoryGrid(catalog: catalog, selected: draft.category),
      ),
    );
  }
}

class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({required this.catalog, required this.selected});

  final CodeCatalog catalog;
  final DeviceCategory? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final scaler = MediaQuery.textScalerOf(context);
    final titleLine = scaler.scale(14) * 1.15;
    final metaLine = scaler.scale(12) * 1.33;
    final computedExtent =
        AppSizes.iconContainerMd +
        AppSpacing.s8 +
        titleLine * 2 +
        AppSpacing.s8 +
        metaLine +
        AppSpacing.s32;
    final cardExtent = computedExtent > 176 ? computedExtent : 176.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s8,
        AppSpacing.s16,
        AppSpacing.s32,
      ),
      children: [
        Text(
          'What are you controlling?',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Pick a device type. Brands and test codes come from the local IR database, so you only see options that have real codes.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: DeviceCategory.values.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.s16,
            crossAxisSpacing: AppSpacing.s16,
            mainAxisExtent: cardExtent,
          ),
          itemBuilder: (context, index) {
            final category = DeviceCategory.values[index];
            return _CategoryCard(
              category: category,
              brandCount: catalog.brandsFor(category).length,
              codeSetCount: catalog.codeSetCountFor(category),
              isSelected: selected == category,
              onTap: () {
                ref
                    .read(setupControllerProvider.notifier)
                    .selectCategory(category);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const BrandScreen()),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.brandCount,
    required this.codeSetCount,
    required this.isSelected,
    required this.onTap,
  });

  final DeviceCategory category;
  final int brandCount;
  final int codeSetCount;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasCodes = codeSetCount > 0;
    final statusText = hasCodes
        ? '$brandCount ${brandCount == 1 ? 'brand' : 'brands'} · $codeSetCount ${codeSetCount == 1 ? 'code set' : 'code sets'}'
        : 'No codes yet';

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${category.label}. ${category.description}. $statusText.',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: AppMotion.fast,
          decoration: BoxDecoration(
            color: isSelected
                ? Color.alphaBlend(
                    category.accent.withValues(alpha: 0.12),
                    colors.surfaceContainerLow,
                  )
                : colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(
              color: isSelected ? category.accent : colors.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: Key('category-card-${category.id}'),
              borderRadius: BorderRadius.circular(AppRadii.lg),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CategoryIconBubble(
                          category: category,
                          size: AppSizes.iconContainerMd,
                          filled: true,
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          category.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            if (hasCodes) ...[
                              Container(
                                width: AppSpacing.s8,
                                height: AppSpacing.s8,
                                decoration: BoxDecoration(
                                  color: category.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s8),
                            ],
                            Expanded(
                              child: Text(
                                statusText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (isSelected)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconContainer.glyph(
                          icon: Icons.check_rounded,
                          size: AppSizes.iconContainerSm,
                          circular: true,
                          backgroundColor: category.accent,
                          iconColor: category.onAccent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
