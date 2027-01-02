import 'package:material_ui/material_ui.dart';

import 'code_set.dart';
import 'device_category.dart';
import 'remote_action_spec.dart';
import 'tv_remote_template.dart';

/// One data-defined group of controls for a fixed-state remote.
///
/// [grid] sections keep missing/null cells as spacers (for a number pad or
/// D-pad), while wrap sections simply omit controls that have no code.
class RemoteLayoutSection {
  const RemoteLayoutSection.wrap({
    required this.rows,
    this.title,
    this.buttonSize = 64,
    this.showLabels = true,
  }) : grid = false;

  const RemoteLayoutSection.grid({
    required this.rows,
    this.title,
    this.buttonSize = 60,
    this.showLabels = false,
  }) : grid = true;

  final String? title;
  final List<List<String?>> rows;
  final double buttonSize;
  final bool showLabels;
  final bool grid;
}

/// Data-only description of a device type: logical actions, setup test
/// priorities, and (for fixed-action devices) its layout sections.
class RemoteTemplate {
  const RemoteTemplate({
    required this.category,
    required this.actions,
    required this.primaryTestPriority,
    required this.confirmPriority,
    this.sections = const <RemoteLayoutSection>[],
    this.sectionsBuilder,
    this.statefulAc = false,
    this.emphasizedActions = const <String>{'power', 'powerOn', 'on'},
  });

  final DeviceCategory category;
  final Map<String, RemoteActionSpec> actions;
  final List<String> primaryTestPriority;
  final List<String> confirmPriority;
  final List<RemoteLayoutSection> sections;
  final List<RemoteLayoutSection> Function(CodeSet codeSet)? sectionsBuilder;
  final bool statefulAc;
  final Set<String> emphasizedActions;

  List<RemoteLayoutSection> sectionsFor(CodeSet codeSet) =>
      sectionsBuilder?.call(codeSet) ?? sections;

  RemoteActionSpec specFor(String actionId) {
    final spec = actions[actionId];
    if (spec == null) {
      throw ArgumentError.value(
        actionId,
        'actionId',
        'Unknown ${category.id} action',
      );
    }
    return spec;
  }

  bool isAvailable(CodeSet codeSet, String actionId) {
    if (statefulAc && codeSet.isAc) {
      return actions.containsKey(actionId);
    }
    return codeSet.hasAction(actionId);
  }

  String? primaryTestActionFor(CodeSet codeSet) {
    for (final actionId in primaryTestPriority) {
      if (isAvailable(codeSet, actionId)) {
        return actionId;
      }
    }
    // Imported remotes occasionally lack a Power key. Any real mapped button
    // can still be tested first rather than hiding an otherwise usable code set.
    for (final actionId in actions.keys) {
      if (isAvailable(codeSet, actionId)) {
        return actionId;
      }
    }
    return null;
  }

  String? confirmActionFor(CodeSet codeSet, {String? excludeActionId}) {
    for (final actionId in confirmPriority) {
      if (actionId != excludeActionId && isAvailable(codeSet, actionId)) {
        return actionId;
      }
    }
    for (final actionId in actions.keys) {
      if (actionId != excludeActionId && isAvailable(codeSet, actionId)) {
        return actionId;
      }
    }
    return null;
  }
}

/// Per-category action metadata, setup priorities and fixed remote layouts.
abstract final class RemoteTemplateRegistry {
  static final RemoteTemplate tv = RemoteTemplate(
    category: DeviceCategory.tv,
    actions: TvRemoteTemplate.actions,
    primaryTestPriority: const <String>[TvActions.power],
    confirmPriority: TvRemoteTemplate.confirmActionPriority,
  );

  static final RemoteTemplate airConditioner = RemoteTemplate(
    category: DeviceCategory.airConditioner,
    actions: const <String, RemoteActionSpec>{
      'power': RemoteActionSpec(
        id: 'power',
        label: 'Power',
        semanticLabel: 'Power',
        icon: Icons.power_settings_new_rounded,
      ),
      'powerOn': RemoteActionSpec(
        id: 'powerOn',
        label: 'On',
        semanticLabel: 'Power on',
        icon: Icons.power_settings_new_rounded,
      ),
      'powerOff': RemoteActionSpec(
        id: 'powerOff',
        label: 'Off',
        semanticLabel: 'Power off',
        icon: Icons.power_settings_new_rounded,
      ),
      'tempUp': RemoteActionSpec(
        id: 'tempUp',
        label: 'Temp +',
        semanticLabel: 'Increase temperature',
        icon: Icons.add_rounded,
      ),
      'tempDown': RemoteActionSpec(
        id: 'tempDown',
        label: 'Temp −',
        semanticLabel: 'Decrease temperature',
        icon: Icons.remove_rounded,
      ),
      'mode': RemoteActionSpec(
        id: 'mode',
        label: 'Mode',
        semanticLabel: 'Mode',
        icon: Icons.tune_rounded,
      ),
      'fanSpeed': RemoteActionSpec(
        id: 'fanSpeed',
        label: 'Fan',
        semanticLabel: 'Fan speed',
        icon: Icons.air_rounded,
      ),
      'swing': RemoteActionSpec(
        id: 'swing',
        label: 'Swing',
        semanticLabel: 'Swing',
        icon: Icons.swap_vert_rounded,
      ),
      'timer': RemoteActionSpec(
        id: 'timer',
        label: 'Timer',
        semanticLabel: 'Timer',
        icon: Icons.timer_outlined,
      ),
      'sleep': RemoteActionSpec(
        id: 'sleep',
        label: 'Sleep',
        semanticLabel: 'Sleep',
        icon: Icons.bedtime_rounded,
      ),
      'turbo': RemoteActionSpec(
        id: 'turbo',
        label: 'Turbo',
        semanticLabel: 'Turbo',
        icon: Icons.speed_rounded,
      ),
    },
    primaryTestPriority: const <String>[
      'power',
      'powerOn',
      'tempUp',
      'tempDown',
      'mode',
      'fanSpeed',
      'swing',
      'timer',
      'sleep',
      'turbo',
      'powerOff',
    ],
    confirmPriority: const <String>[
      'tempUp',
      'tempDown',
      'mode',
      'fanSpeed',
      'swing',
      'timer',
      'sleep',
      'turbo',
      'powerOn',
      'powerOff',
    ],
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['power', 'powerOn', 'powerOff', 'mode', 'fanSpeed'],
          <String?>['tempDown', 'tempUp', 'swing', 'timer', 'sleep', 'turbo'],
        ],
      ),
    ],
    statefulAc: true,
  );

  static final RemoteTemplate fan = RemoteTemplate(
    category: DeviceCategory.fan,
    actions: const <String, RemoteActionSpec>{
      'power': RemoteActionSpec(
        id: 'power',
        label: 'Power',
        semanticLabel: 'Power',
        icon: Icons.power_settings_new_rounded,
      ),
      'speedUp': RemoteActionSpec(
        id: 'speedUp',
        label: 'Speed +',
        semanticLabel: 'Increase fan speed',
        icon: Icons.keyboard_arrow_up_rounded,
        repeatable: true,
      ),
      'speedDown': RemoteActionSpec(
        id: 'speedDown',
        label: 'Speed −',
        semanticLabel: 'Decrease fan speed',
        icon: Icons.keyboard_arrow_down_rounded,
        repeatable: true,
      ),
      'oscillate': RemoteActionSpec(
        id: 'oscillate',
        label: 'Oscillate',
        semanticLabel: 'Oscillate',
        icon: Icons.swap_horiz_rounded,
      ),
      'timer': RemoteActionSpec(
        id: 'timer',
        label: 'Timer',
        semanticLabel: 'Timer',
        icon: Icons.timer_outlined,
      ),
      'windMode': RemoteActionSpec(
        id: 'windMode',
        label: 'Wind mode',
        semanticLabel: 'Wind mode',
        icon: Icons.air_rounded,
      ),
    },
    primaryTestPriority: const <String>['power'],
    confirmPriority: const <String>[
      'speedUp',
      'oscillate',
      'windMode',
      'timer',
      'speedDown',
    ],
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['power'],
        ],
      ),
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['speedDown', 'speedUp', 'oscillate'],
          <String?>['windMode', 'timer'],
        ],
      ),
    ],
  );

  static final RemoteTemplate _lightTemplate = RemoteTemplate(
    category: DeviceCategory.light,
    actions: _lightActions,
    primaryTestPriority: const <String>['power', 'on'],
    confirmPriority: const <String>[
      'brightnessUp',
      'brightnessDown',
      'colorWhite',
      'colorRed',
      'effectFlash',
      'effectSmooth',
      'off',
    ],
    sectionsBuilder: _lightSections,
    emphasizedActions: const <String>{'on', 'off'},
  );

  static RemoteTemplate get light => _lightTemplate;

  static final RemoteTemplate setTopBox = RemoteTemplate(
    category: DeviceCategory.setTopBox,
    actions: _withDigits(const <String, RemoteActionSpec>{
      'power': RemoteActionSpec(
        id: 'power',
        label: 'Power',
        semanticLabel: 'Power',
        icon: Icons.power_settings_new_rounded,
      ),
      'guide': RemoteActionSpec(
        id: 'guide',
        label: 'Guide',
        semanticLabel: 'TV guide',
        icon: Icons.event_note_rounded,
      ),
      'info': RemoteActionSpec(
        id: 'info',
        label: 'Info',
        semanticLabel: 'Info',
        icon: Icons.info_outline_rounded,
      ),
      'channelUp': RemoteActionSpec(
        id: 'channelUp',
        label: 'Channel +',
        semanticLabel: 'Channel up',
        icon: Icons.keyboard_arrow_up_rounded,
        repeatable: true,
      ),
      'channelDown': RemoteActionSpec(
        id: 'channelDown',
        label: 'Channel −',
        semanticLabel: 'Channel down',
        icon: Icons.keyboard_arrow_down_rounded,
        repeatable: true,
      ),
      'dpadUp': RemoteActionSpec(
        id: 'dpadUp',
        label: 'Up',
        semanticLabel: 'Navigate up',
        icon: Icons.keyboard_arrow_up_rounded,
        repeatable: true,
      ),
      'dpadDown': RemoteActionSpec(
        id: 'dpadDown',
        label: 'Down',
        semanticLabel: 'Navigate down',
        icon: Icons.keyboard_arrow_down_rounded,
        repeatable: true,
      ),
      'dpadLeft': RemoteActionSpec(
        id: 'dpadLeft',
        label: 'Left',
        semanticLabel: 'Navigate left',
        icon: Icons.keyboard_arrow_left_rounded,
        repeatable: true,
      ),
      'dpadRight': RemoteActionSpec(
        id: 'dpadRight',
        label: 'Right',
        semanticLabel: 'Navigate right',
        icon: Icons.keyboard_arrow_right_rounded,
        repeatable: true,
      ),
      'ok': RemoteActionSpec(id: 'ok', label: 'OK', semanticLabel: 'OK'),
      'back': RemoteActionSpec(
        id: 'back',
        label: 'Back',
        semanticLabel: 'Back',
        icon: Icons.arrow_back_rounded,
      ),
      'colorRed': RemoteActionSpec(
        id: 'colorRed',
        label: 'Red',
        semanticLabel: 'Red key',
      ),
      'colorGreen': RemoteActionSpec(
        id: 'colorGreen',
        label: 'Green',
        semanticLabel: 'Green key',
      ),
      'colorYellow': RemoteActionSpec(
        id: 'colorYellow',
        label: 'Yellow',
        semanticLabel: 'Yellow key',
      ),
      'colorBlue': RemoteActionSpec(
        id: 'colorBlue',
        label: 'Blue',
        semanticLabel: 'Blue key',
      ),
      'record': RemoteActionSpec(
        id: 'record',
        label: 'Record',
        semanticLabel: 'Record',
        icon: Icons.fiber_manual_record_rounded,
      ),
    }),
    primaryTestPriority: const <String>['power'],
    confirmPriority: const <String>[
      'channelUp',
      'guide',
      'info',
      'ok',
      'record',
      'channelDown',
    ],
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['power', 'guide', 'info'],
          <String?>['channelDown', 'channelUp', 'record', 'back'],
        ],
      ),
      RemoteLayoutSection.grid(
        rows: <List<String?>>[
          <String?>[null, 'dpadUp', null],
          <String?>['dpadLeft', 'ok', 'dpadRight'],
          <String?>[null, 'dpadDown', null],
        ],
      ),
      RemoteLayoutSection.grid(
        buttonSize: 58,
        showLabels: true,
        rows: <List<String?>>[
          <String?>['digit1', 'digit2', 'digit3'],
          <String?>['digit4', 'digit5', 'digit6'],
          <String?>['digit7', 'digit8', 'digit9'],
          <String?>[null, 'digit0', null],
        ],
      ),
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['colorRed', 'colorGreen', 'colorYellow', 'colorBlue'],
        ],
      ),
    ],
  );

  static final RemoteTemplate projector = RemoteTemplate(
    category: DeviceCategory.projector,
    actions: const <String, RemoteActionSpec>{
      'powerOn': RemoteActionSpec(
        id: 'powerOn',
        label: 'Power on',
        semanticLabel: 'Power on',
        icon: Icons.power_settings_new_rounded,
      ),
      'powerOff': RemoteActionSpec(
        id: 'powerOff',
        label: 'Power off',
        semanticLabel: 'Power off',
        icon: Icons.power_off_rounded,
      ),
      'source': RemoteActionSpec(
        id: 'source',
        label: 'Source',
        semanticLabel: 'Input source',
        icon: Icons.input_rounded,
      ),
      'menu': RemoteActionSpec(
        id: 'menu',
        label: 'Menu',
        semanticLabel: 'Menu',
        icon: Icons.menu_rounded,
      ),
      'dpadUp': RemoteActionSpec(
        id: 'dpadUp',
        label: 'Up',
        semanticLabel: 'Navigate up',
        icon: Icons.keyboard_arrow_up_rounded,
        repeatable: true,
      ),
      'dpadDown': RemoteActionSpec(
        id: 'dpadDown',
        label: 'Down',
        semanticLabel: 'Navigate down',
        icon: Icons.keyboard_arrow_down_rounded,
        repeatable: true,
      ),
      'dpadLeft': RemoteActionSpec(
        id: 'dpadLeft',
        label: 'Left',
        semanticLabel: 'Navigate left',
        icon: Icons.keyboard_arrow_left_rounded,
        repeatable: true,
      ),
      'dpadRight': RemoteActionSpec(
        id: 'dpadRight',
        label: 'Right',
        semanticLabel: 'Navigate right',
        icon: Icons.keyboard_arrow_right_rounded,
        repeatable: true,
      ),
      'ok': RemoteActionSpec(id: 'ok', label: 'OK', semanticLabel: 'OK'),
      'back': RemoteActionSpec(
        id: 'back',
        label: 'Back',
        semanticLabel: 'Back',
        icon: Icons.arrow_back_rounded,
      ),
      'keystoneUp': RemoteActionSpec(
        id: 'keystoneUp',
        label: 'Keystone +',
        semanticLabel: 'Keystone up',
        icon: Icons.fit_screen_rounded,
      ),
      'keystoneDown': RemoteActionSpec(
        id: 'keystoneDown',
        label: 'Keystone −',
        semanticLabel: 'Keystone down',
        icon: Icons.aspect_ratio_rounded,
      ),
      'zoomIn': RemoteActionSpec(
        id: 'zoomIn',
        label: 'Zoom +',
        semanticLabel: 'Zoom in',
        icon: Icons.zoom_in_rounded,
      ),
      'zoomOut': RemoteActionSpec(
        id: 'zoomOut',
        label: 'Zoom −',
        semanticLabel: 'Zoom out',
        icon: Icons.zoom_out_rounded,
      ),
      'freeze': RemoteActionSpec(
        id: 'freeze',
        label: 'Freeze',
        semanticLabel: 'Freeze image',
        icon: Icons.ac_unit_rounded,
      ),
      'blank': RemoteActionSpec(
        id: 'blank',
        label: 'Blank',
        semanticLabel: 'Blank screen',
        icon: Icons.tv_off_rounded,
      ),
    },
    primaryTestPriority: const <String>['powerOn', 'power'],
    confirmPriority: const <String>[
      'source',
      'menu',
      'zoomIn',
      'keystoneUp',
      'freeze',
      'blank',
      'ok',
    ],
    emphasizedActions: const <String>{'powerOn'},
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['powerOn', 'powerOff', 'source', 'menu'],
        ],
      ),
      RemoteLayoutSection.grid(
        rows: <List<String?>>[
          <String?>[null, 'dpadUp', null],
          <String?>['dpadLeft', 'ok', 'dpadRight'],
          <String?>[null, 'dpadDown', null],
        ],
      ),
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['keystoneUp', 'keystoneDown', 'zoomIn', 'zoomOut'],
          <String?>['freeze', 'blank', 'back'],
        ],
      ),
    ],
  );

  static final RemoteTemplate speaker = RemoteTemplate(
    category: DeviceCategory.speaker,
    actions: const <String, RemoteActionSpec>{
      'power': RemoteActionSpec(
        id: 'power',
        label: 'Power',
        semanticLabel: 'Power',
        icon: Icons.power_settings_new_rounded,
      ),
      'volumeUp': RemoteActionSpec(
        id: 'volumeUp',
        label: 'Volume +',
        semanticLabel: 'Volume up',
        icon: Icons.volume_up_rounded,
        repeatable: true,
      ),
      'volumeDown': RemoteActionSpec(
        id: 'volumeDown',
        label: 'Volume −',
        semanticLabel: 'Volume down',
        icon: Icons.volume_down_rounded,
        repeatable: true,
      ),
      'mute': RemoteActionSpec(
        id: 'mute',
        label: 'Mute',
        semanticLabel: 'Mute',
        icon: Icons.volume_off_rounded,
      ),
      'input': RemoteActionSpec(
        id: 'input',
        label: 'Input',
        semanticLabel: 'Input source',
        icon: Icons.input_rounded,
      ),
      'bassUp': RemoteActionSpec(
        id: 'bassUp',
        label: 'Bass +',
        semanticLabel: 'Increase bass',
        icon: Icons.graphic_eq_rounded,
      ),
      'bassDown': RemoteActionSpec(
        id: 'bassDown',
        label: 'Bass −',
        semanticLabel: 'Decrease bass',
        icon: Icons.equalizer_rounded,
      ),
      'trebleUp': RemoteActionSpec(
        id: 'trebleUp',
        label: 'Treble +',
        semanticLabel: 'Increase treble',
        icon: Icons.trending_up_rounded,
      ),
      'trebleDown': RemoteActionSpec(
        id: 'trebleDown',
        label: 'Treble −',
        semanticLabel: 'Decrease treble',
        icon: Icons.trending_down_rounded,
      ),
      'playPause': RemoteActionSpec(
        id: 'playPause',
        label: 'Play/Pause',
        semanticLabel: 'Play or pause',
        icon: Icons.play_arrow_rounded,
      ),
      'previous': RemoteActionSpec(
        id: 'previous',
        label: 'Previous',
        semanticLabel: 'Previous track',
        icon: Icons.skip_previous_rounded,
      ),
      'next': RemoteActionSpec(
        id: 'next',
        label: 'Next',
        semanticLabel: 'Next track',
        icon: Icons.skip_next_rounded,
      ),
    },
    primaryTestPriority: const <String>['power'],
    confirmPriority: const <String>[
      'volumeUp',
      'mute',
      'playPause',
      'input',
      'next',
      'previous',
    ],
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['power', 'input', 'mute'],
        ],
      ),
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['volumeDown', 'volumeUp', 'previous', 'playPause', 'next'],
        ],
      ),
      RemoteLayoutSection.wrap(
        title: 'Tone',
        rows: <List<String?>>[
          <String?>['bassDown', 'bassUp', 'trebleDown', 'trebleUp'],
        ],
      ),
    ],
  );

  static final RemoteTemplate dvd = RemoteTemplate(
    category: DeviceCategory.dvd,
    actions: const <String, RemoteActionSpec>{
      'power': RemoteActionSpec(
        id: 'power',
        label: 'Power',
        semanticLabel: 'Power',
        icon: Icons.power_settings_new_rounded,
      ),
      'eject': RemoteActionSpec(
        id: 'eject',
        label: 'Eject',
        semanticLabel: 'Eject',
        icon: Icons.eject_rounded,
      ),
      'play': RemoteActionSpec(
        id: 'play',
        label: 'Play',
        semanticLabel: 'Play',
        icon: Icons.play_arrow_rounded,
      ),
      'pause': RemoteActionSpec(
        id: 'pause',
        label: 'Pause',
        semanticLabel: 'Pause',
        icon: Icons.pause_rounded,
      ),
      'stop': RemoteActionSpec(
        id: 'stop',
        label: 'Stop',
        semanticLabel: 'Stop',
        icon: Icons.stop_rounded,
      ),
      'rewind': RemoteActionSpec(
        id: 'rewind',
        label: 'Rewind',
        semanticLabel: 'Rewind',
        icon: Icons.fast_rewind_rounded,
        repeatable: true,
      ),
      'forward': RemoteActionSpec(
        id: 'forward',
        label: 'Forward',
        semanticLabel: 'Fast forward',
        icon: Icons.fast_forward_rounded,
        repeatable: true,
      ),
      'menu': RemoteActionSpec(
        id: 'menu',
        label: 'Menu',
        semanticLabel: 'Disc menu',
        icon: Icons.menu_rounded,
      ),
      'dpadUp': RemoteActionSpec(
        id: 'dpadUp',
        label: 'Up',
        semanticLabel: 'Navigate up',
        icon: Icons.keyboard_arrow_up_rounded,
        repeatable: true,
      ),
      'dpadDown': RemoteActionSpec(
        id: 'dpadDown',
        label: 'Down',
        semanticLabel: 'Navigate down',
        icon: Icons.keyboard_arrow_down_rounded,
        repeatable: true,
      ),
      'dpadLeft': RemoteActionSpec(
        id: 'dpadLeft',
        label: 'Left',
        semanticLabel: 'Navigate left',
        icon: Icons.keyboard_arrow_left_rounded,
        repeatable: true,
      ),
      'dpadRight': RemoteActionSpec(
        id: 'dpadRight',
        label: 'Right',
        semanticLabel: 'Navigate right',
        icon: Icons.keyboard_arrow_right_rounded,
        repeatable: true,
      ),
      'ok': RemoteActionSpec(id: 'ok', label: 'OK', semanticLabel: 'OK'),
      'back': RemoteActionSpec(
        id: 'back',
        label: 'Back',
        semanticLabel: 'Back',
        icon: Icons.arrow_back_rounded,
      ),
    },
    primaryTestPriority: const <String>['power'],
    confirmPriority: const <String>[
      'play',
      'pause',
      'ok',
      'menu',
      'eject',
      'stop',
    ],
    sections: const <RemoteLayoutSection>[
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['power', 'eject', 'menu'],
        ],
      ),
      RemoteLayoutSection.wrap(
        title: 'Playback',
        rows: <List<String?>>[
          <String?>['rewind', 'play', 'pause', 'stop', 'forward'],
        ],
      ),
      RemoteLayoutSection.grid(
        rows: <List<String?>>[
          <String?>[null, 'dpadUp', null],
          <String?>['dpadLeft', 'ok', 'dpadRight'],
          <String?>[null, 'dpadDown', null],
        ],
      ),
      RemoteLayoutSection.wrap(
        rows: <List<String?>>[
          <String?>['back'],
        ],
      ),
    ],
  );

  static final Map<DeviceCategory, RemoteTemplate> _byCategory =
      <DeviceCategory, RemoteTemplate>{
        DeviceCategory.tv: tv,
        DeviceCategory.airConditioner: airConditioner,
        DeviceCategory.light: _lightTemplate,
        DeviceCategory.fan: fan,
        DeviceCategory.setTopBox: setTopBox,
        DeviceCategory.projector: projector,
        DeviceCategory.speaker: speaker,
        DeviceCategory.dvd: dvd,
      };

  static RemoteTemplate forCategory(DeviceCategory category) {
    final template = _byCategory[category];
    if (template == null) {
      throw ArgumentError.value(category, 'category', 'No remote template');
    }
    return template;
  }
}

const Map<String, RemoteActionSpec> _lightActions = <String, RemoteActionSpec>{
  'power': RemoteActionSpec(
    id: 'power',
    label: 'Power',
    semanticLabel: 'Power',
    icon: Icons.power_settings_new_rounded,
  ),
  'on': RemoteActionSpec(
    id: 'on',
    label: 'On',
    semanticLabel: 'Turn on',
    icon: Icons.lightbulb_rounded,
  ),
  'off': RemoteActionSpec(
    id: 'off',
    label: 'Off',
    semanticLabel: 'Turn off',
    icon: Icons.lightbulb_outline_rounded,
  ),
  'brightnessUp': RemoteActionSpec(
    id: 'brightnessUp',
    label: 'Bright +',
    semanticLabel: 'Increase brightness',
    icon: Icons.brightness_high_rounded,
    repeatable: true,
  ),
  'brightnessDown': RemoteActionSpec(
    id: 'brightnessDown',
    label: 'Bright −',
    semanticLabel: 'Decrease brightness',
    icon: Icons.brightness_low_rounded,
    repeatable: true,
  ),
  'colorRed': RemoteActionSpec(
    id: 'colorRed',
    label: 'Red',
    semanticLabel: 'Red',
  ),
  'colorGreen': RemoteActionSpec(
    id: 'colorGreen',
    label: 'Green',
    semanticLabel: 'Green',
  ),
  'colorBlue': RemoteActionSpec(
    id: 'colorBlue',
    label: 'Blue',
    semanticLabel: 'Blue',
  ),
  'colorWhite': RemoteActionSpec(
    id: 'colorWhite',
    label: 'White',
    semanticLabel: 'White',
  ),
  'colorOrange': RemoteActionSpec(
    id: 'colorOrange',
    label: 'Orange',
    semanticLabel: 'Orange',
  ),
  'colorYellow': RemoteActionSpec(
    id: 'colorYellow',
    label: 'Yellow',
    semanticLabel: 'Yellow',
  ),
  'colorCyan': RemoteActionSpec(
    id: 'colorCyan',
    label: 'Cyan',
    semanticLabel: 'Cyan',
  ),
  'colorPurple': RemoteActionSpec(
    id: 'colorPurple',
    label: 'Purple',
    semanticLabel: 'Purple',
  ),
  'colorPink': RemoteActionSpec(
    id: 'colorPink',
    label: 'Pink',
    semanticLabel: 'Pink',
  ),
  'effectFlash': RemoteActionSpec(
    id: 'effectFlash',
    label: 'Flash',
    semanticLabel: 'Flash effect',
    icon: Icons.flash_on_rounded,
  ),
  'effectStrobe': RemoteActionSpec(
    id: 'effectStrobe',
    label: 'Strobe',
    semanticLabel: 'Strobe effect',
    icon: Icons.flare_rounded,
  ),
  'effectFade': RemoteActionSpec(
    id: 'effectFade',
    label: 'Fade',
    semanticLabel: 'Fade effect',
    icon: Icons.gradient_rounded,
  ),
  'effectSmooth': RemoteActionSpec(
    id: 'effectSmooth',
    label: 'Smooth',
    semanticLabel: 'Smooth effect',
    icon: Icons.waves_rounded,
  ),
};

List<RemoteLayoutSection> _lightSections(CodeSet codeSet) {
  final is44 = codeSet.layoutVariant == '44_key';
  return <RemoteLayoutSection>[
    RemoteLayoutSection.wrap(
      rows: <List<String?>>[
        <String?>['power', 'on', 'off', 'brightnessDown', 'brightnessUp'],
      ],
    ),
    if (is44)
      const RemoteLayoutSection.grid(
        title: 'Colors',
        buttonSize: 62,
        showLabels: true,
        rows: <List<String?>>[
          <String?>['colorRed', 'colorGreen', 'colorBlue', 'colorWhite'],
          <String?>['colorOrange', 'colorYellow', 'colorCyan', 'colorPurple'],
          <String?>['colorPink', null, null, null],
        ],
      )
    else
      const RemoteLayoutSection.wrap(
        title: 'Colors',
        rows: <List<String?>>[
          <String?>['colorRed', 'colorGreen', 'colorBlue', 'colorWhite'],
          <String?>['colorOrange', 'colorYellow', 'colorCyan', 'colorPurple'],
          <String?>['colorPink'],
        ],
      ),
    RemoteLayoutSection.wrap(
      title: 'Effects',
      rows: const <List<String?>>[
        <String?>['effectFlash', 'effectStrobe', 'effectFade', 'effectSmooth'],
      ],
    ),
  ];
}

Map<String, RemoteActionSpec> _withDigits(Map<String, RemoteActionSpec> base) {
  return <String, RemoteActionSpec>{
    ...base,
    for (var digit = 0; digit <= 9; digit++)
      'digit$digit': RemoteActionSpec(
        id: 'digit$digit',
        label: '$digit',
        semanticLabel: 'Digit $digit',
      ),
  };
}
