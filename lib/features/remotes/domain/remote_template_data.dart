part of 'remote_template.dart';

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
