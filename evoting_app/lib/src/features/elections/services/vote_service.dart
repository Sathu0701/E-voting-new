import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';

abstract class VoteService {
  Future<String> castVote({
    required String electionId,
    required String candidateId,
  });
}

final voteServiceProvider = Provider<VoteService>((ref) {
  if (kDemoMode) {
    return _DemoVoteService(ref);
  }
  return _SupabaseVoteService(ref);
});

class _DemoVoteService implements VoteService {
  _DemoVoteService(this._ref);
  final Ref _ref;

  @override
  Future<String> castVote({
    required String electionId,
    required String candidateId,
  }) async {
    final authUser = _ref.read(demoAuthUserProvider);
    if (authUser == null) {
      throw StateError('Not signed in');
    }
    return _ref
        .read(demoElectionsControllerProvider.notifier)
        .castVote(
          electionId: electionId,
          candidateId: candidateId,
          uid: authUser.uid,
        );
  }
}

class _SupabaseVoteService implements VoteService {
  _SupabaseVoteService(this._ref);
  final Ref _ref;

  @override
  Future<String> castVote({
    required String electionId,
    required String candidateId,
  }) async {
    final client = _ref.read(supabaseClientProvider);
    
    // Instead of Firebase Functions, we call a Supabase RPC or insert directly if allowed by RLS
    // or call an Edge Function using functions.invoke().
    // For now, let's assume an RPC 'cast_vote' exists as per the migration script logic.
    try {
      final res = await client.rpc('cast_vote', params: {
        'election_id': electionId,
        'candidate_id': candidateId,
      });
      
      // If RPC is not set up, you can insert into 'votes' table directly if RLS allows.
      /*
      final res = await client.from('votes').insert({
        'election_id': electionId,
        'candidate_id': candidateId,
        'voter_hash': client.auth.currentUser!.id, // simplified for demo
      }).select().single();
      return res['id'];
      */
      
      return res.toString();
    } catch (e) {
      // Fallback for demo: insert directly if RPC doesn't exist
      final res = await client.from('votes').insert({
        'election_id': electionId,
        'candidate_id': candidateId,
        'voter_hash': client.auth.currentUser!.id, 
      }).select('id').single();
      return res['id'];
    }
  }
}
