import 'package:flutter/material.dart';

class AuthBackground extends StatefulWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AuthBackground> createState() => _AuthBackgroundState();
}

class _AuthBackgroundState extends State<AuthBackground> with SingleTickerProviderStateMixin {
  late AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Deep Obsidian Void
        AnimatedBuilder(
          animation: _bgController,
          builder: (context, child) {
            return Stack(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.5,
                      colors: [Color(0xFF0F172A), Color(0xFF020617)],
                    ),
                  ),
                ),
                // Slow pulsing orbs
                _buildOrb(
                  top: 50 + (100 * _bgController.value),
                  right: -50 + (150 * (1 - _bgController.value)),
                  color: const Color(0xFF00F2FF).withOpacity(0.08),
                  size: 400,
                ),
                _buildOrb(
                  bottom: 20 + (120 * _bgController.value),
                  left: -80 + (200 * _bgController.value),
                  color: const Color(0xFFBC00FF).withOpacity(0.08),
                  size: 500,
                ),
              ],
            );
          },
        ),
        // The foreground content
        widget.child,
      ],
    );
  }

  Widget _buildOrb({double? top, double? left, double? right, double? bottom, required Color color, required double size}) {
    return Positioned(
      top: top, left: left, right: right, bottom: bottom,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withOpacity(0)],
          ),
        ),
      ),
    );
  }
}
