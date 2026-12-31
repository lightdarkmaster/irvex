import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/ir/ir_protocol.dart';
import '../../../core/ir/ir_signal.dart';

/// One user-supplied button on a custom remote.
///
/// Signals come only from user imports (Pronto Hex, raw timings, or a Flipper
/// `.ir` file); the app never generates codes for custom remotes.
@immutable
class CustomRemoteButton {
  const CustomRemoteButton({
    required this.id,
    required this.label,
    required this.signal,
  });

  final String id;
  final String label;
  final IrSignal signal;

  CustomRemoteButton copyWith({String? label, IrSignal? signal}) {
    return CustomRemoteButton(
      id: id,
      label: label ?? this.label,
      signal: signal ?? this.signal,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'protocol': signal.protocol.label,
    'carrierFrequencyHz': signal.carrierFrequencyHz,
    'pattern': signal.pattern,
  };

  static const int maxLabelLength = 80;
  static const int maxIdLength = 120;
  static const int maxPatternLength = 4096;

  factory CustomRemoteButton.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final label = json['label'];
    final frequency = json['carrierFrequencyHz'];
    final rawPattern = json['pattern'];
    final rawProtocol = json['protocol'];
    if (id is! String ||
        id.isEmpty ||
        id.length > maxIdLength ||
        label is! String ||
        label.isEmpty ||
        label.length > maxLabelLength ||
        frequency is! int ||
        rawPattern is! List ||
        rawPattern.length > maxPatternLength) {
      throw const FormatException('Invalid custom button JSON.');
    }
    final protocol = IrProtocol.values.firstWhere(
      (candidate) => candidate.label == rawProtocol,
      orElse: () => IrProtocol.raw,
    );
    final pattern = <int>[];
    for (final value in rawPattern) {
      if (value is! int) {
        throw const FormatException('Invalid custom button timing.');
      }
      pattern.add(value);
    }
    return CustomRemoteButton(
      id: id,
      label: label,
      signal: IrSignal(
        carrierFrequencyHz: frequency,
        pattern: pattern,
        protocol: protocol,
      ),
    );
  }
}

/// Maximum buttons accepted in one custom remote.
const int maxCustomButtonsPerRemote = 200;

/// Decodes a JSON list of custom buttons, skipping malformed entries.
List<CustomRemoteButton> customButtonsFromJsonString(String? source) {
  if (source == null || source.isEmpty) {
    return const <CustomRemoteButton>[];
  }
  try {
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      return const <CustomRemoteButton>[];
    }
    final buttons = <CustomRemoteButton>[];
    for (final item in decoded) {
      if (buttons.length >= maxCustomButtonsPerRemote) {
        break;
      }
      if (item is Map) {
        try {
          buttons.add(
            CustomRemoteButton.fromJson(Map<String, dynamic>.from(item)),
          );
        } on Object {
          // Ignore a corrupted button rather than losing the whole remote.
        }
      }
    }
    return buttons;
  } on Object {
    return const <CustomRemoteButton>[];
  }
}

String customButtonsToJsonString(List<CustomRemoteButton> buttons) =>
    jsonEncode(buttons.map((button) => button.toJson()).toList());
