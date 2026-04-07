import 'package:flutter/material.dart';

/// App logo widget.
///
/// Drop your logo files into assets/images/:
///   logo_light.png  — used on teal/dark backgrounds (white logo)
///   logo_dark.png   — used on light backgrounds (dark logo)
///
/// Falls back to branded text if image files are not present.
class AppLogo extends StatelessWidget {
  /// true = logo sits on a dark/teal background (use white/light variant)
  final bool onDark;
  final double height;

  const AppLogo({super.key, this.onDark = true, this.height = 32});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Text(
        'RoommateLagbe',
        style: TextStyle(
          color: onDark ? Colors.white : const Color(0xFF3B8FE8),
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
