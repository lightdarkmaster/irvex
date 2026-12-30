import 'package:flutter/foundation.dart';

import 'custom_remote.dart';
import 'device_category.dart';

/// A remote saved on the Home screen.
@immutable
class SavedRemote {
  const SavedRemote({
    required this.id,
    required this.name,
    required this.category,
    required this.brand,
    required this.model,
    required this.codeSetId,
    required this.room,
    required this.isFavorite,
    this.customButtons = const <CustomRemoteButton>[],
  });

  final String id;
  final String name;
  final DeviceCategory category;
  final String brand;
  final String model;
  final String codeSetId;
  final String room;
  final bool isFavorite;

  /// Buttons of a custom remote. Empty for database-backed device types.
  final List<CustomRemoteButton> customButtons;

  bool get isCustom => category == DeviceCategory.custom;

  SavedRemote copyWith({
    String? name,
    String? model,
    String? room,
    String? codeSetId,
    bool? isFavorite,
    List<CustomRemoteButton>? customButtons,
  }) {
    return SavedRemote(
      id: id,
      name: name ?? this.name,
      category: category,
      brand: brand,
      model: model ?? this.model,
      codeSetId: codeSetId ?? this.codeSetId,
      room: room ?? this.room,
      isFavorite: isFavorite ?? this.isFavorite,
      customButtons: customButtons ?? this.customButtons,
    );
  }
}
