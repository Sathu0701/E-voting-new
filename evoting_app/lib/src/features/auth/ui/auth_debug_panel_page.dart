import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/supabase/supabase_providers.dart';

class AuthDebugPanelPage extends ConsumerWidget {
  const AuthDebugPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(supabaseClientProvider);
    final user = client.auth.currentUser;
    final roleState = ref.watch(userRoleAccessStateProvider);
    final providers = user?.appMetadata['providers'] ?? '(none)';

    return Scaffold(
      appBar: AppBar(title: const Text('Auth debug panel')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Project: Supabase'),
            const SizedBox(height: 8),
            Text('ID: ${user?.id ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Role state: ${roleState.status.name}'),
            const SizedBox(height: 8),
            Text('Email: ${user?.email ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Phone: ${user?.phone ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Providers: $providers'),
            if (roleState.message != null) ...[
              const SizedBox(height: 8),
              Text('Role message: ${roleState.message}'),
            ],
            if (roleState.error != null) ...[
              const SizedBox(height: 8),
              Text('Role error: ${roleState.error}'),
            ],
          ],
        ),
      ),
    );
  }
}
