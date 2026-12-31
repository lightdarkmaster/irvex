import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/features/remotes/application/ir_transmitter.dart';

import '../../helpers/fake_ir_bridge.dart';

void main() {
  test('hides unexpected platform error details from the user', () async {
    final bridge = FakeIrBridge(
      capabilities: const IrCapabilities(hasEmitter: true, ranges: []),
      onTransmit: (_, _) async => throw StateError('internal driver secret'),
    );
    final signal = RawEncoder.encode(
      carrierFrequencyHz: 38000,
      timings: const <int>[9000, 4500, 560],
    );

    await expectLater(
      IrTransmitter(bridge).send(signal),
      throwsA(
        isA<IrSendException>()
            .having((error) => error.kind, 'kind', IrFailureKind.unknown)
            .having(
              (error) => error.message,
              'message',
              isNot(contains('internal driver secret')),
            ),
      ),
    );
  });

  test('rejects timing patterns above the safety limit', () {
    expect(
      () => RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: List<int>.filled(IrPattern.maxLength + 1, 560),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
