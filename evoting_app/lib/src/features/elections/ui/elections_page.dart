import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/user_profile_providers.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/regions/election_policy.dart';

class ElectionsPage extends ConsumerStatefulWidget {
  const ElectionsPage({super.key});

  @override
  ConsumerState<ElectionsPage> createState() => _ElectionsPageState();
}

class _ElectionsPageState extends ConsumerState<ElectionsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Elections')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _buildRealList(context),
          ),
        ),
      ),
    );
  }

  Widget _buildRealList(BuildContext context) {
    final profileAsync = ref.watch(userProfileStreamProvider);
    final profile = profileAsync.valueOrNull;

    if (profileAsync.isLoading && profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    // Even if profile is null or incomplete, we let them proceed
    final regionKeys = profile?.regionKeys ?? [];
    final client = ref.read(supabaseClientProvider);
    
    final electionsFuture = client
        .from('elections')
        .select()
        .eq('status', 'active');

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: electionsFuture,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());

        // Filter: Show elections that match user region OR show ALL if user has no region set
        final docs = snap.data!.where((d) {
          if (regionKeys.isEmpty) return true; // Show all to users without region info
          return regionKeys.contains(d['region_key']);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: docs.isEmpty 
            ? ListView(
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                  const Center(child: Text('No active elections found.')),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final data = docs[i];
                  return Card(
                    child: ListTile(
                      title: Text(data['title'] ?? 'Untitled'),
                      subtitle: Text(
                        'Region: ${data['region_key'] ?? 'National'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/elections/${data['id']}'),
                    ),
                  );
                },
              ),
        );
      },
    );
  }
}
