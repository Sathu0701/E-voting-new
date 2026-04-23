import 'package:flutter/material.dart';

import '../../../core/widgets/themed_image_background.dart';

class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF00897B), // Rich Teal at the very top
            Color(0xFFE0F2F1), // Soft pastel teal middle
            Colors.white,      // Pure white at the bottom
          ],
          stops: [0.0, 0.35, 0.8],
        ),
      ),
      child: child,
    );
  }
}
