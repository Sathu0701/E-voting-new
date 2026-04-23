import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/auth/user_profile_providers.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/regions/election_policy.dart';

class ElectionsPage extends ConsumerWidget {
  const ElectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Elections')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: kDemoMode
                ? _DemoElectionsList()
                : Builder(
                    builder: (context) {
                      final profileAsync = ref.watch(userProfileStreamProvider);
                      if (profileAsync.isLoading) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (profileAsync.hasError) {
                        return Center(child: Text('Error: ${profileAsync.error}'));
                      }

                      final profile = profileAsync.valueOrNull;
                      final stateId = profile?.stateId?.trim();
                      final districtId = profile?.districtId?.trim();
                      if (stateId == null || districtId == null) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'Your voter profile is missing region info.\n\nAsk an admin to verify your profile.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }

                      final userRegion = ElectionPolicy.buildTargetRegions(
                        stateId: stateId,
                        districtId: districtId,
                      ).last;
                      
                      final client = ref.read(supabaseClientProvider);
                      final electionsStream = client
                          .from('elections')
                          .stream(primaryKey: ['id'])
                          .eq('region_key', userRegion)
                          .eq('status', 'active');

                      return StreamBuilder<List<Map<String, dynamic>>>(
                        stream: electionsStream,
                        builder: (context, snap) {
                          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
                          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

                          final docs = snap.data!;
                          if (docs.isEmpty) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'No active elections for your region.\n\nAsk an admin to activate an election for your district.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final data = docs[i];
                              return Card(
                                child: ListTile(
                                  title: Text(data['title'] ?? 'Untitled'),
                                  subtitle: Text(
                                    'Status: ${data['status']}\nRegion: ${data['region_key']}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => context.push('/elections/${data['id']}'),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _DemoElectionsList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elections = ref
        .watch(demoElectionsListProvider)
        .where((e) => e.status == 'active')
        .toList(growable: false);
    return elections.isEmpty
        ? const Center(child: Text('No active elections right now.'))
        : ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: elections.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final e = elections[i];
              return Card(
                child: ListTile(
                  title: Text(e.name),
                  subtitle: Text('Status: ${e.status}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/elections/${e.id}'),
                ),
              );
            },
          );
  }
}
