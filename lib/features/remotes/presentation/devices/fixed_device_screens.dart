import 'package:material_ui/material_ui.dart';

import '../../domain/code_set.dart';
import '../../domain/remote_template.dart';
import '../../domain/saved_remote.dart';
import 'generic_fixed_remote_screen.dart';

/// Each fixed-state device type has its own screen class. Layouts and action
/// metadata live as data in [RemoteTemplateRegistry]; the shared physical
/// remote UI lives in [GenericFixedRemoteScreen].
class FixedAirConditionerRemoteScreen extends StatelessWidget {
  const FixedAirConditionerRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.airConditioner,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class FanRemoteScreen extends StatelessWidget {
  const FanRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.fan,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class LightRemoteScreen extends StatelessWidget {
  const LightRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.light,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class SetTopBoxRemoteScreen extends StatelessWidget {
  const SetTopBoxRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.setTopBox,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class ProjectorRemoteScreen extends StatelessWidget {
  const ProjectorRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.projector,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class SpeakerRemoteScreen extends StatelessWidget {
  const SpeakerRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.speaker,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}

class DvdRemoteScreen extends StatelessWidget {
  const DvdRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) => GenericFixedRemoteScreen(
    codeSet: codeSet,
    template: RemoteTemplateRegistry.dvd,
    savedRemote: savedRemote,
    offerSave: offerSave,
    heroTag: heroTag,
  );
}
