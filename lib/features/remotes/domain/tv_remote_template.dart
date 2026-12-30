import 'package:material_ui/material_ui.dart';

import 'code_set.dart';
import 'remote_action_spec.dart';

/// Stable logical action IDs used by the TV template and code-set maps.
abstract final class TvActions {
  static const String power = 'power';
  static const String input = 'input';
  static const String volumeUp = 'volumeUp';
  static const String volumeDown = 'volumeDown';
  static const String mute = 'mute';
  static const String channelUp = 'channelUp';
  static const String channelDown = 'channelDown';
  static const String dpadUp = 'dpadUp';
  static const String dpadDown = 'dpadDown';
  static const String dpadLeft = 'dpadLeft';
  static const String dpadRight = 'dpadRight';
  static const String ok = 'ok';
  static const String back = 'back';
  static const String home = 'home';
  static const String menu = 'menu';

  static const List<String> digits = <String>[
    'digit0',
    'digit1',
    'digit2',
    'digit3',
    'digit4',
    'digit5',
    'digit6',
    'digit7',
    'digit8',
    'digit9',
  ];
}

/// Data-only description of the TV remote: action metadata plus layout slots.
///
/// The screen renders these lists; it does not hard-code which buttons exist
/// for a given code set. Missing actions are omitted automatically.
abstract final class TvRemoteTemplate {
  static const Map<String, RemoteActionSpec> actions =
      <String, RemoteActionSpec>{
        TvActions.power: RemoteActionSpec(
          id: TvActions.power,
          label: 'Power',
          semanticLabel: 'Power',
          icon: Icons.power_settings_new_rounded,
        ),
        TvActions.input: RemoteActionSpec(
          id: TvActions.input,
          label: 'Source',
          semanticLabel: 'Input source',
          icon: Icons.input_rounded,
        ),
        TvActions.volumeUp: RemoteActionSpec(
          id: TvActions.volumeUp,
          label: 'Volume +',
          semanticLabel: 'Volume up',
          icon: Icons.volume_up_rounded,
          repeatable: true,
        ),
        TvActions.volumeDown: RemoteActionSpec(
          id: TvActions.volumeDown,
          label: 'Volume −',
          semanticLabel: 'Volume down',
          icon: Icons.volume_down_rounded,
          repeatable: true,
        ),
        TvActions.mute: RemoteActionSpec(
          id: TvActions.mute,
          label: 'Mute',
          semanticLabel: 'Mute',
          icon: Icons.volume_off_rounded,
        ),
        TvActions.channelUp: RemoteActionSpec(
          id: TvActions.channelUp,
          label: 'Channel +',
          semanticLabel: 'Channel up',
          icon: Icons.keyboard_arrow_up_rounded,
          repeatable: true,
        ),
        TvActions.channelDown: RemoteActionSpec(
          id: TvActions.channelDown,
          label: 'Channel −',
          semanticLabel: 'Channel down',
          icon: Icons.keyboard_arrow_down_rounded,
          repeatable: true,
        ),
        TvActions.dpadUp: RemoteActionSpec(
          id: TvActions.dpadUp,
          label: 'Up',
          semanticLabel: 'Navigate up',
          icon: Icons.keyboard_arrow_up_rounded,
          repeatable: true,
        ),
        TvActions.dpadDown: RemoteActionSpec(
          id: TvActions.dpadDown,
          label: 'Down',
          semanticLabel: 'Navigate down',
          icon: Icons.keyboard_arrow_down_rounded,
          repeatable: true,
        ),
        TvActions.dpadLeft: RemoteActionSpec(
          id: TvActions.dpadLeft,
          label: 'Left',
          semanticLabel: 'Navigate left',
          icon: Icons.keyboard_arrow_left_rounded,
          repeatable: true,
        ),
        TvActions.dpadRight: RemoteActionSpec(
          id: TvActions.dpadRight,
          label: 'Right',
          semanticLabel: 'Navigate right',
          icon: Icons.keyboard_arrow_right_rounded,
          repeatable: true,
        ),
        TvActions.ok: RemoteActionSpec(
          id: TvActions.ok,
          label: 'OK',
          semanticLabel: 'OK',
        ),
        TvActions.back: RemoteActionSpec(
          id: TvActions.back,
          label: 'Back',
          semanticLabel: 'Back',
          icon: Icons.arrow_back_rounded,
        ),
        TvActions.home: RemoteActionSpec(
          id: TvActions.home,
          label: 'Home',
          semanticLabel: 'Home',
          icon: Icons.home_rounded,
        ),
        TvActions.menu: RemoteActionSpec(
          id: TvActions.menu,
          label: 'Menu',
          semanticLabel: 'Menu',
          icon: Icons.menu_rounded,
        ),
        'digit0': RemoteActionSpec(
          id: 'digit0',
          label: '0',
          semanticLabel: 'Digit 0',
        ),
        'digit1': RemoteActionSpec(
          id: 'digit1',
          label: '1',
          semanticLabel: 'Digit 1',
        ),
        'digit2': RemoteActionSpec(
          id: 'digit2',
          label: '2',
          semanticLabel: 'Digit 2',
        ),
        'digit3': RemoteActionSpec(
          id: 'digit3',
          label: '3',
          semanticLabel: 'Digit 3',
        ),
        'digit4': RemoteActionSpec(
          id: 'digit4',
          label: '4',
          semanticLabel: 'Digit 4',
        ),
        'digit5': RemoteActionSpec(
          id: 'digit5',
          label: '5',
          semanticLabel: 'Digit 5',
        ),
        'digit6': RemoteActionSpec(
          id: 'digit6',
          label: '6',
          semanticLabel: 'Digit 6',
        ),
        'digit7': RemoteActionSpec(
          id: 'digit7',
          label: '7',
          semanticLabel: 'Digit 7',
        ),
        'digit8': RemoteActionSpec(
          id: 'digit8',
          label: '8',
          semanticLabel: 'Digit 8',
        ),
        'digit9': RemoteActionSpec(
          id: 'digit9',
          label: '9',
          semanticLabel: 'Digit 9',
        ),
      };

  /// Top utility row, in display order.
  static const List<String> topRow = <String>[
    TvActions.power,
    TvActions.input,
    TvActions.mute,
  ];

  /// Bottom navigation row (the "More" button is appended by the screen when
  /// the bottom sheet has at least one available action).
  static const List<String> navRow = <String>[TvActions.back, TvActions.home];

  static const List<String> dpadActions = <String>[
    TvActions.dpadUp,
    TvActions.dpadDown,
    TvActions.dpadLeft,
    TvActions.dpadRight,
    TvActions.ok,
  ];

  static const List<List<String?>> numberPadRows = <List<String?>>[
    <String?>['digit1', 'digit2', 'digit3'],
    <String?>['digit4', 'digit5', 'digit6'],
    <String?>['digit7', 'digit8', 'digit9'],
    <String?>[null, 'digit0', null],
  ];

  /// Preferred second test actions for the setup wizard, most useful first.
  static const List<String> confirmActionPriority = <String>[
    TvActions.volumeUp,
    TvActions.volumeDown,
    TvActions.mute,
    TvActions.channelUp,
    TvActions.channelDown,
    TvActions.input,
    TvActions.home,
    TvActions.menu,
  ];

  static RemoteActionSpec specFor(String actionId) {
    final spec = actions[actionId];
    if (spec == null) {
      throw ArgumentError.value(actionId, 'actionId', 'Unknown TV action');
    }
    return spec;
  }

  static bool hasAny(CodeSet codeSet, Iterable<String> actionIds) =>
      actionIds.any(codeSet.hasAction);

  static bool hasDpad(CodeSet codeSet) => hasAny(codeSet, dpadActions);

  static bool hasVolume(CodeSet codeSet) =>
      hasAny(codeSet, const <String>[TvActions.volumeUp, TvActions.volumeDown]);

  static bool hasChannel(CodeSet codeSet) => hasAny(codeSet, const <String>[
    TvActions.channelUp,
    TvActions.channelDown,
  ]);

  /// Actions placed in the "More" bottom sheet, in display order.
  ///
  /// Menu comes first, followed by available digit actions in number-pad order.
  static List<String> sheetActionsFor(CodeSet codeSet) {
    return <String>[
      if (codeSet.hasAction(TvActions.menu)) TvActions.menu,
      for (final id in const <String>[
        'digit1',
        'digit2',
        'digit3',
        'digit4',
        'digit5',
        'digit6',
        'digit7',
        'digit8',
        'digit9',
        'digit0',
      ])
        if (codeSet.hasAction(id)) id,
    ];
  }

  /// Picks the first available confirmation action for a code set.
  static String? confirmActionFor(CodeSet codeSet) {
    for (final actionId in confirmActionPriority) {
      if (codeSet.hasAction(actionId)) {
        return actionId;
      }
    }
    return null;
  }

  /// Human summary of which optional features a code set lacks, for the
  /// remote screen's "limited code set" note.
  static List<String> missingNotableActions(CodeSet codeSet) {
    return <String>[
      if (!codeSet.hasAction(TvActions.input)) 'Source',
      if (!hasDpad(codeSet)) 'D-pad',
      if (!hasChannel(codeSet)) 'Channel',
      if (!codeSet.hasAction(TvActions.back)) 'Back',
      if (!codeSet.hasAction(TvActions.home)) 'Home',
      if (!codeSet.hasAction(TvActions.menu)) 'Menu',
      if (!hasAny(codeSet, TvActions.digits)) 'Number pad',
    ];
  }
}
