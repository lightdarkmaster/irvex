import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/code_catalog_providers.dart';
import '../../application/setup_controller.dart';
import '../../domain/code_catalog.dart';
import '../../domain/device_category.dart';
import '../custom/custom_remote_screens.dart';
import '../shared/category_visuals.dart';
import '../shared/setup_page_scaffold.dart';
import '../shared/status_views.dart';
import 'test_screen.dart';

/// Step 2 of Add remote: pick a brand that actually has code sets in the
/// selected category.
class BrandScreen extends ConsumerStatefulWidget {
  const BrandScreen({super.key});

  @override
  ConsumerState<BrandScreen> createState() => _BrandScreenState();
}

class _BrandScreenState extends ConsumerState<BrandScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _openBrand(DeviceCategory category, String brand) {
    FocusScope.of(context).unfocus();
    ref.read(setupControllerProvider.notifier).selectBrand(brand);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TestScreen()));
  }

  Future<void> _showNotListedSheet(DeviceCategory category) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colors = theme.colorScheme;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My brand isn’t listed',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Two ways to add a device whose brand is not in the list yet.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SheetOption(
                    key: const Key('try-generic-codes'),
                    icon: Icons.auto_fix_high_rounded,
                    accent: category.accent,
                    title: 'Try generic codes',
                    subtitle: 'A universal-code search is not included yet. Pick another brand from the A–Z list, or build a custom remote from codes you already have.',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Universal code search is not available for this category yet. You can build a custom remote instead.',
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _SheetOption(
                    key: const Key('build-custom-remote'),
                    icon: Icons.dashboard_customize_rounded,
                    accent: category.accent,
                    title: 'Build a custom remote',
                    subtitle: 'Start from a blank grid and add buttons from Pronto Hex, raw timings or a Flipper .ir file.',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      navigator.push(
                        MaterialPageRoute<void>(
                          builder: (_) => const CustomRemoteScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(setupControllerProvider);
    final catalogAsync = ref.watch(codeCatalogProvider);
    final category = draft.category;
    final accent = category?.accent ?? Theme.of(context).colorScheme.primary;

    return SetupPageScaffold(
      title: 'Choose brand',
      step: 1,
      accentColor: accent,
      child: catalogAsync.when(
        loading: () => const FriendlyLoadingView(
          message: 'Loading brands from the local database…',
        ),
        error: (error, _) => FriendlyErrorView(
          title: 'Couldn’t load brands',
          message:
              'The local IR catalog could not be read. Try loading it again.',
          onRetry: () => ref.invalidate(codeCatalogProvider),
        ),
        data: (catalog) {
          if (category == null) {
            return FriendlyEmptyView(
              icon: Icons.category_rounded,
              title: 'Pick a device category first',
              message: 'Go back one step and choose what you want to control.',
              action: FilledButton.tonal(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Back to categories'),
              ),
            );
          }
          return _BrandBody(
            category: category,
            catalog: catalog,
            selectedBrand: draft.brand,
            query: _query,
            searchController: _searchController,
            onQueryChanged: (value) => setState(() => _query = value),
            onClearSearch: _clearSearch,
            onBrandTap: (brand) => _openBrand(category, brand),
            onNotListed: () => _showNotListedSheet(category),
          );
        },
      ),
    );
  }
}

class _BrandBody extends StatelessWidget {
  const _BrandBody({
    required this.category,
    required this.catalog,
    required this.selectedBrand,
    required this.query,
    required this.searchController,
    required this.onQueryChanged,
    required this.onClearSearch,
    required this.onBrandTap,
    required this.onNotListed,
  });

  final DeviceCategory category;
  final CodeCatalog catalog;
  final String? selectedBrand;
  final String query;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onBrandTap;
  final VoidCallback onNotListed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final brands = catalog.brandsFor(category);
    final popular = catalog.popularBrandsFor(category);

    if (brands.isEmpty) {
      return _NoCategoryCodes(category: category, catalog: catalog);
    }

    final normalizedQuery = query.trim().toLowerCase();
    final filtered = normalizedQuery.isEmpty
        ? brands
        : brands
              .where((brand) => brand.toLowerCase().contains(normalizedQuery))
              .toList(growable: false);

    final listChildren = <Widget>[];
    if (normalizedQuery.isEmpty && popular.isNotEmpty) {
      listChildren
        ..add(const _SectionLabel('Popular'))
        ..add(const SizedBox(height: 10))
        ..add(
          SizedBox(
            height: 84,
            child: ListView.separated(
              key: const Key('popular-brands'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: popular.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final brand = popular[index];
                return _PopularBrandCard(
                  brand: brand,
                  accent: category.accent,
                  selected: selectedBrand == brand,
                  onTap: () => onBrandTap(brand),
                );
              },
            ),
          ),
        )
        ..add(const SizedBox(height: 22));
    }

    listChildren
      ..add(
        _SectionLabel(
          normalizedQuery.isEmpty
              ? 'All brands · A–Z'
              : 'Results for “${query.trim()}”',
        ),
      )
      ..add(const SizedBox(height: 8));

    if (filtered.isEmpty) {
      listChildren.add(
        Container(
          key: const Key('no-brand-results'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 34,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                'No brands match “${query.trim()}”',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Only brands with codes for ${category.label} appear here. Check the spelling or clear the search.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                key: const Key('clear-brand-search'),
                onPressed: onClearSearch,
                icon: const Icon(Icons.close_rounded),
                label: const Text('Clear search'),
              ),
            ],
          ),
        ),
      );
    } else {
      String? previousLetter;
      for (final brand in filtered) {
        final letter = brand.substring(0, 1).toUpperCase();
        if (letter != previousLetter) {
          listChildren.add(
            Padding(
              padding: EdgeInsets.only(
                top: previousLetter == null ? 0 : 14,
                bottom: 6,
              ),
              child: Text(
                letter,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: category.accent,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          );
          previousLetter = letter;
        }
        listChildren.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _BrandTile(
              brand: brand,
              codeSetCount: catalog.codeSetsFor(category, brand).length,
              accent: category.accent,
              selected: selectedBrand == brand,
              onTap: () => onBrandTap(brand),
            ),
          ),
        );
      }
    }

    listChildren
      ..add(const SizedBox(height: 18))
      ..add(_NotListedCard(accent: category.accent, onTap: onNotListed));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Which brand is your ${category.shortLabel}?',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Only brands with verified code sets for ${category.label} are listed. Pick one to start testing.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('brand-search'),
            controller: searchController,
            onChanged: onQueryChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search brands',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('brand-search-clear-icon'),
                      tooltip: 'Clear search',
                      onPressed: onClearSearch,
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          ...listChildren,
        ],
      ),
    );
  }
}

class _NoCategoryCodes extends StatelessWidget {
  const _NoCategoryCodes({required this.category, required this.catalog});

  final DeviceCategory category;
  final CodeCatalog catalog;

  @override
  Widget build(BuildContext context) {
    if (category == DeviceCategory.custom) {
      return FriendlyEmptyView(
        key: const Key('empty-brand-category'),
        icon: category.icon,
        iconColor: category.accent,
        title: 'Build a custom remote',
        message: 'Start from a blank grid. Add buttons from Pronto Hex, raw timings or a Flipper .ir file, then arrange and rename them. IRVEX never invents codes for custom remotes.',
        action: FilledButton.icon(
          key: const Key('start-custom-remote'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CustomRemoteScreen()),
          ),
          icon: const Icon(Icons.dashboard_customize_rounded),
          label: const Text('Start blank remote'),
        ),
        secondaryAction: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Back to categories'),
        ),
      );
    }
    return FriendlyEmptyView(
      key: const Key('empty-brand-category'),
      icon: category.icon,
      iconColor: category.accent,
      title: 'No ${category.label} codes yet',
      message:
          'No ${category.label} code sets are in the local database yet. Try another category or build a custom remote.',
      action: FilledButton.icon(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Back to categories'),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.1),
    );
  }
}

class _PopularBrandCard extends StatelessWidget {
  const _PopularBrandCard({
    required this.brand,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String brand;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Popular brand $brand',
      child: ExcludeSemantics(
        child: SizedBox(
          width: 126,
          child: SurfaceCard(
            key: Key('popular-brand-$brand'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            borderRadius: 18,
            color: selected
                ? Color.alphaBlend(
                    accent.withValues(alpha: 0.14),
                    colors.surfaceContainerLow,
                  )
                : null,
            borderColor: selected ? accent : null,
            onTap: onTap,
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      accent.withValues(alpha: 0.2),
                      colors.surfaceContainerHigh,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    brand.substring(0, 1).toUpperCase(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    brand,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandTile extends StatelessWidget {
  const _BrandTile({
    required this.brand,
    required this.codeSetCount,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String brand;
  final int codeSetCount;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SurfaceCard(
      key: Key('brand-tile-$brand'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: 18,
      borderColor: selected ? accent : null,
      color: selected
          ? Color.alphaBlend(
              accent.withValues(alpha: 0.1),
              colors.surfaceContainerLow,
            )
          : null,
      semanticLabel:
          '$brand, $codeSetCount ${codeSetCount == 1 ? 'code set' : 'code sets'}${selected ? ', selected' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  accent.withValues(alpha: 0.18),
                  colors.surfaceContainerHigh,
                ),
                shape: BoxShape.circle,
              ),
              child: Text(
                brand.substring(0, 1).toUpperCase(),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    brand,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$codeSetCount ${codeSetCount == 1 ? 'code set' : 'code sets'} · tap to test',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) ...[
              Icon(Icons.check_circle_rounded, color: accent, size: 22),
              const SizedBox(width: 6),
            ],
            Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _NotListedCard extends StatelessWidget {
  const _NotListedCard({required this.accent, required this.onTap});

  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SurfaceCard(
      key: const Key('not-listed-button'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      borderRadius: 20,
      semanticLabel:
          'My brand is not listed. Try generic codes or build a custom remote.',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Row(
          children: [
            CategoryIconBubble(
              category: DeviceCategory.custom,
              size: 42,
              iconSize: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My brand isn’t listed',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Try generic codes or build a custom remote',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    accent.withValues(alpha: 0.2),
                    colors.surfaceContainerHighest,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
