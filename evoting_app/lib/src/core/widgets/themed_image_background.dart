import 'dart:ui';

import 'package:flutter/material.dart';

class ThemedImageBackground extends StatefulWidget {
  const ThemedImageBackground({
    super.key,
    required this.child,
    required this.imageAssetPath,
    this.overlayColor,
    this.gradient,
    this.blurSigma,
    this.animate = true,
  });

  final Widget child;
  final String imageAssetPath;
  final Color? overlayColor;
  final Gradient? gradient;
  final double? blurSigma;
  final bool animate;

  @override
  State<ThemedImageBackground> createState() => _ThemedImageBackgroundState();
}

class _ThemedImageBackgroundState extends State<ThemedImageBackground> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      widget.imageAssetPath,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.low,
      errorBuilder: (context, error, stackTrace) {
        return ColoredBox(color: Theme.of(context).colorScheme.surface);
      },
    );

    final blurSigma = widget.blurSigma;
    if (blurSigma != null && blurSigma > 0) {
      image = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: image,
      );
    }

    final background = Stack(
      fit: StackFit.expand,
      children: [
        image,
        if (widget.overlayColor != null)
          ColoredBox(color: widget.overlayColor!),
        if (widget.gradient != null)
          DecoratedBox(decoration: BoxDecoration(gradient: widget.gradient)),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: widget.animate
              ? AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOut,
                  child: background,
                )
              : background,
        ),
        widget.child,
      ],
    );
  }
}
