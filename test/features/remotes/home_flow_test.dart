import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/app.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/features/remotes/application/code_catalog_providers.dart';
import 'package:irvex/features/remotes/application/saved_remotes_controller.dart';
import 'package:irvex/features/remotes/application/setup_controller.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';
import 'package:irvex/features/remotes/presentation/shared/remote_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 60000)],
);

Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  FakeIrBridge? bridge,
  SavedRemotesRepository? repository,
  Size size = const Size(430, 932),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final container = ProviderContainer(
    overrides: [
      irBridgeProvider.overrideWithValue(
        bridge ?? FakeIrBridge(capabilities: _supported),
      ),
      savedRemotesRepositoryProvider.overrideWithValue(
        repository ?? InMemorySavedRemotesRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const IrvexApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openSamsungTest(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('add-remote-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('category-card-tv')));
  await tester.pumpAndSettle();
  await _tapVisible(tester, find.byKey(const Key('brand-tile-Samsung')));
  expect(find.text('Step 3 of 4'), findsOneWidget);
  expect(find.textContaining('Code set 1 of '), findsOneWidget);
}

Future<void> _sendAndAnswer(WidgetTester tester, {required bool yes}) async {
  await _tapVisible(tester, find.byKey(const Key('test-send-button')));
  expect(find.text('Did your device respond?'), findsOneWidget);
  await _tapVisible(
    tester,
    find.byKey(Key(yes ? 'test-answer-yes' : 'test-answer-no')),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'home shows seeded remotes grouped by room, favorites and diagnostics',
    (tester) async {
      final container = await _pumpApp(
        tester,
        repository: InMemorySavedRemotesRepository.seeded(),
      );

      expect(find.text('Remotes'), findsOneWidget);
      expect(find.byKey(const Key('add-remote-button')), findsOneWidget);
      expect(find.byKey(const Key('open-macros')), findsOneWidget);
      expect(find.byKey(const Key('open-backup')), findsOneWidget);
      expect(find.text('Favorites'), findsOneWidget);
      // The favorite card shows its room label and the room section repeats it.
      expect(find.text('Living Room'), findsNWidgets(2));
      expect(find.text('Bedroom'), findsOneWidget);
      // The favorite remote appears in Favorites and in its room.
      expect(find.text('Living Room TV'), findsNWidgets(2));
      expect(find.text('Bedroom TV'), findsOneWidget);

      // Toggling a favorite updates the Favorites section without opening it.
      await tester.tap(
        find.byKey(const Key('favorite-button-sample-bedroom-tv')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Remotes'), findsOneWidget);
      expect(find.text('Bedroom TV'), findsWidgets);
      expect(
        container
            .read(savedRemotesProvider)
            .requireValue
            .firstWhere((remote) => remote.id == 'sample-bedroom-tv')
            .isFavorite,
        isTrue,
      );

      // Kitchen is further down the grouped list.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Kitchen TV'),
        180,
        scrollable: scrollable,
      );
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Kitchen TV'), findsOneWidget);

      // Tapping a saved card opens the matching TV remote immediately.
      await tester.scrollUntilVisible(
        find.text('Living Room TV').first,
        -180,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Living Room TV').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tv-action-power')), findsOneWidget);
      expect(find.byKey(const Key('save-remote-submit')), findsNothing);
      expect(find.byKey(const Key('save-remote-bar')), findsNothing);
      expect(find.text('Living Room'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Remotes'),
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Remotes'), findsOneWidget);

      // The Phase 1 hardware test remains reachable from Home.
      await tester.tap(find.byKey(const Key('open-ir-test')));
      await tester.pumpAndSettle();
      expect(find.text('IR bridge test'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
    },
  );

  testWidgets(
    'empty home, category grid, brand search, empty category and not-listed sheet',
    (tester) async {
      final container = await _pumpApp(tester);

      expect(find.byKey(const Key('home-empty-state')), findsOneWidget);
      expect(find.text('No remotes yet'), findsOneWidget);
      expect(find.byKey(const Key('add-remote-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-remote-button')));
      await tester.pumpAndSettle();

      expect(find.text('What are you controlling?'), findsOneWidget);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      for (final category in DeviceCategory.values) {
        expect(
          find.byKey(Key('category-card-${category.id}')),
          findsOneWidget,
          reason: category.id,
        );
      }
      expect(find.text('130 brands · 373 code sets'), findsOneWidget);
      // Every device category except Other now ships with real code sets.
      expect(find.text('No codes yet'), findsOneWidget);

      // A non-TV category now lists only brands that have real codes.
      await _tapVisible(tester, find.byKey(const Key('category-card-fan')));
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.byKey(const Key('empty-brand-category')), findsNothing);
      expect(find.byKey(const Key('brand-search')), findsOneWidget);
      for (final brand in <String>[
        'Atomberg',
        'Bionaire',
        'Bush',
        'Dyson',
        'Honeywell',
        'Lasko',
      ]) {
        expect(
          find.byKey(Key('brand-tile-$brand')),
          findsOneWidget,
          reason: brand,
        );
      }
      expect(
        container.read(setupControllerProvider).category,
        DeviceCategory.fan,
      );

      // Back keeps the selected category.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        container.read(setupControllerProvider).category,
        DeviceCategory.fan,
      );

      // Other opens the custom builder instead of a fake brand list.
      await _tapVisible(tester, find.byKey(const Key('category-card-custom')));
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.byKey(const Key('empty-brand-category')), findsOneWidget);
      expect(find.text('Build a custom remote'), findsOneWidget);
      expect(find.byKey(const Key('brand-search')), findsNothing);
      expect(
        container.read(setupControllerProvider).category,
        DeviceCategory.custom,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const Key('category-card-tv')));
      expect(find.text('Which brand is your TV?'), findsOneWidget);
      expect(find.byKey(const Key('popular-brands')), findsOneWidget);
      expect(find.byKey(const Key('not-listed-button')), findsOneWidget);
      for (final brand in <String>[
        'Hisense',
        'Insignia',
        'LG',
        'Panasonic',
        'Philips',
        'Samsung',
        'Sharp',
        'Sony',
        'TCL',
        'Toshiba',
        'Vizio',
      ]) {
        expect(
          find.byKey(Key('brand-tile-$brand')),
          findsOneWidget,
          reason: brand,
        );
      }

      // Search filters the brand list and hides the Popular row.
      await tester.enterText(find.byKey(const Key('brand-search')), 'sam');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('brand-tile-Samsung')), findsOneWidget);
      expect(find.byKey(const Key('brand-tile-Sony')), findsNothing);
      expect(find.byKey(const Key('popular-brands')), findsNothing);
      await tester.tap(find.byKey(const Key('brand-search-clear-icon')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popular-brands')), findsOneWidget);

      // No-results state with clear-search action.
      await tester.enterText(find.byKey(const Key('brand-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('no-brand-results')), findsOneWidget);
      expect(find.text('No brands match “zzz”'), findsOneWidget);
      expect(find.byKey(const Key('brand-tile-Samsung')), findsNothing);
      await _tapVisible(tester, find.byKey(const Key('clear-brand-search')));
      expect(find.byKey(const Key('brand-tile-Samsung')), findsOneWidget);

      // "My brand isn't listed" offers generic codes and custom remote paths.
      await _tapVisible(tester, find.byKey(const Key('not-listed-button')));
      expect(find.text('My brand isn’t listed'), findsWidgets);
      expect(find.byKey(const Key('try-generic-codes')), findsOneWidget);
      expect(find.byKey(const Key('build-custom-remote')), findsOneWidget);
      await tester.tap(find.byKey(const Key('try-generic-codes')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Universal code search is not available for this category yet. You can build a custom remote instead.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('try-generic-codes')), findsNothing);
    },
  );

  testWidgets(
    'test step advances on No, preserves progress on Back and can restart',
    (tester) async {
      final container = await _pumpApp(tester);
      await _openSamsungTest(tester);

      expect(find.text('Did your device respond?'), findsNothing);
      await _sendAndAnswer(tester, yes: false);

      expect(find.textContaining('Code set 2 of '), findsOneWidget);
      expect(find.text('Did your device respond?'), findsNothing);
      expect(container.read(setupControllerProvider).codeSetIndex, 1);

      // Back to Brand keeps Samsung selected and code set 2 in progress.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Which brand is your TV?'), findsOneWidget);
      var draft = container.read(setupControllerProvider);
      expect(draft.brand, 'Samsung');
      expect(draft.codeSetIndex, 1);

      await _tapVisible(tester, find.byKey(const Key('brand-tile-Samsung')));
      expect(find.textContaining('Code set 2 of '), findsOneWidget);

      // Saying No on the final code set shows the exhausted state.
      final samsungSets = container
          .read(codeCatalogProvider)
          .requireValue
          .codeSetsFor(DeviceCategory.tv, 'Samsung');
      container
          .read(setupControllerProvider.notifier)
          .setCodeSetIndex(samsungSets.length - 1);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Code set ${samsungSets.length} of '),
        findsOneWidget,
      );
      await _sendAndAnswer(tester, yes: false);
      expect(find.byKey(const Key('test-exhausted')), findsOneWidget);
      expect(find.text('No response from those code sets'), findsOneWidget);

      // Start over returns to code set 1 and stage Power.
      await _tapVisible(tester, find.byKey(const Key('test-start-over')));
      expect(find.textContaining('Code set 1 of '), findsOneWidget);
      expect(find.text('Test Power'), findsOneWidget);
      expect(container.read(setupControllerProvider).codeSetIndex, 0);
    },
  );

  testWidgets(
    'full happy path: Category > Brand > Test > Remote > Save > Home > open',
    (tester) async {
      final bridge = FakeIrBridge(capabilities: _supported);
      final container = await _pumpApp(tester, bridge: bridge);
      await _openSamsungTest(tester);

      // Power test.
      await _sendAndAnswer(tester, yes: true);
      expect(bridge.transmissions, hasLength(1));
      expect(bridge.transmissions.single.frequencyHz, 38000);

      // Confirmation test: Volume +.
      expect(find.text('One more check'), findsOneWidget);
      expect(find.text('Test Volume +'), findsOneWidget);
      expect(find.textContaining('Code set 1 of '), findsOneWidget);
      expect(find.text('Did your device respond?'), findsNothing);
      await _sendAndAnswer(tester, yes: true);
      expect(bridge.transmissions, hasLength(2));
      expect(bridge.transmissions.last.frequencyHz, 38000);

      // Remote opens immediately with the Save sheet offered (step 4 of 4).
      expect(find.byKey(const Key('save-remote-submit')), findsOneWidget);
      expect(find.text('Save your remote'), findsOneWidget);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.byKey(const Key('tv-action-power')), findsOneWidget);

      // Name it, assign a room, mark favorite, and save.
      await tester.enterText(
        find.byKey(const Key('save-remote-name')),
        'Cinema TV',
      );
      await tester.pump();
      await _tapVisible(
        tester,
        find.byKey(const Key('save-room-Home Theater')),
      );
      await tester.tap(find.byKey(const Key('save-remote-favorite')));
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byKey(const Key('save-remote-submit')));

      // Saved on Home under Favorites and the chosen room.
      final saved = container.read(savedRemotesProvider).requireValue;
      expect(saved, hasLength(1));
      expect(saved.single.name, 'Cinema TV');
      expect(saved.single.room, 'Home Theater');
      expect(saved.single.isFavorite, isTrue);
      expect(saved.single.brand, 'Samsung');
      expect(saved.single.model, 'BN59-01301A');
      expect(saved.single.codeSetId, 'tv-samsung-bn59-01301a');
      expect(find.text('Remotes'), findsOneWidget);
      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text('Home Theater'), findsWidgets);
      expect(find.text('Cinema TV'), findsNWidgets(2));

      // Tapping the saved card opens it directly; no save prompt or save bar.
      await tester.tap(find.text('Cinema TV').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('save-remote-submit')), findsNothing);
      expect(find.byKey(const Key('save-remote-bar')), findsNothing);
      expect(find.byKey(const Key('tv-action-power')), findsOneWidget);
      expect(find.text('Cinema TV'), findsWidgets);

      await tester.tap(find.byKey(const Key('tv-action-power')));
      await tester.pumpAndSettle();
      expect(bridge.transmissions, hasLength(3));

      // Unfavorite from the remote app bar, then return Home.
      await tester.tap(find.byKey(const Key('remote-favorite-button')));
      await tester.pumpAndSettle();
      expect(
        container.read(savedRemotesProvider).requireValue.single.isFavorite,
        isFalse,
      );

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Favorites'), findsNothing);
      expect(find.text('Cinema TV'), findsOneWidget);
      expect(find.text('Home Theater'), findsOneWidget);
    },
  );

  testWidgets('full flow fits a 360dp phone without overflow', (tester) async {
    final bridge = FakeIrBridge(capabilities: _supported);
    await _pumpApp(tester, bridge: bridge, size: const Size(360, 780));
    expect(tester.takeException(), isNull);

    await _openSamsungTest(tester);
    expect(tester.takeException(), isNull);

    await _sendAndAnswer(tester, yes: true);
    expect(find.text('Test Volume +'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _sendAndAnswer(tester, yes: true);
    expect(find.text('Save your remote'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.byKey(const Key('save-remote-later')));
    expect(find.byKey(const Key('tv-action-power')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('tv-action-home')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home uses compact bento tiles for rooms with several remotes at 360dp',
    (tester) async {
      const remotes = <SavedRemote>[
        SavedRemote(
          id: 'den-samsung',
          name: 'Den TV',
          category: DeviceCategory.tv,
          brand: 'Samsung',
          model: 'BN59-01301A',
          codeSetId: 'tv-samsung-bn59-01301a',
          room: 'Den',
          isFavorite: true,
        ),
        SavedRemote(
          id: 'den-lg',
          name: 'Den LG',
          category: DeviceCategory.tv,
          brand: 'LG',
          model: '24LJ4840',
          codeSetId: 'tv-lg-24lj4840',
          room: 'Den',
          isFavorite: false,
        ),
        SavedRemote(
          id: 'den-tcl',
          name: 'Den TCL',
          category: DeviceCategory.tv,
          brand: 'TCL',
          model: '50S423',
          codeSetId: 'tv-tcl-50s423',
          room: 'Den',
          isFavorite: false,
        ),
      ];
      await _pumpApp(
        tester,
        repository: InMemorySavedRemotesRepository(initial: remotes),
        size: const Size(360, 780),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Den TV'), findsNWidgets(2));
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Den TCL'),
        160,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('remote-card-den-samsung')), findsWidgets);
      expect(find.byKey(const Key('remote-card-den-lg')), findsOneWidget);
      expect(find.byKey(const Key('remote-card-den-tcl')), findsOneWidget);
      expect(find.text('Den LG'), findsOneWidget);
      expect(find.text('Den TCL'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('saved card flies its emblem via a unique Hero into the remote', (
    tester,
  ) async {
    await _pumpApp(tester, repository: InMemorySavedRemotesRepository.seeded());

    // Each card has a unique tag: favorites copies use a different prefix from
    // the room copies, so the duplicate favorite remote cannot collide.
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Kitchen TV'),
      180,
      scrollable: scrollable,
    );
    expect(find.byType(Hero), findsNWidgets(4));
    await tester.scrollUntilVisible(
      find.text('Living Room TV').first,
      -180,
      scrollable: scrollable,
    );

    await tester.tap(find.text('Living Room TV').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tv-remote-body')), findsOneWidget);
    expect(find.byKey(const Key('remote-ambient-backdrop')), findsOneWidget);
    final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
    expect(
      heroes.any((hero) => hero.tag == 'remote-favorite-sample-living-room-tv'),
      isTrue,
    );
  });

  testWidgets('no-IR-emitter state disables testing and explains why', (
    tester,
  ) async {
    final bridge = FakeIrBridge(capabilities: const IrCapabilities.noEmitter());
    await _pumpApp(tester, bridge: bridge);
    await _openSamsungTest(tester);

    expect(find.byKey(const Key('no-ir-emitter-banner')), findsOneWidget);
    expect(find.text('No IR emitter detected'), findsOneWidget);

    final sendButton = tester.widget<RemoteButton>(
      find.byKey(const Key('test-send-button')),
    );
    expect(sendButton.onPressed, isNull);

    await tester.tap(find.byKey(const Key('test-send-button')));
    await tester.pumpAndSettle();
    expect(bridge.transmissions, isEmpty);
    expect(find.text('Did your device respond?'), findsNothing);
  });

  testWidgets('theme toggle switches Home from dark-first to light', (
    tester,
  ) async {
    await _pumpApp(tester);
    final before = Theme.of(
      tester.element(find.byKey(const Key('add-remote-button'))),
    ).brightness;
    expect(before, Brightness.dark);

    await tester.tap(find.byKey(const Key('theme-mode-toggle')));
    await tester.pumpAndSettle();

    final after = Theme.of(
      tester.element(find.byKey(const Key('add-remote-button'))),
    ).brightness;
    expect(after, Brightness.light);
  });
}
