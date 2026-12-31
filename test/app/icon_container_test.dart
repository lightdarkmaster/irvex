import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/design_tokens.dart';
import 'package:irvex/app/widgets/icon_container.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('IconContainer glyphs use fixed tokens and stay centred', (
    tester,
  ) async {
    for (final size in <double>[
      AppSizes.iconContainerSm,
      AppSizes.iconContainerMd,
      AppSizes.iconContainerLg,
    ]) {
      await _pump(
        tester,
        IconContainer.glyph(
          key: const Key('container'),
          icon: Icons.star_rounded,
          size: size,
          backgroundColor: AppColors.charcoalSurfaceHigh,
        ),
      );
      expect(tester.getSize(find.byKey(const Key('container'))), Size(size, size));
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.size, closeTo(size * AppSizes.iconGlyphRatio, 0.001));
      expect(
        tester.getCenter(find.byType(Icon)),
        tester.getCenter(find.byKey(const Key('container'))),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('IconContainer artwork is centred and uses BoxFit.contain', (
    tester,
  ) async {
    for (final category in DeviceCategory.values) {
      await _pump(
        tester,
        IconContainer.artwork(
          key: const Key('container'),
          category: category,
          size: AppSizes.iconContainerMd,
          filled: true,
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.fit, BoxFit.contain, reason: category.id);
      final expected = AppSizes.iconContainerMd * AppSizes.iconGlyphRatio;
      expect(tester.getSize(find.byType(Image)), Size(expected, expected));
      expect(
        tester.getCenter(find.byType(Image)),
        tester.getCenter(find.byKey(const Key('container'))),
      );
      expect(tester.takeException(), isNull, reason: category.id);
    }
  });

  test('3D icon assets have even, minimal transparent padding', () async {
    for (final category in DeviceCategory.values) {
      final asset = AppIcons3d.forCategory(category);
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      expect(bytes, isNotNull, reason: asset);
      final rgba = bytes!.buffer.asUint8List();
      var minX = image.width, minY = image.height, maxX = -1, maxY = -1;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final alpha = rgba[(y * image.width + x) * 4 + 3];
          if (alpha > 0) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }
      expect(maxX, greaterThanOrEqualTo(0), reason: '$asset is empty');
      final left = minX;
      final top = minY;
      final right = image.width - 1 - maxX;
      final bottom = image.height - 1 - maxY;
      for (final margin in <int>[left, top, right, bottom]) {
        expect(
          margin,
          lessThanOrEqualTo(4),
          reason:
              '$asset has uneven/large transparent padding: '
              'L$left T$top R$right B$bottom',
        );
      }
      image.dispose();
      codec.dispose();
    }
  });
}
