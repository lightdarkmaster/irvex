import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ac/ac_state.dart';
import 'package:irvex/core/ir/ac/ac_profile.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';

int _fnv1a(Iterable<int> bytes) {
  var hash = 0x811c9dc5;
  for (final value in bytes) {
    hash ^= value & 0xff;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

List<int> _signalBytes(
  String codeSetId,
  String actionId,
  int frequency,
  Iterable<int> pattern,
) {
  return <int>[
    ...codeSetId.codeUnits,
    0,
    ...actionId.codeUnits,
    0,
    ...frequency.toString().codeUnits,
    0,
    ...pattern
        .map((value) => value)
        .expand(
          (value) => <int>[
            (value >> 24) & 0xff,
            (value >> 16) & 0xff,
            (value >> 8) & 0xff,
            value & 0xff,
          ],
        ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'catalog IR patterns and AC encodings match frozen regression digest',
    () async {
      final catalog = await const AssetSampleCodeCatalogRepository().load();
      final bytes = <int>[];
      // The original bundled code sets have no `source` field. Hash them in a
      // stable ID order so the frozen digest guards their exact timing patterns
      // after the catalog expansion.
      final legacySets =
          catalog.codeSets.where((codeSet) => codeSet.source == null).toList()
            ..sort((a, b) => a.id.compareTo(b.id));
      expect(legacySets, hasLength(62));
      for (final codeSet in legacySets) {
        final actionIds = codeSet.actions.keys.toList()..sort();
        for (final actionId in actionIds) {
          final signal = codeSet.actions[actionId]!;
          bytes.addAll(
            _signalBytes(
              codeSet.id,
              actionId,
              signal.carrierFrequencyHz,
              signal.pattern,
            ),
          );
        }
      }
      for (final state in <AcState>[
        const AcState.initial(),
        const AcState.initial().copyWith(power: true, temperatureC: 25),
        const AcState.initial().copyWith(
          power: true,
          mode: AcMode.dry,
          fan: AcFanSpeed.high,
          temperatureC: 18,
          swing: true,
          sleep: true,
          turbo: true,
          timerHours: 4,
        ),
      ]) {
        final signal = AcProfile.midea.encodeState(state);
        bytes.addAll(
          _signalBytes(
            'ac-state:${state.power}:${state.mode}:${state.temperatureC}',
            'midea',
            signal.carrierFrequencyHz,
            signal.pattern,
          ),
        );
      }
      expect(catalog.codeSets, hasLength(1456));
      expect(
        '0x${_fnv1a(bytes).toRadixString(16).padLeft(8, '0')}',
        '0xaa59c873',
        reason:
            'IR patterns/frequencies must stay identical after optimizations.',
      );
    },
  );
}
