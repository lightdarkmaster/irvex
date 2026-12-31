import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/saved_remotes_controller.dart';
import '../../domain/custom_remote.dart';
import '../../domain/device_category.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import 'save_remote_sheet.dart';

/// Finds the latest saved version of [initial] from the shared provider value.
SavedRemote? resolveSavedRemote(
  SavedRemote? initial,
  AsyncValue<List<SavedRemote>> async,
) {
  if (initial == null) {
    return null;
  }
  final remotes = async.value;
  if (remotes == null) {
    return initial;
  }
  for (final remote in remotes) {
    if (remote.id == initial.id) {
      return remote;
    }
  }
  return initial;
}

/// Flips the favorite flag with friendly error feedback. The optional
/// [onToggled] callback receives the new flag for screens with local drafts.
Future<void> toggleRemoteFavorite({
  required BuildContext context,
  required WidgetRef ref,
  required SavedRemote remote,
  ValueChanged<bool>? onToggled,
}) async {
  try {
    await ref.read(savedRemotesProvider.notifier).toggleFavorite(remote.id);
    onToggled?.call(!remote.isFavorite);
  } on Object {
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Couldn’t update favorites. Please try again.'),
        ),
      );
  }
}

/// Opens the save/edit sheet, persists the remote and returns to Home.
Future<void> openSaveRemoteFlow({
  required BuildContext context,
  required WidgetRef ref,
  required SavedRemote? existing,
  required String fallbackId,
  required String defaultName,
  required DeviceCategory category,
  required String brand,
  required String model,
  required String codeSetId,
  String? sheetBrand,
  String? sheetModel,
  String? initialRoom,
  bool? initialFavorite,
  List<CustomRemoteButton> customButtons = const <CustomRemoteButton>[],
}) async {
  final result = await showModalBottomSheet<SaveRemoteResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SaveRemoteSheet(
      initialName: existing?.name ?? defaultName,
      initialRoom: existing?.room ?? initialRoom ?? roomPresets.first,
      initialFavorite: existing?.isFavorite ?? initialFavorite ?? false,
      accentColor: category.accent,
      brand: sheetBrand ?? brand,
      model: sheetModel ?? model,
      isEditing: existing != null,
    ),
  );
  if (result == null || !context.mounted) {
    return;
  }

  final remote = SavedRemote(
    id: existing?.id ?? fallbackId,
    name: result.name,
    category: category,
    brand: brand,
    model: model,
    codeSetId: codeSetId,
    room: result.room,
    isFavorite: result.isFavorite,
    customButtons: List<CustomRemoteButton>.unmodifiable(customButtons),
  );

  try {
    await ref.read(savedRemotesProvider.notifier).saveRemote(remote);
    if (!context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      SnackBar(content: Text('Saved “${remote.name}” in ${remote.room}.')),
    );
  } on Object {
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Couldn’t save this remote. Please try again.'),
        ),
      );
  }
}
