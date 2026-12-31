import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/app_theme.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/features/backup/presentation/backup_screen.dart';
import 'package:irvex/features/ir_test/presentation/ir_test_screen.dart';
import 'package:irvex/features/macros/data/macro_repository.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/macros/presentation/macros_screen.dart';
import 'package:irvex/features/remotes/application/code_catalog_providers.dart';
import 'package:irvex/features/remotes/application/saved_remotes_controller.dart';
import 'package:irvex/features/remotes/application/setup_controller.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/code_set.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';
import 'package:irvex/features/remotes/presentation/ac/ac_remote_screen.dart';
import 'package:irvex/features/remotes/presentation/custom/custom_remote_screens.dart';
import 'package:irvex/features/remotes/presentation/devices/fixed_device_screens.dart';
import 'package:irvex/features/remotes/presentation/home/home_screen.dart';
import 'package:irvex/features/remotes/presentation/setup/brand_screen.dart';
import 'package:irvex/features/remotes/presentation/setup/category_screen.dart';
import 'package:irvex/features/remotes/presentation/setup/test_screen.dart';
import 'package:irvex/features/remotes/presentation/shared/glass.dart';
import 'package:irvex/features/remotes/presentation/shared/remote_settings_sheet.dart';
import 'package:irvex/features/remotes/presentation/shared/save_remote_sheet.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 60000)],
);

const _sizes = <Size>[
  Size(320, 640),
  Size(360, 780),
  Size(412, 915),
];
const _scales = <double>[1.0, 1.5];

const _longName =
    'Living Room Home Cinema Television Receiver Deluxe Edition With Extra Words';
const _longBrand = 'Harman Kardon International Electronics';
const _longModel = 'AVR-8500-HDMI-EXTENDED-MODEL-REVISION-TWO';

SavedRemote _longRemote({
  String id = 'long-tv',
  DeviceCategory category = DeviceCategory.tv,
  String codeSetId = 'tv-samsung-bn59-01301a',
  bool favorite = true,
  List<CustomRemoteButton> buttons = const <CustomRemoteButton>[],
}) {
  return SavedRemote(
    id: id,
    name: _longName,
    category: category,
    brand: _longBrand,
    model: _longModel,
    codeSetId: codeSetId,
    room: 'Living Room With A Very Long Name',
    isFavorite: favorite,
    customButtons: buttons,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  required Size size,
  required double textScale,
  List<dynamic> overrides = const <dynamic>[],
  bool settle = true,
  bool scrollThrough = true,
  void Function(ProviderContainer container)? beforePump,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final container = ProviderContainer(
    overrides: <dynamic>[
      irBridgeProvider.overrideWithValue(
        FakeIrBridge(capabilities: _supported),
      ),
      ...overrides,
    ].cast(),
  );
  addTearDown(container.dispose);
  beforePump?.call(container);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: screen,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  expect(
    tester.takeException(),
    isNull,
    reason:
        'Overflow/exception at ${size.width.toInt()}dp, text scale $textScale',
  );

  if (scrollThrough) {
    for (var step = 0; step < 10; step++) {
      final states = tester.stateList<ScrollableState>(
        find.byType(Scrollable),
      );
      if (states.isEmpty) {
        break;
      }
      var moved = false;
      for (final state in states) {
        final position = state.position;
        if (position.axisDirection != AxisDirection.down &&
            position.axisDirection != AxisDirection.up) {
          continue;
        }
        if (position.maxScrollExtent > position.pixels) {
          position.jumpTo(
            (position.pixels + 360).clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
          );
          moved = true;
        }
      }
      if (!moved) {
        break;
      }
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason:
            'Scrolled overflow at ${size.width.toInt()}dp, text scale $textScale',
      );
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CodeCatalog catalog;

  setUpAll(() async {
    catalog = await const AssetSampleCodeCatalogRepository().load();
  });

  Future<void> forEachPhone(
    WidgetTester tester,
    String label,
    Future<void> Function(Size size, double scale) body,
  ) async {
    for (final size in _sizes) {
      for (final scale in _scales) {
        await body(size, scale);
        expect(
          tester.takeException(),
          isNull,
          reason: '$label overflowed at ${size.width.toInt()}dp / $scale',
        );
      }
    }
  }

  testWidgets('home fits narrow widths and enlarged text with long names', (
    tester,
  ) async {
    await forEachPhone(tester, 'Home', (size, scale) async {
      final remotes = <SavedRemote>[
        _longRemote(id: 'long-fav', favorite: true),
        _longRemote(id: 'long-room-1', favorite: false),
        _longRemote(
          id: 'long-room-2',
          category: DeviceCategory.light,
          codeSetId: 'led-lethe-24-key',
          favorite: false,
        ),
      ];
      await _pumpScreen(
        tester,
        const HomeScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => catalog),
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(initial: remotes),
          ),
        ],
      );
      for (final key in <String>[
        'theme-mode-toggle',
        'open-macros',
        'open-backup',
        'open-ir-test',
        'favorite-button-long-fav',
      ]) {
        final target = find.byKey(Key(key));
        if (target.evaluate().isEmpty) {
          continue;
        }
        final targetSize = tester.getSize(target.first);
        expect(targetSize.width, greaterThanOrEqualTo(48), reason: key);
        expect(targetSize.height, greaterThanOrEqualTo(48), reason: key);
      }
    });
  });

  testWidgets('category and brand setup fit narrow widths and enlarged text', (
    tester,
  ) async {
    await forEachPhone(tester, 'Setup', (size, scale) async {
      await _pumpScreen(
        tester,
        const CategoryScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => catalog),
        ],
      );
      await _pumpScreen(
        tester,
        const BrandScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => catalog),
        ],
        beforePump: (container) => container
            .read(setupControllerProvider.notifier)
            .selectCategory(DeviceCategory.tv),
      );
      await tester.ensureVisible(find.byKey(const Key('not-listed-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('not-listed-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('long brand and device names fit at narrow widths and 1.5x', (
    tester,
  ) async {
    final tv = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final longSet = CodeSet(
      id: 'tv-long-brand',
      category: DeviceCategory.tv,
      brand: _longBrand,
      model: _longModel,
      sourcePath: tv.sourcePath,
      sourceUrl: tv.sourceUrl,
      actions: tv.actions,
    );
    final longCatalog = CodeCatalog(
      database: catalog.database,
      codeSets: <CodeSet>[longSet],
      popularBrandNames: const <DeviceCategory, List<String>>{
        DeviceCategory.tv: <String>[_longBrand],
      },
    );
    await forEachPhone(tester, 'Long brand', (size, scale) async {
      await _pumpScreen(
        tester,
        const BrandScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => longCatalog),
        ],
        beforePump: (container) => container
            .read(setupControllerProvider.notifier)
            .selectCategory(DeviceCategory.tv),
      );
      await _pumpScreen(
        tester,
        const TestScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => longCatalog),
        ],
        beforePump: (container) {
          final setup = container.read(setupControllerProvider.notifier);
          setup.selectCategory(DeviceCategory.tv);
          setup.selectBrand(_longBrand);
        },
      );
    });
  });

  testWidgets('test step fits narrow widths and enlarged text', (tester) async {
    await forEachPhone(tester, 'Test', (size, scale) async {
      await _pumpScreen(
        tester,
        const TestScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          codeCatalogProvider.overrideWith((ref) => catalog),
        ],
        beforePump: (container) {
          final setup = container.read(setupControllerProvider.notifier);
          setup.selectCategory(DeviceCategory.tv);
          setup.selectBrand('Samsung');
        },
      );
      await tester.ensureVisible(find.byKey(const Key('test-send-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('test-send-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('test-answer-yes')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('TV, AC and fixed remotes fit with long names', (tester) async {
    final tv = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final ac = catalog.codeSets.firstWhere(
      (set) => set.category == DeviceCategory.airConditioner,
    );
    final light = catalog.codeSetById('led-lethe-24-key')!;
    await forEachPhone(tester, 'Remotes', (size, scale) async {
      final repo = InMemorySavedRemotesRepository(
        initial: <SavedRemote>[
          _longRemote(id: 'long-tv'),
        ],
      );
      await _pumpScreen(
        tester,
        TvRemoteScreen(codeSet: tv, savedRemote: _longRemote(id: 'long-tv')),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      await tester.ensureVisible(find.byKey(const Key('tv-more-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tv-more-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _pumpScreen(
        tester,
        AcRemoteScreen(
          codeSet: ac,
          savedRemote: _longRemote(id: 'long-ac', category: ac.category),
        ),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[
                _longRemote(
                  id: 'long-ac',
                  category: ac.category,
                  codeSetId: ac.id,
                ),
              ],
            ),
          ),
        ],
      );
      await _pumpScreen(
        tester,
        LightRemoteScreen(
          codeSet: light,
          savedRemote: _longRemote(
            id: 'long-light',
            category: DeviceCategory.light,
            codeSetId: light.id,
          ),
        ),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[
                _longRemote(
                  id: 'long-light',
                  category: DeviceCategory.light,
                  codeSetId: light.id,
                ),
              ],
            ),
          ),
        ],
      );
    });
  });

  testWidgets('custom remote and editor fit narrow widths and enlarged text', (
    tester,
  ) async {
    final custom = _longRemote(
      id: 'custom-long',
      category: DeviceCategory.custom,
      codeSetId: 'custom',
      buttons: <CustomRemoteButton>[
        CustomRemoteButton(
          id: 'btn-1',
          label: 'A very long custom button label that should not overflow',
          signal: RawEncoder.encode(
            carrierFrequencyHz: 38000,
            timings: const <int>[9000, 4500, 560],
          ),
        ),
      ],
    );
    await forEachPhone(tester, 'Custom', (size, scale) async {
      await _pumpScreen(
        tester,
        CustomRemoteScreen(savedRemote: custom),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(initial: <SavedRemote>[custom]),
          ),
        ],
      );
      await tester.ensureVisible(find.byKey(const Key('custom-add-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-add-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Cancel').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('custom-import-ir')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-import-ir')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Cancel').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _pumpScreen(
        tester,
        CustomRemoteEditorScreen(buttons: custom.customButtons),
        size: size,
        textScale: scale,
      );
      await tester.ensureVisible(
        find.byKey(const Key('custom-editor-rename-btn-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-editor-rename-btn-1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('macros, backup and IR test fit narrow widths and enlarged text', (
    tester,
  ) async {
    const macro = Macro(
      id: 'macro-long',
      name:
          'Turn on the living room television and dim all the lights for movie night',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'long-tv',
          actionId: 'power',
          label:
              'Living Room Home Cinema Television Receiver Deluxe Edition · Power',
          delayMs: 500,
        ),
      ],
    );
    await forEachPhone(tester, 'Tools', (size, scale) async {
      await _pumpScreen(
        tester,
        const MacrosScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[_longRemote(id: 'long-tv')],
            ),
          ),
          macroRepositoryProvider.overrideWithValue(
            InMemoryMacroRepository(initial: const <Macro>[macro]),
          ),
        ],
      );
      await _pumpScreen(
        tester,
        const MacroEditorScreen(macro: macro),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[_longRemote(id: 'long-tv')],
            ),
          ),
          codeCatalogProvider.overrideWith((ref) => catalog),
        ],
      );
      await tester.ensureVisible(find.byKey(const Key('macro-add-step')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('macro-add-step')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Cancel').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('macro-step-edit-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('macro-step-edit-0')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _pumpScreen(
        tester,
        const BackupScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[_longRemote(id: 'long-tv')],
            ),
          ),
          macroRepositoryProvider.overrideWithValue(
            InMemoryMacroRepository(initial: const <Macro>[macro]),
          ),
        ],
      );
      await _pumpScreen(
        tester,
        const IrTestScreen(),
        size: size,
        textScale: scale,
      );
    });
  });

  testWidgets('bottom sheets fit narrow widths, enlarged text and keyboard', (
    tester,
  ) async {
    await forEachPhone(tester, 'Sheets', (size, scale) async {
      Future<void> pumpSheet(Widget sheet) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.dark,
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                  viewInsets: const EdgeInsets.only(bottom: 280),
                  padding: const EdgeInsets.only(bottom: 24),
                ),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: GlassSheetFrame(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: size.height - 40),
                        child: sheet,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Sheet overflowed at ${size.width.toInt()}dp / $scale',
        );
      }

      await pumpSheet(
        SaveRemoteSheet(
          initialName: _longName,
          initialRoom: 'Living Room With A Very Long Name',
          initialFavorite: true,
          accentColor: DeviceCategory.tv.accent,
          brand: _longBrand,
          model: _longModel,
        ),
      );
      await pumpSheet(const RemoteSettingsSheet());
    });
  });

  testWidgets('macro delete dialog fits narrow widths and enlarged text', (
    tester,
  ) async {
    const macro = Macro(
      id: 'macro-delete',
      name:
          'Turn on the living room television and dim all the lights for movie night',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'long-tv',
          actionId: 'power',
          label:
              'Living Room Home Cinema Television Receiver Deluxe Edition · Power',
          delayMs: 500,
        ),
      ],
    );
    await forEachPhone(tester, 'Dialogs', (size, scale) async {
      await _pumpScreen(
        tester,
        const MacrosScreen(),
        size: size,
        textScale: scale,
        overrides: <dynamic>[
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: <SavedRemote>[_longRemote(id: 'long-tv')],
            ),
          ),
          macroRepositoryProvider.overrideWithValue(
            InMemoryMacroRepository(initial: const <Macro>[macro]),
          ),
        ],
      );
      await tester.tap(find.byKey(const Key('delete-macro-macro-delete')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
