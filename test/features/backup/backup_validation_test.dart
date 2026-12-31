import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/features/backup/backup_service.dart';
import 'package:irvex/features/macros/domain/macro.dart';

void main() {
  Matcher formatError(Object messageMatcher) => throwsA(
    isA<FormatException>().having(
      (error) => error.message,
      'message',
      messageMatcher,
    ),
  );

  test('rejects oversized backup payloads', () {
    final huge =
        '{"version":1,"remotes":[],"macros":[]}'
        '${' ' * BackupService.maxBackupCharacters}';
    expect(
      () => BackupService.parseJson(huge),
      formatError(contains('too large')),
    );
  });

  test('rejects backups with too many items', () {
    final json = jsonEncode(<String, dynamic>{
      'version': 1,
      'remotes': List<Object?>.filled(BackupService.maxItems + 1, null),
      'macros': <Object?>[],
    });
    expect(
      () => BackupService.parseJson(json),
      formatError(contains('more than')),
    );
  });

  test('rejects malformed non-object macro steps and long delays', () {
    expect(
      () => BackupService.parseJson(
        '{"version":1,"remotes":[],"macros":[{"id":"m","name":"M","steps":[1]}]}',
      ),
      formatError(contains('Macro 1 is invalid')),
    );
    expect(
      () => BackupService.parseJson(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'remotes': <Object?>[],
          'macros': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'm',
              'name': 'M',
              'steps': <Map<String, dynamic>>[
                <String, dynamic>{
                  'remoteId': 'r',
                  'actionId': 'power',
                  'label': 'Power',
                  'delayMs': MacroStep.maxDelayMs + 1,
                },
              ],
            },
          ],
        }),
      ),
      formatError(contains('Macro 1 is invalid')),
    );
  });

  test('rejects custom button patterns above the safety limit', () {
    final json = jsonEncode(<String, dynamic>{
      'version': 1,
      'remotes': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'r1',
          'name': 'Custom',
          'categoryId': 'custom',
          'brand': 'Custom',
          'model': 'One button',
          'codeSetId': 'custom',
          'room': 'Den',
          'customButtons': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'b1',
              'label': 'Big',
              'carrierFrequencyHz': 38000,
              'pattern': List<int>.filled(4100, 560),
            },
          ],
        },
      ],
      'macros': <Object?>[],
    });
    expect(
      () => BackupService.parseJson(json),
      formatError(contains('Remote 1 is invalid')),
    );
  });
}
