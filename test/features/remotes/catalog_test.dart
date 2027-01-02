import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ac/ac_state.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_signal.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/code_set.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/remote_template.dart';
import 'package:irvex/features/remotes/domain/tv_remote_template.dart';

const Map<DeviceCategory, int> _expectedCodeSetCounts = <DeviceCategory, int>{
  DeviceCategory.tv: 373,
  DeviceCategory.airConditioner: 149,
  DeviceCategory.light: 138,
  DeviceCategory.fan: 143,
  DeviceCategory.setTopBox: 93,
  DeviceCategory.projector: 129,
  DeviceCategory.speaker: 321,
  DeviceCategory.dvd: 110,
};

const Map<DeviceCategory, int> _expectedBrandCounts = <DeviceCategory, int>{
  DeviceCategory.tv: 130,
  DeviceCategory.airConditioner: 94,
  DeviceCategory.light: 113,
  DeviceCategory.fan: 81,
  DeviceCategory.setTopBox: 71,
  DeviceCategory.projector: 66,
  DeviceCategory.speaker: 128,
  DeviceCategory.dvd: 47,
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
      expect(catalog.database.licenseNotice, contains('probonopd/irdb'));
      expect(
        catalog.database.sources.map((source) => source.name),
        containsAll(<String>['Flipper-IRDB', 'probonopd/irdb']),
      );
      expect(catalog.database.sources, hasLength(2));
      expect(
        catalog.database.sources
            .firstWhere((source) => source.name == 'probonopd/irdb')
            .licenseNotice,
        contains('Contains/accesses irdb'),
      );
      expect(catalog.codeSets, hasLength(1456));
      for (final entry in _expectedCodeSetCounts.entries) {
        expect(
          catalog.codeSetCountFor(entry.key),
          entry.value,
          reason: entry.key.id,
        );
      }
      for (final entry in _expectedBrandCounts.entries) {
        expect(
          catalog.brandsFor(entry.key),
          hasLength(entry.value),
          reason: entry.key.id,
        );
      }
      expect(catalog.codeSetCountFor(DeviceCategory.custom), 0);
      // Existing catalog code sets are preserved with the same IDs and data.
      for (final id in <String>[
        'tv-samsung-bn59-01301a',
        'tv-lg-24lj4840',
        'tv-sony-rm-yd028',
        'tv-tcl-50s423',
        'tv-sharp-lc-42lb261u',
        'led-lethe-24-key',
        'led-generic-44-key',
        'fan-dyson-fan-hp04',
        'stb-formuler-z8',
        'projector-benq-tk800m',
        'speaker-jbl-cinema-sb120',
        'dvd-oppo-bdp93',
        'ac-midea-48bit',
        'ac-generic-midea',
      ]) {
        expect(catalog.codeSetById(id), isNotNull, reason: id);
      }
      expect(
        catalog.codeSetById('tv-samsung-bn59-01301a')!.actions,
        hasLength(25),
      );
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
          expect(
            actualSignal.carrierFrequencyHz,
            expectedSignal.carrierFrequencyHz,
          );
          expect(actualSignal.protocol, expectedSignal.protocol);
          expect(actualSignal.pattern, expectedSignal.pattern);
        }
      }
      expect(
        offloaded.brandsFor(DeviceCategory.tv),
        sync.brandsFor(DeviceCategory.tv),
      );
    },
  );

  test('TV brands are derived from code sets and sorted A–Z', () {
    final brands = catalog.brandsFor(DeviceCategory.tv);
    expect(brands, hasLength(130));
    expect(
      brands,
      containsAll(<String>[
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
        'Devant',
        'Xiaomi',
      ]),
    );
    expect(brands, isNot(contains('Skyworth')));
    expect(brands, isNot(contains('Coocaa')));
    final sorted = List<String>.of(brands)
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    expect(brands, sorted);
    // Aliases/capitalisation must not create duplicate brands.
    final keys = brands.map(
      (brand) => brand.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), ''),
    );
    expect(keys.toSet(), hasLength(brands.length));
  });

  test(
    'prioritized brands with real codes are supported in their categories',
    () {
      expect(
        catalog.brandsFor(DeviceCategory.airConditioner),
        containsAll(<String>[
          'Carrier',
          'Daikin',
          'Panasonic',
          'LG',
          'Samsung',
          'TCL',
          'Midea',
          'Haier',
          'Gree',
          'Sharp',
          'Hitachi',
        ]),
      );
      expect(
        catalog.brandsFor(DeviceCategory.airConditioner),
        isNot(contains('Condura')),
      );
      expect(
        catalog.brandsFor(DeviceCategory.airConditioner),
        isNot(contains('Koppel')),
      );
      expect(
        catalog.brandsFor(DeviceCategory.airConditioner),
        isNot(contains('Kolin')),
      );
      expect(catalog.brandsFor(DeviceCategory.fan), contains('KDK'));
      expect(
        catalog.brandsFor(DeviceCategory.fan),
        isNot(contains('Hanabishi')),
      );
      expect(catalog.brandsFor(DeviceCategory.fan), isNot(contains('Asahi')));
      expect(
        catalog.brandsFor(DeviceCategory.fan),
        isNot(contains('Standard')),
      );
      // Extra code sets for existing brands are additions, not replacements.
      expect(
        catalog.codeSetsFor(DeviceCategory.tv, 'Samsung'),
        hasLength(greaterThan(2)),
      );
      expect(
        catalog.codeSetsFor(DeviceCategory.airConditioner, 'Midea'),
        hasLength(greaterThan(1)),
      );
    },
  );

  test('startup index loads imported brands and code sets on demand', () async {
    const repository = AssetSampleCodeCatalogRepository(null, false);
    final index = await repository.loadIndex();
    expect(index.codeSets, hasLength(1456));
    // Legacy entries stay immediately usable for existing saved remotes.
    expect(
      index.codeSetById('tv-samsung-bn59-01301a')!.isMetadataOnly,
      isFalse,
    );
    // Newly imported brands are metadata stubs until requested.
    expect(
      index.codeSetsFor(DeviceCategory.tv, 'Devant').single.isMetadataOnly,
      isTrue,
    );
    expect(
      index.codeSetsFor(DeviceCategory.tv, 'Devant').single.actions,
      isEmpty,
    );
    final devant = await repository.loadCodeSetsForBrand(
      DeviceCategory.tv,
      'Devant',
    );
    expect(devant, hasLength(1));
    expect(devant.single.actions, isNotEmpty);
    final samsung = await repository.loadCodeSetById('tv-samsung-aa59-00443a');
    expect(samsung, isNotNull);
    expect(samsung!.isMetadataOnly, isFalse);
    expect(samsung.actions, isNotEmpty);
  });

  test('imported code sets are sorted most-complete-first and untested', () {
    for (final category in DeviceCategory.values) {
      if (category == DeviceCategory.custom) {
        continue;
      }
      for (final brand in catalog.brandsFor(category)) {
        final sets = catalog.codeSetsFor(category, brand);
        var previous = 1 << 30;
        for (final set in sets) {
          final count = set.isAc ? 1000 : set.actions.length;
          expect(count, lessThanOrEqualTo(previous), reason: set.id);
          previous = count;
          expect(set.verificationStatus, CodeVerificationStatus.untested);
        }
      }
    }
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
    }
    expect(catalog.codeSetsFor(DeviceCategory.tv, 'Samsung'), isNotEmpty);
    expect(catalog.codeSetsFor(DeviceCategory.speaker, 'Samsung'), isNotEmpty);
  });

  test('every brand has at least one complete, testable code set', () {
    final sourceCommits = <String>{
      catalog.database.commit,
      ...catalog.database.sources.map((source) => source.commit),
    };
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
          if (category == DeviceCategory.airConditioner && set.isAc) {
            expect(set.acProfile, isNotNull, reason: set.id);
            continue;
          }
          expect(set.actions, isNotEmpty, reason: set.id);
          if (category != DeviceCategory.airConditioner) {
            expect(
              sourceCommits.any(set.sourceUrl.contains),
              isTrue,
              reason: '${set.id} has no pinned source URL',
            );
          }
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
        final sets = catalog.codeSetsFor(DeviceCategory.airConditioner, brand);
        final set = sets.firstWhere((candidate) => candidate.isAc);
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
      final fixed = catalog.codeSetsFor(
        DeviceCategory.airConditioner,
        'Daikin',
      );
      expect(fixed, isNotEmpty);
      expect(fixed.every((set) => !set.isAc), isTrue);
      expect(fixed.first.actions, isNotEmpty);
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
