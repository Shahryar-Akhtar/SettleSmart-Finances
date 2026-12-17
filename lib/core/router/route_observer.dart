import 'package:flutter/widgets.dart';

/// Root navigator observer used to pause offscreen/covered interactive
/// features (such as the mascot companion) when another route covers them.
final RouteObserver<ModalRoute<dynamic>> appRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();
