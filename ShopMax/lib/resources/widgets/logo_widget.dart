import 'package:flutter/material.dart';
import 'package:nylo_framework/nylo_framework.dart';

class Logo extends StatelessWidget {
  const Logo({super.key, this.height, this.width});
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    // REPLACE ME: assets/images/logo.png ships as the Nylo placeholder logo.
    // Drop your own logo in at the same path (no pubspec change needed - the
    // whole assets/images/ directory is already declared).
    return Image.asset(
      "logo.png",
      height: height ?? 100,
      width: width ?? 100,
    ).localAsset();
  }
}
