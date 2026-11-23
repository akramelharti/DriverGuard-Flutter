import 'package:flutter/material.dart';

/// The DriverGuard app icon (orange eye on a white rounded square), used as the
/// brand mark inside the app. The PNG already has its rounded corners.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 72});

  /// Single source of truth for the brand mark.
  static const String asset = 'assets/logo/DriverGuard_Icon.png';

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'DriverGuard',
      );
}
