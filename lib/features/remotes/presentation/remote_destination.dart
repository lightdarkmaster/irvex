import 'package:material_ui/material_ui.dart';

import '../../../core/ir/ac/ac_state.dart';
import '../domain/code_set.dart';
import '../domain/device_category.dart';
import '../domain/saved_remote.dart';
import 'ac/ac_remote_screen.dart';
import 'custom/custom_remote_screens.dart';
import 'devices/fixed_device_screens.dart';
import 'tv/tv_remote_screen.dart';

/// Chooses the correct remote screen for a catalog code set or custom remote.
Widget buildRemoteScreenFor({
  required CodeSet codeSet,
  SavedRemote? savedRemote,
  bool offerSave = false,
  Object? heroTag,
  AcState? initialAcState,
}) {
  return switch (codeSet.category) {
    DeviceCategory.tv => TvRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.airConditioner =>
      codeSet.isAc
          ? AcRemoteScreen(
              codeSet: codeSet,
              savedRemote: savedRemote,
              offerSave: offerSave,
              heroTag: heroTag,
              initialAcState: initialAcState,
            )
          : FixedAirConditionerRemoteScreen(
              codeSet: codeSet,
              savedRemote: savedRemote,
              offerSave: offerSave,
              heroTag: heroTag,
            ),
    DeviceCategory.light => LightRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.fan => FanRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.setTopBox => SetTopBoxRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.projector => ProjectorRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.speaker => SpeakerRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.dvd => DvdRemoteScreen(
      codeSet: codeSet,
      savedRemote: savedRemote,
      offerSave: offerSave,
      heroTag: heroTag,
    ),
    DeviceCategory.custom => CustomRemoteScreen(savedRemote: savedRemote),
  };
}
