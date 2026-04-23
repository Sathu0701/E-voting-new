import 'dart:async';

import 'package:flutter/material.dart';

class LoadingWithHint extends StatefulWidget {
  const LoadingWithHint({
    super.key,
    this.label,
    this.hint,
    this.hintDelay = const Duration(seconds: 6),
  });

  final String? label;
  final String? hint;
  final Duration hintDelay;

  @override
  State<LoadingWithHint> createState() => _LoadingWithHintState();
}

class _LoadingWithHintState extends State<LoadingWithHint> {
  Timer? _timer;
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.hintDelay, () {
      if (mounted) setState(() => _showHint = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (widget.label != null) ...[
              const SizedBox(height: 12),
              Text(widget.label!, textAlign: TextAlign.center),
            ],
            if (_showHint && widget.hint != null) ...[
              const SizedBox(height: 12),
              Text(
                widget.hint!,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
