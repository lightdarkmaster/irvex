# IR engine (Phase 2)

Pure-Dart protocol encoders and importers. No Flutter widgets, platform
channels, or hardware access are used here, so every behaviour is covered by
fast host tests.

## Signal convention

Every encoder returns an `IrSignal`:

- `carrierFrequencyHz` — the protocol's nominal carrier, overridable per call.
- `protocol` — one of `IrProtocol` (`NEC`, `NECext`, `Samsung32`, `SIRC`,
  `SIRC15`, `SIRC20`, `RC5`, `RC5X`, `RC6`, `Kaseikyo`, `RAW`).
- `pattern` — alternating **on/off durations in microseconds**.

`pattern` always:

1. starts with an on/mark duration,
2. has an even number of entries,
3. contains only positive values,
4. ends with an off/space duration, including the protocol's idle gap.

The list is unmodifiable. This is exactly the shape expected by
`IrBridge.transmit(frequencyHz: signal.carrierFrequencyHz, pattern:
signal.pattern)` and by Android's `ConsumerIrManager.transmit`, which rejects
odd-length patterns.

```dart
final signal = NecEncoder.encode(address: 0x04, command: 0x08);
await bridge.transmit(
  frequencyHz: signal.carrierFrequencyHz,
  pattern: signal.pattern,
);
```

## Protocol summary

| Encoder | Carrier | Frame | Default period / repetition |
| --- | ---: | --- | --- |
| `NecEncoder.encode` | 38 kHz | 9 ms mark, 4.5 ms space, 32 pulse-distance bits LSB-first (0 = 560/560 us, 1 = 560/1690 us), 560 us stop mark | 110 ms; `repeats` appends dedicated 9 ms/2.25 ms/560 us repeat frames |
| `NecEncoder.encodeExtended` | 38 kHz | 16-bit address, 8-bit command, inverted command. `sixteenBitCommand: true` selects Flipper's `NECext` variant (16-bit command, no inverse) | 110 ms; same repeat frame |
| `SamsungEncoder.encode` | 38 kHz | 4.5 ms/4.5 ms leader, 32 bits LSB-first (560/560, 560/1690), 560 us stop mark. 8-bit address sent twice; 16-bit address low byte then high byte; command + inverse | 108 ms; `repeats` appends full frames |
| `SircEncoder.encode` | 40 kHz | 2400/600 us leader, bits LSB-first: 7 command bits then 5/8/13 address bits; 0 = 600/600 us, 1 = 1200/600 us | 45 ms; `frames` defaults to 3 (Sony receivers expect repeated frames) |
| `Rc5Encoder.encode` | 36 kHz | 14 Manchester bits MSB-first: S1=1, S2=1 (RC5) or S2=0 (RC5X command bit 6 set), toggle, 5-bit address, 6-bit command. 1 = space/mark, 0 = mark/space | 113.792 ms (128 × 889 us); `repeats` appends full frames |
| `Rc6Encoder.encode` | 36 kHz | Leader 6T mark + 2T space, start bit 1, mode 000, double-width trailer/toggle, 8-bit address, 8-bit command MSB-first. 1 = mark/space, 0 = space/mark, T = 444 us | One frame plus 6T signal-free time as the trailing off duration |
| `KaseikyoEncoder.encode` | 37 kHz | 3456/1728 us leader, 48 bits LSB-first (1 = 432/1296 us, 0 = 432/432 us), 432 us stop mark; 16-bit vendor, 4-bit genre1, 4-bit genre2, 10-bit data, 2-bit id, vendor parity and XOR byte | 130 ms; `repeats` appends full frames |
| `KaseikyoEncoder.encodePanasonic` | 37 kHz | Panasonic vendor 0x2002 with 12-bit Kaseikyo address + 8-bit command convention | Same as Kaseikyo |
| `KaseikyoEncoder.encodeFlipper` | 37 kHz | Flipper's 26-bit Kaseikyo address + 10-bit command packing | Same as Kaseikyo |
| `RawEncoder.encode` | caller | Captured timings in microseconds. Odd-length captures get a trailing off gap (default 10 ms); even captures are unchanged | No automatic repeats |

### NEC variants

- **Standard NEC**: `encode(address: 0..255, command: 0..255)` sends
  `address, ~address, command, ~command` LSB-first.
- **Extended NEC (standard)**: `encodeExtended(address: 0..65535, command:
  0..255)` sends `addressLow, addressHigh, command, ~command` LSB-first.
- **Flipper `NECext`**: `encodeExtended(..., sixteenBitCommand: true)` sends
  `addressLow, addressHigh, commandLow, commandHigh` verbatim. Flipper's
  parsed format stores both address and command as four little-endian bytes
  without requiring complement bytes, so its importer uses this variant.

### RC5 / RC6 notes

- RC5's S1 is space-then-mark. The leading space happens before the first
  observable mark and is omitted from the pattern. When frames are repeated,
  the mark-to-mark spacing is still 128 half-bits (113.792 ms).
- RC5 commands 0x00–0x3F produce standard RC5; 0x40–0x7F produce RC5X with S2
  transmitted as 0 (the inverted seventh command bit). This is the 7-bit
  command form used by Flipper's `RC5X` parsed protocol.
- RC6 is mode 0 only. A 1 is mark-then-space and a 0 is space-then-mark (the
  opposite of RC5). The trailer/toggle is double width (2T+2T). The pattern
  ends with the 6T (2664 us) signal-free time. RC6A/mode 6 and other OEM modes
  are not encoded.

### Panasonic / Kaseikyo fields

On-wire bytes, each sent least-significant bit first:

```text
 byte 0: vendor ID bits 0..7
 byte 1: vendor ID bits 8..15
 byte 2: (genre1 << 4) | vendorParity
 byte 3: (data[3:0] << 4) | genre2
 byte 4: (id << 6) | data[9:4]
 byte 5: byte2 ^ byte3 ^ byte4
```

`vendorParity` is the XOR of all four nibbles of the 16-bit vendor ID.
Panasonic uses vendor ID `0x2002`. The field packing matches Flipper's
`infrared_decoder_kaseikyo.c` / encoder and its `.ir` files.

## Importers

### Flipper `.ir` — `FlipperIrImporter.parse(String source)`

Supports `Filetype: IR signals file` and `IR library file`, `Version: 1`.

- **Parsed signals**: `NEC`, `NECext`, `Samsung32`, `SIRC`, `SIRC15`, `SIRC20`,
  `RC5`, `RC5X`, `RC6`, `Kaseikyo`. Address and command are read as four
  little-endian hex bytes, encoded into a transmit-ready `IrSignal`, and
  validated against the protocol's field widths. Toggle bits that are not
  stored in `.ir` default to 0. SIRC imports include the default three frames.
- **Raw signals**: `frequency`, `duty_cycle` and up to 1024 `data` timings are
  parsed. An odd timing count gets the 10 ms trailing off gap; an even count is
  kept verbatim. `duty_cycle` is preserved as metadata because Android's
  `ConsumerIrManager` does not expose duty-cycle control.
- **Rejected with a clear `IrImportException`**: other protocols (`NEC42`,
  `NEC42ext`, `RCA`, `Pioneer`), malformed headers, missing/duplicate/unknown
  fields, out-of-range values, more than 1024 raw timings, and unsupported
  versions. Nothing is guessed or truncated.

### Pronto Hex — `ProntoHexImporter.parse(String input)`

Supports raw modulated `0000` codes, including both the once sequence and the
optional repeat sequence:

- Carrier frequency = `round(1_000_000 / (word1 * 0.241246))` Hz.
- Each burst-pair word is converted to microseconds using
  `word1 * 0.241246` us per carrier period.
- `ProntoCode.signal` contains the once sequence, or the repeat sequence when
  the once sequence is empty. `ProntoCode.repeatPattern` preserves the repeat
  sequence separately for hold-to-repeat handling. Pair counts are exposed.
- Unmodulated `0100`, compressed short forms such as `900A`, zero timings,
  mismatched word counts, and carrier frequencies outside 10 kHz–1 MHz are
  rejected with word-indexed errors.

## Air-conditioner full-state encoding (Phase 5)

`MideaAcEncoder.encode(AcState state, {AcState? previousState})` encodes the
complete air-conditioner state rather than independent increment buttons:

- Carrier 38 kHz; each frame is a 48-bit payload (6 bytes) followed by the
  same 6 bytes inverted.
- `B5 = 0xA1`; `B4 = mode | (fan << 3) | (sleep << 6) | (power << 7)`;
  `B3 = ((temperatureC - 17) & 0x1F) | 0x40`;
  `B2 = 0x7F` when the timer is off or `1 | ((timerHours * 2) << 1)`;
  `B1 = 0xFF`; `B0` is the checksum byte.
- Timings: 4480/4480 us header, 560 us bit mark, 1680 us one space, 560 us zero
  space, 560 us footer, 5600 us inter-frame gap and 40000 us message gap.
- Swing and turbo changes append Midea's special toggle frames
  (`A2 01 FF FF FF 7C` and `A2 09 FF FF FF 74`) after the state frame.
- Checksum tests use capture bytes from the public Midea protocol discussion
  (`A1A368FFFF45` → checksum `0x45`, `A18368FFFF65` → `0x65`).
- The Midea encoder is a clean-room implementation from the public protocol
  fields and IRremoteESP8266's `ir_Midea.h` documentation / issue #1342. No
  GPL-3.0 source was copied into this project.

`docs/phase-4-6.md` lists the supported AC controls and the provisional Midea /
Generic profile exposure.

## References

Protocol timing and format sources used for the implementations and test
vectors:

- Renesas AN-1184, *Remote Control IR Receiver/Decoder* (NEC timing, repeat
  code, extended NEC):
  https://www.renesas.com/en/document/apn/1184-remote-control-ir-receiver-decoder
- SB-Projects, *Philips RC-5 Protocol*:
  https://sbprojects.net/knowledge/ir/rc5.php
- SB-Projects, *Philips RC-6 Protocol*:
  https://www.sbprojects.net/knowledge/ir/rc6.php
- Righto.com, *Understanding Sony IR remote codes* (Sony STOP vector:
  device 0x11, command 0x38, transmitted bits `000111010001`):
  https://www.righto.com/2010/03/understanding-sony-ir-remote-codes-lirc.html
- Arduino-IRremote:
  - `src/ir_Samsung.hpp` — Samsung32 timing and bytes
  - `src/ir_Kaseikyo.hpp` — Kaseikyo/Panasonic timing and worked 0xFF1/0x76
    example
  - `src/ir_RC5_RC6.hpp` — RC5/RC6 Manchester coding and RC6 mode 0 layout
  - `examples/SendProntoDemo/SendProntoDemo.ino` — Pronto once/repeat example
  https://github.com/Arduino-IRremote/Arduino-IRremote
- Flipper Zero firmware, infrared encoder/decoder constants and
  `infrared_decoder_kaseikyo.c`:
  https://github.com/flipperdevices/flipperzero-firmware/tree/dev/lib/infrared/encoder_decoder
- Flipper developer docs, *Infrared File Format*:
  https://developer.flipper.net/flipperzero/doxygen/infrared_file_format.html
- Remote Central, *The Pronto's IR Code Format*:
  https://www.remotecentral.com/features/irdisp2.htm
- hifi-remote.com, *Pronto IR Formats*:
  https://hifi-remote.com/wiki/index.php/Pronto_IR_Formats
- Midea 48-bit air-conditioner protocol fields (used as documentation only,
  no GPL source copied): IRremoteESP8266 `src/ir_Midea.h` and issue #1342:
  https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_Midea.h

## Code database license note

The local catalog now bundles 60 code sets from
[Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB) pinned at commit
`677dcea60a8bcfb4071062bbb6bf518768505628`. Its `LICENSE` is **CC0 1.0
Universal** (`assets/irdb/LICENSE-Flipper-IRDB.txt`) and its README states
submissions are licensed under CC0-1.0 while commits prior to
`2319685f2cbf0cd3f809609622cade14d24fb819` are not covered. Every bundled
Flipper file comes from the pinned commit, which is after that cutoff; the
manifest records per-file source paths and URLs. The two AC profiles are not
Flipper files and are documented separately in `docs/phase-4-6.md`.
