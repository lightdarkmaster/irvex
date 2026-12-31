import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../app/widgets/icon_container.dart';
import '../../macros/data/macro_repository.dart';
import '../../remotes/application/saved_remotes_controller.dart';
import '../backup_service.dart';

/// Offline backup and restore of saved remotes, custom buttons and macros.
/// Uses JSON text plus the system clipboard so no extra native plugin is
/// needed. Restoring merges by ID and keeps items that are not in the backup.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final TextEditingController _importController = TextEditingController();
  String? _exportText;
  String? _error;
  String? _success;
  bool _busy = false;

  @override
  void dispose() {
    _importController.dispose();
    super.dispose();
  }

  void _export() {
    final remotes = ref.read(savedRemotesProvider).value ?? const [];
    final macros = ref.read(macrosProvider).value ?? const [];
    final json = BackupService.exportJson(remotes: remotes, macros: macros);
    setState(() {
      _exportText = json;
      _success =
          'Backup created with ${remotes.length} ${remotes.length == 1 ? 'remote' : 'remotes'} and ${macros.length} ${macros.length == 1 ? 'macro' : 'macros'}.';
      _error = null;
    });
  }

  Future<void> _copy() async {
    final text = _exportText;
    if (text == null) {
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup JSON copied to the clipboard.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Couldn’t copy to the clipboard: $error');
      }
    }
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (!mounted) {
        return;
      }
      if (text == null || text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The clipboard has no text to paste.')),
        );
        return;
      }
      _importController.text = text;
      setState(() {
        _error = null;
        _success = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Couldn’t read the clipboard: $error');
      }
    }
  }

  Future<void> _restore() async {
    if (_busy) {
      return;
    }
    final source = _importController.text;
    final BackupData data;
    try {
      data = BackupService.parseJson(source);
    } on FormatException catch (error) {
      setState(() {
        _error = error.message;
        _success = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      final remotes = ref.read(savedRemotesProvider.notifier);
      final macros = ref.read(macrosProvider.notifier);
      for (final remote in data.remotes) {
        await remotes.saveRemote(remote);
      }
      for (final macro in data.macros) {
        await macros.saveMacro(macro);
      }
      if (mounted) {
        setState(() {
          _success =
              'Restored ${data.remotes.length} ${data.remotes.length == 1 ? 'remote' : 'remotes'} and ${data.macros.length} ${data.macros.length == 1 ? 'macro' : 'macros'}. Existing items with different IDs were kept.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Couldn’t restore the backup: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final remotesAsync = ref.watch(savedRemotesProvider);
    final macrosAsync = ref.watch(macrosProvider);
    final remotes = remotesAsync.value ?? const [];
    final macros = macrosAsync.value ?? const [];
    final customButtonCount = remotes.fold<int>(
      0,
      (total, remote) => total + remote.customButtons.length,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            AppSpacing.s8,
            AppSpacing.s16,
            AppSpacing.s32,
          ),
          children: [
            Text(
              'Your remotes, on your terms',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              'Export saved remotes, custom remotes and macros as JSON text. Everything stays offline — copy the text somewhere safe and paste it back to restore.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Row(
                children: [
                  IconContainer.glyph(
                    icon: Icons.inventory_2_outlined,
                    size: AppSizes.iconContainerSm,
                    circular: true,
                    iconColor: colors.primary,
                    backgroundColor: colors.surfaceContainerHigh,
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  Expanded(
                    child: Text(
                      '${remotes.length} ${remotes.length == 1 ? 'remote' : 'remotes'} · ${remotes.where((r) => r.isCustom).length} custom · $customButtonCount custom ${customButtonCount == 1 ? 'button' : 'buttons'} · ${macros.length} ${macros.length == 1 ? 'macro' : 'macros'}',
                      key: const Key('backup-summary'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Export backup',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'Creates a version ${BackupService.formatVersion} JSON backup. IR codes are not included for catalog remotes because they already ship with the app; custom buttons are included.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('backup-export'),
                        onPressed: _export,
                        icon: const Icon(Icons.file_upload_outlined),
                        label: const Text('Create backup JSON'),
                      ),
                    ),
                    if (_exportText != null) ...[
                      const SizedBox(height: AppSpacing.s16),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 220),
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            _exportText!,
                            key: const Key('backup-export-json'),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: AppTypography.label.fontSize,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('backup-copy'),
                          onPressed: _copy,
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('Copy JSON'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Restore from backup',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'Paste a backup and restore it. Items are merged by ID: a matching remote or macro is replaced, while other existing items are kept.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    TextField(
                      key: const Key('backup-import-input'),
                      controller: _importController,
                      maxLines: 7,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: AppTypography.label.fontSize,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Backup JSON',
                        hintText: '{ "app": "IRVEX", "version": 1, ... }',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final paste = OutlinedButton.icon(
                          key: const Key('backup-paste'),
                          onPressed: _busy ? null : _paste,
                          icon: const Icon(Icons.content_paste_rounded),
                          label: const Text(
                            'Paste',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                        final restore = FilledButton.icon(
                          key: const Key('backup-restore'),
                          onPressed: _busy ? null : _restore,
                          icon: _busy
                              ? const SizedBox(
                                  width: AppSpacing.s16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.restore_rounded),
                          label: Text(
                            _busy ? 'Restoring…' : 'Restore backup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                        final stacked =
                            constraints.maxWidth < 280 ||
                            MediaQuery.textScalerOf(context).scale(14) > 18;
                        if (stacked) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              paste,
                              const SizedBox(height: AppSpacing.s8),
                              restore,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: paste),
                            const SizedBox(width: AppSpacing.s8),
                            Expanded(flex: 2, child: restore),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.s16),
              Container(
                key: const Key('backup-import-error'),
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onErrorContainer,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            if (_success != null) ...[
              const SizedBox(height: AppSpacing.s16),
              Container(
                key: const Key('backup-import-success'),
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    colors.primary.withValues(alpha: 0.14),
                    colors.surfaceContainerHigh,
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Text(
                  _success!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
