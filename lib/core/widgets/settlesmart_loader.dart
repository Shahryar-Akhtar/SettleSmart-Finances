// SettleSmart mascot loader: Notey hops across gold pads, or Notey "poofs"
// into the Twins and back. Pure Flutter, no packages, no assets.
//
// Re-exports SettleSmartMascotLoader and provides backward-compatible
// alias SettleSmartLoader so all existing call sites work seamlessly.

export 'settlesmart_mascot_loader.dart';

import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

typedef SettleSmartLoader = SettleSmartMascotLoader;
