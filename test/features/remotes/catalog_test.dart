import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ac/ac_state.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_signal.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/remote_template.dart';
import 'package:irvex/features/remotes/domain/tv_remote_template.dart';

const Map<DeviceCategory, int> _expectedCodeSetCounts = <DeviceCategory, int>{
  DeviceCategory.tv: 22,
  DeviceCategory.airConditioner: 2,
  DeviceCategory.light: 8,
  DeviceCategory.fan: 6,
  DeviceCategory.setTopBox: 6,
  DeviceCategory.projector: 6,
  DeviceCategory.speaker: 6,
  DeviceCategory.dvd: 6,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CodeCatalog catalog;

  setUpAll(() async {
    catalog = await const AssetSampleCodeCatalogRepository().load();
  });

  test(
    'loads pinned Flipper-IRDB provenance and all multi-device code sets',
    () {
      expect(catalog.database.name, 'Flipper-IRDB');
      expect(
        catalog.database.commit,
        '677dcea60a8bcfb4071062bbb6bf518768505628',
      );
      expect(catalog.database.license, 'CC0-1.0');
      expect(catalog.database.licenseNotice, contains('2319685'));
      expect(catalog.codeSets, hasLength(62));
      for (final entry in _expectedCodeSetCounts.entries) {
        expect(
          catalog.codeSetCountFor(entry.key),
          entry.value,
          reason: entry.key.id,
        );
      }
      expect(catalog.codeSetCountFor(DeviceCategory.custom), 0);
    },
  );

  test(
    'background-isolate parsing produces identical catalog and IR patterns',
    () async {
      final sync = await const AssetSampleCodeCatalogRepository(
        null,
        false,
      ).load();
      final offloaded = await const AssetSampleCodeCatalogRepository(
        null,
        true,
      ).load();

      expect(offloaded.codeSets.length, sync.codeSets.length);
      for (var index = 0; index < sync.codeSets.length; index++) {
        final expected = sync.codeSets[index];
        final actual = offloaded.codeSets[index];
        expect(actual.id, expected.id);
        expect(actual.category, expected.category);
        expect(actual.brand, expected.brand);
        expect(actual.model, expected.model);
        expect(actual.acProfile, expected.acProfile);
        expect(actual.actions.keys, expected.actions.keys);
        for (final actionId in expected.actions.keys) {
          final expectedSignal = expected.actions[actionId]!;
          final actualSignal = actual.actions[actionId]!;
          expect(actualSignal.carrierFrequencyHz, expectedSignal.carrierFrequencyHz);
          expect(actualSignal.protocol, expectedSignal.protocol);
          expect(actualSignal.pattern, expectedSignal.pattern);
        }
      }
      expect(offloaded.brandsFor(DeviceCategory.tv), sync.brandsFor(DeviceCategory.tv));
    },
  );

  test('TV brands are derived from code sets and sorted A–Z', () {
    expect(catalog.brandsFor(DeviceCategory.tv), <String>[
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
    ]);
    expect(catalog.brandsFor(DeviceCategory.tv), hasLength(11));
  });

  test('popular brands are filtered to brands that actually have codes', () {
    expect(catalog.popularBrandsFor(DeviceCategory.tv), <String>[
      'Samsung',
      'LG',
      'Sony',
      'Panasonic',
      'Philips',
      'Hisense',
    ]);
    for (final category in DeviceCategory.values) {
      final available = catalog.brandsFor(category).toSet();
      final popular = catalog.popularBrandsFor(category);
      if (category == DeviceCategory.custom) {
        expect(available, isEmpty);
        expect(popular, isEmpty);
        continue;
      }
      expect(available, isNotEmpty, reason: category.id);
      expect(popular, isNotEmpty, reason: category.id);
      expect(popular.every(available.contains), isTrue, reason: category.id);
    }
  });

  test('only the custom category has no seeded brands or codes', () {
    expect(catalog.hasCodesFor(DeviceCategory.custom), isFalse);
    for (final category in DeviceCategory.values) {
      if (category == DeviceCategory.custom) {
        continue;
      }
      expect(catalog.hasCodesFor(category), isTrue, reason: category.id);
      expect(catalog.brandsFor(category), isNotEmpty, reason: category.id);
      expect(
        catalog.codeSetsFor(category, 'Samsung'),
        category == DeviceCategory.tv || category == DeviceCategory.speaker
            ? isNotEmpty
            : isEmpty,
        reason: category.id,
      );
    }
  });

  test('every brand has at least one complete, testable code set', () {
    for (final category in DeviceCategory.values) {
      if (category == DeviceCategory.custom) {
        continue;
      }
      final template = RemoteTemplateRegistry.forCategory(category);
      for (final brand in catalog.brandsFor(category)) {
        final sets = catalog.codeSetsFor(category, brand);
        expect(sets, isNotEmpty, reason: '$category $brand');
        for (final set in sets) {
          expect(set.category, category, reason: set.id);
          expect(set.brand, brand, reason: set.id);
          expect(
            template.primaryTestActionFor(set),
            isNotNull,
            reason: '${set.id} has no primary test action',
          );
          expect(
            template.confirmActionFor(set),
            isNotNull,
            reason: '${set.id} has no confirmation action',
          );
          if (category == DeviceCategory.airConditioner) {
            expect(set.acProfile, isNotNull, reason: set.id);
            continue;
          }
          expect(set.actions, isNotEmpty, reason: set.id);
          expect(set.sourceUrl, contains(catalog.database.commit));
          for (final actionId in set.actions.keys) {
            expect(
              template.actions.containsKey(actionId),
              isTrue,
              reason: '${set.id} has unknown ${category.id} action $actionId',
            );
          }
          for (final signal in set.actions.values) {
            expect(signal.pattern.isNotEmpty, isTrue, reason: set.id);
            expect(signal.pattern.length.isEven, isTrue, reason: set.id);
            expect(signal.pattern.every((d) => d > 0), isTrue, reason: set.id);
            expect(
              signal.carrierFrequencyHz,
              inInclusiveRange(
                IrSignal.minCarrierFrequencyHz,
                IrSignal.maxCarrierFrequencyHz,
              ),
            );
            IrPattern.validate(signal.pattern);
          }
        }
      }
    }
  });

  test('curated 24-key and 44-key light controllers use their layouts', () {
    final lethe = catalog.codeSetById('led-lethe-24-key')!;
    expect(lethe.category, DeviceCategory.light);
    expect(lethe.layoutVariant, '24_key');
    expect(lethe.hasAction('on'), isTrue);
    expect(lethe.hasAction('brightnessUp'), isTrue);
    expect(lethe.hasAction('effectSmooth'), isTrue);
    expect(
      RemoteTemplateRegistry.light
          .sectionsFor(lethe)
          .every((section) => !section.grid),
      isTrue,
    );

    final generic44 = catalog.codeSetById('led-generic-44-key')!;
    expect(generic44.layoutVariant, '44_key');
    expect(generic44.hasAction('power'), isTrue);
    expect(generic44.hasAction('colorPink'), isTrue);
    expect(
      RemoteTemplateRegistry.light
          .sectionsFor(generic44)
          .any((section) => section.grid),
      isTrue,
    );
  });

  test(
    'AC code sets expose the Midea full-state profile, not fixed buttons',
    () {
      for (final brand in <String>['Midea', 'Generic']) {
        final set = catalog
            .codeSetsFor(DeviceCategory.airConditioner, brand)
            .single;
        expect(set.isAc, isTrue);
        expect(set.acProfile?.id, 'midea');
        expect(set.actions, isEmpty);
        expect(set.signalFor('power'), isNull);
        final signal = set.acProfile!.encodeState(const AcState.initial());
        expect(signal.pattern, isNotEmpty);
        expect(signal.pattern.length.isEven, isTrue);
        IrPattern.validate(signal.pattern);
        expect(
          RemoteTemplateRegistry.airConditioner.isAvailable(set, 'power'),
          isTrue,
        );
      }
    },
  );

  test('sample seed remotes all resolve to bundled code sets', () {
    expect(sampleSavedRemotes, hasLength(3));
    for (final remote in sampleSavedRemotes) {
      final set = catalog.codeSetById(remote.codeSetId);
      expect(set, isNotNull, reason: remote.codeSetId);
      expect(set!.brand, remote.brand);
      expect(set.model, remote.model);
      expect(set.hasAction(TvActions.power), isTrue);
    }
    expect(
      sampleSavedRemotes.where((remote) => remote.isFavorite),
      hasLength(1),
    );
  });

  test(
    'limited code sets hide unsupported controls through template queries',
    () {
      final sharpRaw = catalog.codeSetById('tv-sharp-lc-42lb261u')!;
      expect(sharpRaw.actions.keys.toSet(), <String>{
        TvActions.power,
        TvActions.mute,
        TvActions.volumeUp,
        TvActions.volumeDown,
        TvActions.channelUp,
        TvActions.channelDown,
      });
      expect(TvRemoteTemplate.hasDpad(sharpRaw), isFalse);
      expect(TvRemoteTemplate.hasChannel(sharpRaw), isTrue);
      expect(TvRemoteTemplate.sheetActionsFor(sharpRaw), isEmpty);
      expect(
        TvRemoteTemplate.missingNotableActions(sharpRaw),
        containsAll(<String>[
          'Source',
          'D-pad',
          'Back',
          'Home',
          'Menu',
          'Number pad',
        ]),
      );

      final tcl = catalog.codeSetById('tv-tcl-50s423')!;
      expect(TvRemoteTemplate.hasChannel(tcl), isFalse);
      expect(TvRemoteTemplate.sheetActionsFor(tcl), isEmpty);
      expect(
        TvRemoteTemplate.missingNotableActions(tcl),
        containsAll(<String>['Source', 'Channel', 'Menu', 'Number pad']),
      );

      final samsung = catalog.codeSetById('tv-samsung-bn59-01301a')!;
      expect(samsung.actions, hasLength(25));
      expect(TvRemoteTemplate.sheetActionsFor(samsung), hasLength(11));
      expect(TvRemoteTemplate.missingNotableActions(samsung), isEmpty);
    },
  );
}
