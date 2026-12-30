import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/device_category.dart';

/// Selections made so far in the Add remote wizard.
@immutable
class SetupDraft {
  const SetupDraft({this.category, this.brand, this.codeSetIndex = 0});

  final DeviceCategory? category;
  final String? brand;
  final int codeSetIndex;

  SetupDraft copyWith({
    DeviceCategory? category,
    String? brand,
    int? codeSetIndex,
    bool clearBrand = false,
  }) {
    return SetupDraft(
      category: category ?? this.category,
      brand: clearBrand ? null : (brand ?? this.brand),
      codeSetIndex: codeSetIndex ?? this.codeSetIndex,
    );
  }
}

/// Holds wizard selections while moving between Category, Brand, Test and
/// Remote, so pressing Back never loses the category, brand or code-set index.
class SetupController extends Notifier<SetupDraft> {
  @override
  SetupDraft build() => const SetupDraft();

  void reset() {
    state = const SetupDraft();
  }

  void selectCategory(DeviceCategory category) {
    if (state.category == category) {
      // Tapping the already-selected category keeps the brand and code-set
      // progress; the Brand screen remains the next step.
      state = state.copyWith(category: category);
      return;
    }
    state = SetupDraft(category: category);
  }

  void selectBrand(String brand) {
    if (state.brand == brand) {
      state = state.copyWith(brand: brand);
      return;
    }
    state = state.copyWith(brand: brand, codeSetIndex: 0);
  }

  void setCodeSetIndex(int index) {
    RangeError.checkNotNegative(index, 'index');
    state = state.copyWith(codeSetIndex: index);
  }
}

final setupControllerProvider = NotifierProvider<SetupController, SetupDraft>(
  SetupController.new,
);
