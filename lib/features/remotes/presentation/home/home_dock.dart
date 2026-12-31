part of 'home_screen.dart';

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
      child: SizedBox(
        height: AppSizes.dockHeight - AppSpacing.s16,
        child: Row(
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
            LucideIcon(icon, size: 20, color: foreground),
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
