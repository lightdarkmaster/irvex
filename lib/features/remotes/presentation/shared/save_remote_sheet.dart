import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../domain/room_presets.dart';

/// Values returned by the save/edit remote sheet.
class SaveRemoteResult {
  const SaveRemoteResult({
    required this.name,
    required this.room,
    required this.isFavorite,
  });

  final String name;
  final String room;
  final bool isFavorite;
}

/// Modal sheet that asks for a remote name, a room (preset or custom) and an
/// optional favorite flag.
class SaveRemoteSheet extends StatefulWidget {
  const SaveRemoteSheet({
    super.key,
    required this.initialName,
    required this.initialRoom,
    required this.initialFavorite,
    required this.accentColor,
    required this.brand,
    required this.model,
    this.isEditing = false,
  });

  final String initialName;
  final String initialRoom;
  final bool initialFavorite;
  final Color accentColor;
  final String brand;
  final String model;
  final bool isEditing;

  @override
  State<SaveRemoteSheet> createState() => _SaveRemoteSheetState();
}

class _SaveRemoteSheetState extends State<SaveRemoteSheet> {
  static const String _otherRoom = '__other__';

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _customRoomController;
  late String _selectedRoom;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    final isPreset = roomPresets.contains(widget.initialRoom);
    _selectedRoom = isPreset ? widget.initialRoom : _otherRoom;
    _customRoomController = TextEditingController(
      text: isPreset ? '' : widget.initialRoom,
    );
    _isFavorite = widget.initialFavorite;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _customRoomController.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    final room = _selectedRoom == _otherRoom
        ? _customRoomController.text.trim()
        : _selectedRoom;
    Navigator.of(context).pop(
      SaveRemoteResult(
        name: _nameController.text.trim(),
        room: room,
        isFavorite: _isFavorite,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final foreground =
        ThemeData.estimateBrightnessForColor(widget.accentColor) ==
            Brightness.dark
        ? Colors.white
        : const Color(0xFF11141B);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s0,
          AppSpacing.s16,
          AppSpacing.s16 + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.isEditing ? 'Edit remote' : 'Save your remote',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  '${widget.brand} · ${widget.model}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                TextFormField(
                  key: const Key('save-remote-name'),
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Remote name',
                    prefixIcon: Icon(Icons.edit_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Give this remote a name.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                Text(
                  'Room',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    for (final room in roomPresets)
                      ChoiceChip(
                        key: Key('save-room-$room'),
                        label: Text(room),
                        selected: _selectedRoom == room,
                        onSelected: (_) => setState(() => _selectedRoom = room),
                      ),
                    ChoiceChip(
                      key: const Key('save-room-other'),
                      avatar: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Other'),
                      selected: _selectedRoom == _otherRoom,
                      onSelected: (_) =>
                          setState(() => _selectedRoom = _otherRoom),
                    ),
                  ],
                ),
                if (_selectedRoom == _otherRoom) ...[
                  const SizedBox(height: AppSpacing.s16),
                  TextFormField(
                    key: const Key('save-remote-custom-room'),
                    controller: _customRoomController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Custom room name',
                      prefixIcon: Icon(Icons.meeting_room_rounded),
                    ),
                    validator: (value) {
                      if (_selectedRoom == _otherRoom &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Enter a room name.';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.s8),
                SwitchListTile(
                  key: const Key('save-remote-favorite'),
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    _isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _isFavorite ? AppColors.accent : null,
                  ),
                  title: const Text('Add to favorites'),
                  subtitle: const Text('Pin this remote at the top of Home'),
                  value: _isFavorite,
                  onChanged: (value) => setState(() => _isFavorite = value),
                ),
                const SizedBox(height: AppSpacing.s16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('save-remote-later'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Not now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        key: const Key('save-remote-submit'),
                        onPressed: _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: widget.accentColor,
                          foregroundColor: foreground,
                        ),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          widget.isEditing ? 'Save changes' : 'Save remote',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
