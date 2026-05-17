import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/user_profile_providers.dart';
import '../../../core/config/backend_mode.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/widgets/error_panel.dart';
import '../../../core/widgets/loading_with_hint.dart';

class ElectionDetailPage extends ConsumerWidget {
  const ElectionDetailPage({super.key, required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;
    final canVote = role == UserRole.voter;
    final profileAsync = ref.watch(userProfileStreamProvider);
    final profile = profileAsync.valueOrNull;
    final voterVerified = profile?.verified ?? false;
    final alreadyVoted = (role == UserRole.voter) && (profile?.hasVoted?[electionId] == true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Election Details'),
        actions: [
          IconButton(
            tooltip: 'Results',
            onPressed: () => context.push('/elections/$electionId/results'),
            icon: const Icon(Icons.bar_chart),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Builder(builder: (context) {
              final client = ref.read(supabaseClientProvider);
              
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: client.from('elections').stream(primaryKey: ['id']).eq('id', electionId),
                builder: (context, electionSnap) {
                  if (electionSnap.hasError) return ErrorPanel(error: electionSnap.error!, title: 'Cannot load election');
                  if (!electionSnap.hasData) return const LoadingWithHint(label: 'Loading election details…');

                  final data = electionSnap.data!.firstOrNull;
                  if (data == null) return const Center(child: Text('Election not found'));

                  final title = data['title'] ?? 'Untitled';
                  final status = data['status'] ?? 'draft';
                  
                  final start = DateTime.tryParse(data['start_date'] ?? '');
                  final end = DateTime.tryParse(data['end_date'] ?? '');
                  final now = DateTime.now();
                  final timeOk = start != null && end != null && !now.isBefore(start) && !now.isAfter(end);
                  
                  final myStateId = profile?.stateId;
                  final myDistrictId = profile?.districtId;
                  final regionKeys = profile?.regionKeys ?? [];
                  
                  final electionStateId = data['state_id'] as String?;
                  final electionDistrictIds = (data['district_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
                  final electionDistrictId = data['district_id'] as String?;

                  bool isEligible = true;
                  if (role == UserRole.voter) {
                    if (myStateId != null) {
                      if (electionStateId != null && myStateId != electionStateId) {
                        isEligible = false;
                      } else if (electionDistrictIds.isNotEmpty) {
                        isEligible = myDistrictId != null && electionDistrictIds.contains(myDistrictId);
                      } else if (electionDistrictId != null && electionDistrictId.isNotEmpty) {
                        isEligible = myDistrictId != null && myDistrictId == electionDistrictId;
                      } else {
                        isEligible = true; // State-wide or national
                      }
                    } else if (regionKeys.isNotEmpty) {
                       final targetKeys = <String>{};
                       if (electionStateId != null) {
                         targetKeys.add('IN_$electionStateId');
                         if (electionDistrictIds.isNotEmpty) {
                           for (final did in electionDistrictIds) targetKeys.add('IN_${electionStateId}_$did');
                         } else if (electionDistrictId != null && electionDistrictId.isNotEmpty) {
                           targetKeys.add('IN_${electionStateId}_$electionDistrictId');
                         }
                       } else {
                         targetKeys.add('IN'); // National
                       }

                       if (electionDistrictIds.isNotEmpty || (electionDistrictId != null && electionDistrictId.isNotEmpty)) {
                         bool hasDistrictMatch = false;
                         for (final rk in regionKeys) {
                           if (targetKeys.contains(rk) && rk.split('_').length >= 3) {
                             hasDistrictMatch = true;
                             break;
                           }
                         }
                         isEligible = hasDistrictMatch;
                       } else if (electionStateId != null) {
                         isEligible = regionKeys.contains('IN_$electionStateId');
                       } else {
                         isEligible = true; // National
                       }
                    } else {
                      isEligible = false;
                    }
                  }

                  if (!isEligible) {
                    return const Center(child: Text('You are not eligible to participate in this election.'));
                  }
                  
                  return StreamBuilder<List<Map<String, dynamic>>>(
                    stream: client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId),
                    builder: (context, candSnap) {
                      if (candSnap.hasError) return ErrorPanel(error: candSnap.error!, title: 'Cannot load candidates');
                      if (!candSnap.hasData) return const LoadingWithHint(label: 'Loading candidates…');

                      final candidates = candSnap.data!;
                      final votingEnabled = status == 'active' && canVote && voterVerified && !alreadyVoted;

                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                                  const SizedBox(height: 8),
                                  Text('Status: ${status.toUpperCase()}', style: TextStyle(fontWeight: FontWeight.bold, color: status == 'active' ? Colors.green : Colors.orange)),
                                  if (!timeOk) Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Text('Voting Window: ${start?.toLocal()} - ${end?.toLocal()}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text('Select a Candidate to Vote', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          ...candidates.map((c) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.person)),
                              title: Text(c['name'] ?? 'Unnamed', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(c['party'] ?? 'Independent'),
                              enabled: votingEnabled,
                              trailing: votingEnabled ? const Icon(Icons.how_to_vote, color: Colors.blue) : const Icon(Icons.lock_outline),
                              onTap: votingEnabled ? () => context.push('/elections/$electionId/vote/${c['id']}') : () {
                                String reason = 'Voting is disabled';
                                if (!voterVerified) reason = 'Your account is not verified yet';
                                if (alreadyVoted) reason = 'You have already voted in this election';
                                if (status != 'active') reason = 'This election is not active';
                                
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(reason)));
                              },
                            ),
                          )),
                        ],
                      );
                    },
                  );
                },
              );
            }),
          ),
        ),
      ),
    );
  }
}
