import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/features/backup/backup_service.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';

SavedRemote _tv() => const SavedRemote(
  id: 'tv-1',
  name: 'Living TV',
  category: DeviceCategory.tv,
  brand: 'Samsung',
  model: 'BN59-01301A',
  codeSetId: 'tv-samsung-bn59-01301a',
  room: 'Living Room',
  isFavorite: true,
);

SavedRemote _custom() => SavedRemote(
  id: 'custom-1',
  name: 'Desk buttons',
  category: DeviceCategory.custom,
  brand: 'Custom',
  model: '1 button',
  codeSetId: 'custom',
  room: 'Office',
  isFavorite: false,
  customButtons: <CustomRemoteButton>[
    CustomRemoteButton(
      id: 'btn-1',
      label: 'On',
      signal: RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: const <int>[9000, 4500, 560],
      ),
    ),
  ],
);

Macro _macro() => const Macro(
  id: 'macro-1',
  name: 'Movie night',
  steps: <MacroStep>[
    MacroStep(
      remoteId: 'tv-1',
      actionId: 'power',
      label: 'Living TV · Power',
      delayMs: 0,
    ),
    MacroStep(
      remoteId: 'custom-1',
      actionId: 'btn-1',
      label: 'Desk buttons · On',
      delayMs: 500,
    ),
  ],
);

void main() {
  test('export and parse round-trip remotes, custom buttons and macros', () {
    final json = BackupService.exportJson(
      remotes: <SavedRemote>[_tv(), _custom()],
      macros: <Macro>[_macro()],
    );
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['app'], 'IRVEX');
    expect(decoded['version'], BackupService.formatVersion);
    expect(decoded['exportedAt'], isA<String>());

    final restored = BackupService.parseJson(json);
    expect(restored.remotes, hasLength(2));
    final tv = restored.remotes.first;
    expect(tv.id, 'tv-1');
    expect(tv.name, 'Living TV');
    expect(tv.category, DeviceCategory.tv);
    expect(tv.brand, 'Samsung');
    expect(tv.model, 'BN59-01301A');
    expect(tv.codeSetId, 'tv-samsung-bn59-01301a');
    expect(tv.room, 'Living Room');
    expect(tv.isFavorite, isTrue);
    expect(tv.customButtons, isEmpty);

    final custom = restored.remotes.last;
    expect(custom.category, DeviceCategory.custom);
    expect(custom.isFavorite, isFalse);
    expect(custom.customButtons, hasLength(1));
    expect(custom.customButtons.single.id, 'btn-1');
    expect(custom.customButtons.single.label, 'On');
    expect(custom.customButtons.single.signal.carrierFrequencyHz, 38000);
    expect(custom.customButtons.single.signal.pattern, <int>[
      9000,
      4500,
      560,
      10000,
    ]);

    expect(restored.macros, hasLength(1));
    expect(restored.macros.single.id, 'macro-1');
    expect(restored.macros.single.name, 'Movie night');
    expect(restored.macros.single.steps.map((step) => step.actionId), <String>[
      'power',
      'btn-1',
    ]);
    expect(restored.macros.single.steps.last.delayMs, 500);
  });

  test('exports empty lists as a valid backup', () {
    final json = BackupService.exportJson(
      remotes: const <SavedRemote>[],
      macros: const <Macro>[],
    );
    final restored = BackupService.parseJson(json);
    expect(restored.remotes, isEmpty);
    expect(restored.macros, isEmpty);
  });

  test('rejects empty, malformed and unsupported backups', () {
    Matcher formatError(Object messageMatcher) => throwsA(
      isA<FormatException>().having(
        (error) => error.message,
        'message',
        messageMatcher,
      ),
    );

    expect(
      () => BackupService.parseJson('   '),
      formatError(contains('empty')),
    );
    expect(
      () => BackupService.parseJson('{not json'),
      formatError(contains('not valid JSON')),
    );
    expect(
      () => BackupService.parseJson('[]'),
      formatError(contains('JSON object')),
    );
    expect(
      () => BackupService.parseJson('{"version":"1","remotes":[],"macros":[]}'),
      formatError(contains('numeric version')),
    );
    expect(
      () => BackupService.parseJson('{"version":99,"remotes":[],"macros":[]}'),
      formatError(contains('Unsupported backup version 99')),
    );
    expect(
      () => BackupService.parseJson('{"version":1,"macros":[]}'),
      formatError(contains('remotes')),
    );
    expect(
      () => BackupService.parseJson('{"version":1,"remotes":[]}'),
      formatError(contains('macros')),
    );
    expect(
      () => BackupService.parseJson(
        '{"version":1,"remotes":[{"id":"x"}],"macros":[]}',
      ),
      formatError(contains('Remote 1 is invalid')),
    );
    expect(
      () => BackupService.parseJson(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'remotes': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'r1',
              'name': 'TV',
              'categoryId': 'not-a-category',
              'brand': 'X',
              'model': 'Y',
              'codeSetId': 'z',
              'room': 'Den',
            },
          ],
          'macros': <Object>[],
        }),
      ),
      formatError(contains('unknown category')),
    );
    expect(
      () => BackupService.parseJson(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'remotes': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'r1',
              'name': 'TV',
              'categoryId': 'tv',
              'brand': 'X',
              'model': 'Y',
              'codeSetId': 'z',
              'room': 'Den',
              'customButtons': 'nope',
            },
          ],
          'macros': <Object>[],
        }),
      ),
      formatError(contains('customButtons must be a list')),
    );
    expect(
      () => BackupService.parseJson(
        '{"version":1,"remotes":[],"macros":[{"id":"m","name":"M","steps":[{"remoteId":"r"}]}]}',
      ),
      formatError(contains('Macro 1 is invalid')),
    );
  });
}
