import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/blockchain/vote_chain_service.dart';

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
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Not signed in');

    // ── BLOCKCHAIN: Step 1 — fetch the last block hash for this election ──
    String? prevHash;
    try {
      final res = await client.rpc(
        'get_latest_vote_hash',
        params: {'p_election_id': electionId},
      );
      prevHash = res as String?;
    } catch (_) {
      prevHash = null; // genesis block — first vote ever
    }

    // ── BLOCKCHAIN: Step 2 — compute new block hash client-side ──
    final now = DateTime.now().toUtc().toIso8601String();
    final blockHash = VoteChainService.computeNewHash(
      id: '${user.id}-$electionId-$candidateId-$now',
      electionId: electionId,
      candidateId: candidateId,
      voterHash: user.id,
      createdAt: now,
      prevHash: prevHash,
    );

    // ── BLOCKCHAIN: Step 2.1 — Generate Voter Secret and Receipt Hash ──
    final secret = DateTime.now().millisecondsSinceEpoch.toString().substring(7); // Simple 6-digit secret
    final receiptHash = VoteChainService.computeReceiptHash(
      voterId: user.id,
      electionId: electionId,
      candidateId: candidateId,
      secret: secret,
    );

    // ── BLOCKCHAIN: Step 3 — cast vote with hash via RPC ──
    try {
      await client.rpc('cast_vote_blockchain', params: {
        'p_election_id': electionId,
        'p_candidate_id': candidateId,
        'p_prev_hash': prevHash,
        'p_block_hash': blockHash,
        'p_receipt_hash': receiptHash, // NEW
      });
      return '$blockHash|$secret'; // Return both for the voter to save
    } catch (_) {
      // Fallback: old cast_vote RPC (before blockchain migration)
      try {
        final res = await client.rpc('cast_vote', params: {
          'election_id': electionId,
          'candidate_id': candidateId,
        });
        return res.toString();
      } catch (_) {
        final res = await client.from('votes').insert({
          'election_id': electionId,
          'candidate_id': candidateId,
          'voter_hash': user.id,
        }).select('id').single();
        return res['id'];
      }
    }
  }
}
