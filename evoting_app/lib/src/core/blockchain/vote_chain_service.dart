import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Represents a single block (vote) in the chain.
class VoteBlock {
  final String id;
  final String electionId;
  final String candidateId;
  final String voterHash;
  final String createdAt;
  final String? prevHash;
  final String? storedHash;

  VoteBlock({
    required this.id,
    required this.electionId,
    required this.candidateId,
    required this.voterHash,
    required this.createdAt,
    this.prevHash,
    this.storedHash,
  });

  factory VoteBlock.fromMap(Map<String, dynamic> map) {
    return VoteBlock(
      id: map['id'] as String,
      electionId: map['election_id'] as String,
      candidateId: map['candidate_id'] as String,
      voterHash: map['voter_hash'] as String,
      createdAt: map['created_at'] as String,
      prevHash: map['prev_hash'] as String?,
      storedHash: map['block_hash'] as String?,
    );
  }

  /// Compute the SHA-256 hash for this block.
  String computeHash() {
    // Note: We use only stable fields that are known both before and after
    // the database insert. This ensures integrity without being affected
    // by server-side generated values like ID or Timestamps.
    final data =
        '$electionId|$candidateId|$voterHash|${prevHash ?? 'GENESIS'}';
    final bytes = utf8.encode(data);
    return sha256.convert(bytes).toString();
  }



  /// Returns true if the stored hash matches the computed hash.
  bool get isValid => storedHash == computeHash();
}

/// Result of verifying the entire chain.
class ChainVerificationResult {
  final bool isValid;
  final int totalBlocks;
  final int invalidBlocks;
  final List<String> tamperedBlockIds;

  const ChainVerificationResult({
    required this.isValid,
    required this.totalBlocks,
    required this.invalidBlocks,
    required this.tamperedBlockIds,
  });
}

/// Service that computes and verifies the vote blockchain.
class VoteChainService {
  /// Computes the hash for a new vote being cast.
  /// [prevHash] is the hash of the most recent vote (null for first vote).
  static String computeNewHash({
    required String id,
    required String electionId,
    required String candidateId,
    required String voterHash,
    required String createdAt,
    required String? prevHash,
  }) {
    final block = VoteBlock(
      id: id,
      electionId: electionId,
      candidateId: candidateId,
      voterHash: voterHash,
      createdAt: createdAt,
      prevHash: prevHash,
    );
    return block.computeHash();
  }

  /// Verifies the integrity of all votes in the chain (ordered by created_at).
  static ChainVerificationResult verifyChain(
    List<Map<String, dynamic>> rawVotes,
  ) {
    if (rawVotes.isEmpty) {
      return const ChainVerificationResult(
        isValid: true,
        totalBlocks: 0,
        invalidBlocks: 0,
        tamperedBlockIds: [],
      );
    }

    // Sort by creation time — order matters for the chain
    final sorted = List<Map<String, dynamic>>.from(rawVotes)
      ..sort(
        (a, b) => (a['created_at'] as String).compareTo(
          b['created_at'] as String,
        ),
      );

    final tamperedIds = <String>[];
    String? expectedPrevHash;

    for (final raw in sorted) {
      final block = VoteBlock.fromMap(raw);

      // Check if prev_hash matches what we expect
      final prevHashMismatch = block.prevHash != expectedPrevHash;
      // Check if block_hash matches recomputed hash
      final hashMismatch = !block.isValid;

      if (prevHashMismatch || hashMismatch) {
        tamperedIds.add(block.id);
      }

      expectedPrevHash = block.computeHash();
    }

    return ChainVerificationResult(
      isValid: tamperedIds.isEmpty,
      totalBlocks: sorted.length,
      invalidBlocks: tamperedIds.length,
      tamperedBlockIds: tamperedIds,
    );
  }

  /// Computes a publicly verifiable receipt hash using a secret.
  static String computeReceiptHash({
    required String voterId,
    required String electionId,
    required String candidateId,
    required String secret,
  }) {
    final data = 'RECEIPT|$voterId|$electionId|$candidateId|$secret';
    final bytes = utf8.encode(data);
    return sha256.convert(bytes).toString();
  }
}
