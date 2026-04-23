import 'package:flutter/material.dart';

import '../../../core/widgets/themed_image_background.dart';

class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;
  static const String _assetPath = 'assets/images/vote_digital.png';

  @override
  Widget build(BuildContext context) {
    return ThemedImageBackground(
      imageAssetPath: _assetPath,
      overlayColor: Colors.black.withValues(alpha: 0.50),
      child: child,
    );
  }
}
