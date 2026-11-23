import 'package:flutter/material.dart';

/// App-wide navigator key so non-widget code (e.g. the charging listener) can
/// navigate without a `BuildContext` — port of `navigationRef.ts`.
final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'driverguard-root');

/// Named routes (the RN stack had `Onboarding | Auth | Tabs | Monitor`; the
/// first three are chosen by the root gate, only Monitor is pushed).
class AppRoutes {
  AppRoutes._();
  static const String monitor = '/monitor';
}

/// Keeps track of the route stack so callers can ask "is Monitor already open?"
/// (`navigationRef.getCurrentRoute()?.name === 'Monitor'` in the RN hook).
class RouteTracker extends NavigatorObserver {
  final List<Route<dynamic>> _stack = [];

  /// True if the Monitor screen is anywhere on the stack (dialogs may sit on
  /// top of it, so "top route" alone would be misleading).
  bool get isMonitorOpen =>
      _stack.any((r) => r.settings.name == AppRoutes.monitor);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) {
      _stack[i] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
  }
}
