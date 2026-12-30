import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ir_bridge.dart';
import 'method_channel_ir_bridge.dart';

/// The app-wide IR bridge. Override this provider in tests with a fake bridge.
final irBridgeProvider = Provider<IrBridge>(
  (ref) => const MethodChannelIrBridge(),
);
