import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/method_channel_ir_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(MethodChannelIrBridge.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;

  void mockChannel(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(() {
    calls = <MethodCall>[];
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('getCapabilities', () {
    test('returns sorted carrier ranges when an emitter exists', () async {
      mockChannel((call) async {
        switch (call.method) {
          case 'hasIrEmitter':
            return true;
          case 'getCarrierFrequencies':
            return <Object?>[
              <String, Object?>{'min': 36000, 'max': 40000},
              <String, Object?>{'min': 30000, 'max': 30000},
            ];
          default:
            fail('Unexpected method ${call.method}');
        }
      });

      final capabilities = await const MethodChannelIrBridge()
          .getCapabilities();

      expect(capabilities.hasEmitter, isTrue);
      expect(capabilities.ranges, const <CarrierRange>[
        CarrierRange(minHz: 30000, maxHz: 30000),
        CarrierRange(minHz: 36000, maxHz: 40000),
      ]);
      expect(capabilities.isKnownUnsupported(38000), isFalse);
      expect(capabilities.isKnownUnsupported(30000), isFalse);
      expect(capabilities.isKnownUnsupported(56000), isTrue);
      expect(calls.map((c) => c.method), <String>[
        'hasIrEmitter',
        'getCarrierFrequencies',
      ]);
    });

    test('does not request ranges when no emitter exists', () async {
      mockChannel((call) async {
        expect(call.method, 'hasIrEmitter');
        return false;
      });

      final capabilities = await const MethodChannelIrBridge()
          .getCapabilities();

      expect(capabilities.hasEmitter, isFalse);
      expect(capabilities.ranges, isEmpty);
      expect(capabilities.isKnownUnsupported(38000), isFalse);
      expect(calls, hasLength(1));
    });

    test('treats empty ranges as unknown, not unsupported', () async {
      mockChannel((call) async {
        return call.method == 'hasIrEmitter' ? true : <Object?>[];
      });

      final capabilities = await const MethodChannelIrBridge()
          .getCapabilities();

      expect(capabilities.hasEmitter, isTrue);
      expect(capabilities.ranges, isEmpty);
      expect(capabilities.isKnownUnsupported(56000), isFalse);
    });

    test('maps NO_IR_EMITTER platform errors to noEmitter', () async {
      mockChannel((call) async {
        throw PlatformException(
          code: IrErrorCode.noIrEmitter,
          message: 'No emitter on this device.',
        );
      });

      await expectLater(
        const MethodChannelIrBridge().getCapabilities(),
        throwsA(
          isA<IrException>()
              .having((e) => e.kind, 'kind', IrFailureKind.noEmitter)
              .having(
                (e) => e.message,
                'message',
                'No emitter on this device.',
              ),
        ),
      );
    });

    test('maps a missing plugin to the unavailable failure', () async {
      final bridge = MethodChannelIrBridge(
        const MethodChannel('dev.irvex/ir_missing_for_test'),
      );

      await expectLater(
        bridge.getCapabilities(),
        throwsA(
          isA<IrException>().having(
            (e) => e.kind,
            'kind',
            IrFailureKind.unavailable,
          ),
        ),
      );
    });

    test('rejects malformed range data with a clear error', () async {
      mockChannel((call) async {
        return call.method == 'hasIrEmitter'
            ? true
            : <Object?>[
                <String, Object?>{'min': 'fast', 'max': 40000},
              ];
      });

      await expectLater(
        const MethodChannelIrBridge().getCapabilities(),
        throwsA(
          isA<IrException>().having(
            (e) => e.kind,
            'kind',
            IrFailureKind.unknown,
          ),
        ),
      );
    });
  });

  group('transmit', () {
    test('sends the frequency and microsecond pattern unchanged', () async {
      mockChannel((call) async => null);
      const pattern = <int>[9000, 4500, 560, 560, 560, 1690];

      await const MethodChannelIrBridge().transmit(
        frequencyHz: 38000,
        pattern: pattern,
      );

      expect(calls, hasLength(1));
      expect(calls.single.method, 'transmit');
      expect(calls.single.arguments, <String, Object>{
        'frequency': 38000,
        'pattern': pattern,
      });
    });

    test('rejects an odd pattern before touching the channel', () async {
      mockChannel((call) async => fail('Channel must not be called.'));

      await expectLater(
        const MethodChannelIrBridge().transmit(
          frequencyHz: 38000,
          pattern: const <int>[9000, 4500, 560],
        ),
        throwsA(
          isA<IrException>().having(
            (e) => e.kind,
            'kind',
            IrFailureKind.invalidRequest,
          ),
        ),
      );
      expect(calls, isEmpty);
    });

    test('rejects empty, zero and negative durations', () async {
      mockChannel((call) async => fail('Channel must not be called.'));

      for (final pattern in <List<int>>[
        <int>[],
        <int>[0, 560],
        <int>[560, -1],
      ]) {
        await expectLater(
          const MethodChannelIrBridge().transmit(
            frequencyHz: 38000,
            pattern: pattern,
          ),
          throwsA(
            isA<IrException>().having(
              (e) => e.kind,
              'kind',
              IrFailureKind.invalidRequest,
            ),
          ),
        );
      }
      expect(calls, isEmpty);
    });

    test(
      'maps UNSUPPORTED_FREQUENCY and exposes the supported ranges',
      () async {
        mockChannel((call) async {
          throw PlatformException(
            code: IrErrorCode.unsupportedFrequency,
            message: "This phone's IR emitter does not support 56000 Hz.",
            details: <String, Object?>{
              'frequency': 56000,
              'ranges': <Object?>[
                <String, Object?>{'min': 30000, 'max': 40000},
              ],
            },
          );
        });

        await expectLater(
          const MethodChannelIrBridge().transmit(
            frequencyHz: 56000,
            pattern: const <int>[1000, 1000],
          ),
          throwsA(
            isA<IrException>()
                .having(
                  (e) => e.kind,
                  'kind',
                  IrFailureKind.unsupportedFrequency,
                )
                .having((e) => e.frequencyHz, 'frequencyHz', 56000)
                .having((e) => e.supportedRanges, 'supportedRanges', const [
                  CarrierRange(minHz: 30000, maxHz: 40000),
                ])
                .having(
                  (e) => e.message,
                  'message',
                  contains('does not support 56000 Hz'),
                ),
          ),
        );
      },
    );

    test('maps driver errors and permission failures', () async {
      final cases = <String, IrFailureKind>{
        IrErrorCode.permissionDenied: IrFailureKind.permissionDenied,
        IrErrorCode.transmitFailed: IrFailureKind.transmitFailed,
        IrErrorCode.irUnavailable: IrFailureKind.unavailable,
      };

      for (final entry in cases.entries) {
        mockChannel((call) async {
          throw PlatformException(code: entry.key, message: 'failed');
        });

        await expectLater(
          const MethodChannelIrBridge().transmit(
            frequencyHz: 38000,
            pattern: const <int>[1000, 1000],
          ),
          throwsA(
            isA<IrException>().having((e) => e.kind, 'kind', entry.value),
          ),
        );
      }
    });
  });

  test('CarrierRange validates and compares values', () {
    expect(
      const CarrierRange(minHz: 30000, maxHz: 40000).contains(30000),
      isTrue,
    );
    expect(
      const CarrierRange(minHz: 30000, maxHz: 40000).contains(40001),
      isFalse,
    );
    expect(
      const CarrierRange(minHz: 30000, maxHz: 40000),
      const CarrierRange(minHz: 30000, maxHz: 40000),
    );
    expect(
      () => CarrierRange.fromPlatform(<String, Object?>{
        'min': 40000,
        'max': 30000,
      }),
      throwsFormatException,
    );
  });
}
