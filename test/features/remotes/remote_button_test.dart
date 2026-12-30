import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/settings/ui_settings.dart';
import 'package:irvex/features/remotes/presentation/shared/remote_button.dart';
import 'package:material_ui/material_ui.dart';

const _accent = Color(0xFFFF7A45);

Future<ProviderContainer> _pumpButton(
  WidgetTester tester, {
  required Future<void> Function()? onPressed,
  bool repeatable = true,
  double size = 64,
  RemoteButtonFinish finish = RemoteButtonFinish.glass,
}) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: RemoteButton(
              key: const Key('remote-button'),
              label: 'Volume +',
              semanticLabel: 'Volume up',
              icon: Icons.volume_up_rounded,
              accentColor: _accent,
              size: size,
              repeatable: repeatable,
              finish: finish,
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

double _foregroundScale(WidgetTester tester) {
  final transforms = tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byKey(const Key('remote-button')),
          matching: find.byType(Transform),
        ),
      )
      .toList();
  return transforms
      .map((transform) {
        final matrix = transform.transform;
        final sx = matrix.entry(0, 0);
        final sy = matrix.entry(1, 1);
        return sx < sy ? sx : sy;
      })
      .reduce((a, b) => a < b ? a : b);
}

dynamic _buttonPainter(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find
        .descendant(
          of: find.byKey(const Key('remote-button')),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return paint.painter;
}

void main() {
  testWidgets('has a 48dp+ target, visible label and screen-reader semantics', (
    tester,
  ) async {
    await _pumpButton(tester, onPressed: () async {});

    final size = tester.getSize(find.byKey(const Key('remote-button')));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size, const Size(64, 64));
    expect(find.text('Volume +'), findsOneWidget);

    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byKey(const Key('remote-button')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.button, isTrue);
    expect(semantics.properties.enabled, isTrue);
    expect(semantics.properties.label, 'Volume up');
    expect(semantics.properties.hint, 'Press and hold to repeat');
    expect(semantics.properties.onTap, isNotNull);
  });

  testWidgets('spring press sinks the face and sends once without waiting', (
    tester,
  ) async {
    var calls = 0;
    await _pumpButton(tester, onPressed: () async => calls++);

    final center = tester.getCenter(find.byKey(const Key('remote-button')));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));

    // Spring is partway (or has overshot) into the pressed state, so the
    // foreground is visibly scaled down.
    expect(_foregroundScale(tester), lessThan(0.99));
    expect(_buttonPainter(tester).pressed.value, greaterThan(0.2));
    expect(calls, 0);

    await gesture.up();
    // IR callback fires right away; it does not wait for the spring to settle.
    expect(calls, 1);
    await tester.pumpAndSettle();

    expect(_foregroundScale(tester), closeTo(1.0, 0.001));
    expect(_buttonPainter(tester).pressed.value, closeTo(0.0, 0.001));
  });

  testWidgets('disabled buttons keep size and semantics but do not fire', (
    tester,
  ) async {
    await _pumpButton(tester, onPressed: null);

    expect(
      tester.getSize(find.byKey(const Key('remote-button'))),
      const Size(64, 64),
    );
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byKey(const Key('remote-button')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.enabled, isFalse);
    expect(semantics.properties.onTap, isNull);

    await tester.tap(find.byKey(const Key('remote-button')));
    await tester.pump();
  });

  testWidgets('holding a repeatable button keeps sending until release', (
    tester,
  ) async {
    var calls = 0;
    await _pumpButton(tester, onPressed: () async => calls++);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('remote-button'))),
    );
    await tester.pump(const Duration(milliseconds: 550));
    expect(calls, greaterThanOrEqualTo(1));

    await tester.pump(const Duration(milliseconds: 100));
    final callsWhileHeld = calls;
    expect(callsWhileHeld, greaterThanOrEqualTo(3));

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 250));
    expect(calls, callsWhileHeld);
  });

  testWidgets('semantics onTap sends without a pointer gesture', (
    tester,
  ) async {
    var calls = 0;
    await _pumpButton(tester, onPressed: () async => calls++);
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byKey(const Key('remote-button')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    semantics.properties.onTap!();
    await tester.pump();
    expect(calls, 1);
  });

  testWidgets('reduce motion makes the press feedback instant', (tester) async {
    final container = await _pumpButton(tester, onPressed: () async {});
    container.read(uiSettingsProvider.notifier).setReduceMotion(true);
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('remote-button'))),
    );
    await tester.pump();
    expect(_buttonPainter(tester).pressed.value, closeTo(1.0, 0.001));
    expect(_foregroundScale(tester), closeTo(0.96, 0.001));

    await gesture.up();
    await tester.pump();
    expect(_buttonPainter(tester).pressed.value, closeTo(0.0, 0.001));
  });

  testWidgets('flat low-power mode strips blur/bevel fields from the button', (
    tester,
  ) async {
    final container = await _pumpButton(
      tester,
      onPressed: () async {},
      finish: RemoteButtonFinish.rubber,
    );
    container.read(uiSettingsProvider.notifier).setFlatMode(true);
    await tester.pump();

    expect(_buttonPainter(tester).flatMode, isTrue);
    await tester.tap(find.byKey(const Key('remote-button')));
    await tester.pump();
  });

  testWidgets('emits a light haptic tick on press and medium on hold', (
    tester,
  ) async {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add('${call.arguments}');
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pumpButton(tester, onPressed: () async {});
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('remote-button'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(calls, contains('HapticFeedbackType.lightImpact'));

    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, contains('HapticFeedbackType.mediumImpact'));
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
