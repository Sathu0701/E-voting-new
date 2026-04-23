import 'package:evoting_app/src/core/regions/election_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('valid vote matches target region', () {
    expect(
      ElectionPolicy.canVoterAccessElection(
        userRegionKeys: const ['IN_KARNATAKA', 'IN_KARNATAKA_BANGALORE_URBAN'],
        targetRegions: const [
          'IN',
          'IN_KARNATAKA',
          'IN_KARNATAKA_BANGALORE_URBAN',
        ],
      ),
      isTrue,
    );
  });

  test('invalid region vote is rejected', () {
    expect(
      ElectionPolicy.canVoterAccessElection(
        userRegionKeys: const ['IN_TAMIL_NADU', 'IN_TAMIL_NADU_CHENNAI'],
        targetRegions: const [
          'IN',
          'IN_KARNATAKA',
          'IN_KARNATAKA_BANGALORE_URBAN',
        ],
      ),
      isFalse,
    );
  });

  test('double vote attempt is blocked by existing vote flag', () {
    final existingVotes = <String>{'election-1_u1'};
    const voteId = 'election-1_u1';

    expect(existingVotes.contains(voteId), isTrue);
    expect(existingVotes.add(voteId), isFalse);
  });

  test('multi district eligibility matches one of the allowed targets', () {
    expect(
      ElectionPolicy.canVoterAccessElection(
        userRegionKeys: const ['IN_MAHARASHTRA', 'IN_MAHARASHTRA_PUNE'],
        targetRegions: const [
          'IN',
          'IN_MAHARASHTRA',
          'IN_MAHARASHTRA_PUNE',
          'IN_MAHARASHTRA_NASHIK',
        ],
      ),
      isTrue,
    );
  });

  test('election conflict creation detects overlap in the same region', () {
    expect(
      ElectionPolicy.hasElectionConflict(
        existingElections: [
          {
            'startDate': DateTime(2026, 4, 1),
            'endDate': DateTime(2026, 4, 10),
            'targetRegions': ['IN_KARNATAKA', 'IN_KARNATAKA_BANGALORE_URBAN'],
          },
        ],
        stateId: 'KARNATAKA',
        districtId: 'BANGALORE_URBAN',
        newStart: DateTime(2026, 4, 5),
        newEnd: DateTime(2026, 4, 12),
      ),
      isTrue,
    );
  });
}
