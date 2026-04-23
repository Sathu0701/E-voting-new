import 'dart:math' as math;

import 'package:flutter/material.dart';

class AdminBackground extends StatelessWidget {
  const AdminBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const backgroundAsset = 'assets/images/bg_vote_ballot.png';

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Stack(
              children: [
                // Always render a solid base so we never depend on an asset being present.
                ColoredBox(color: cs.surface),
                // Optional background image. If the asset isn't configured in pubspec,
                // the errorBuilder will keep the UI usable.
                Image.asset(
                  backgroundAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        cs.surface.withValues(alpha: 0.96),
                        cs.surface.withValues(alpha: 0.86),
                      ],
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _AdminDotPainter(
                    accent: cs.primary.withValues(alpha: 0.09),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _AdminDotPainter extends CustomPainter {
  _AdminDotPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = accent;

    // Subtle dot grid pattern.
    const spacing = 28.0;
    final cols = (size.width / spacing).ceil();
    final rows = (size.height / spacing).ceil();

    for (var y = 0; y <= rows; y++) {
      for (var x = 0; x <= cols; x++) {
        final dx = x * spacing + (y.isEven ? 0 : spacing / 2);
        final dy = y * spacing;
        final r = 1.2 + (math.sin((x + y) * 0.7) + 1) * 0.25;
        canvas.drawCircle(Offset(dx, dy), r, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AdminDotPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}
