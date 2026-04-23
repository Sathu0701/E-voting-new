import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/routing/app_router.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/offline_banner.dart';
import 'app_startup_effects.dart';

class EVotingApp extends ConsumerWidget {
  const EVotingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appStartupEffectsProvider);
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'E‑Voting',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      builder: (context, child) {
        final cs = Theme.of(context).colorScheme;
        final surface = cs.surface;
        // Avoid `withOpacity` deprecation (precision loss) by using an integer alpha.
        final tint = Color.alphaBlend(cs.primary.withAlpha(15), surface);

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tint, surface],
            ),
          ),
          child: OfflineBanner(child: child ?? const SizedBox.shrink()),
        );
      },
      routerConfig: router,
    );
  }
}
