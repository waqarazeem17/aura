import 'package:flutter/widgets.dart';

/// The app's single Navigator, keyed so widgets living outside the routed
/// tree (the persistent mini-player/nav bar, rendered in [MaterialApp.builder])
/// can still push/pop — `Navigator.of(context)` doesn't reach it from there,
/// since that context sits above the Navigator, not below it.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
