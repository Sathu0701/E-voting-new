import 'package:evoting_app/src/core/auth/user_role_providers.dart';
import 'package:evoting_app/src/features/elections/services/vote_service.dart';
import 'package:evoting_app/src/features/elections/ui/vote_confirm_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeVoteService implements VoteService {
  String? electionId;
  String? candidateId;

  @override
  Future<String> castVote({
    required String electionId,
    required String candidateId,
  }) async {
    this.electionId = electionId;
    this.candidateId = candidateId;
    return '${electionId}_$candidateId';
  }
}

void main() {
  testWidgets('vote confirm page calls the callable vote service', (
    tester,
  ) async {
    final fakeService = _FakeVoteService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRoleChangesProvider.overrideWith(
            (ref) => Stream<UserRole?>.value(UserRole.voter),
          ),
          voteServiceProvider.overrideWithValue(fakeService),
        ],
        child: const MaterialApp(
          home: VoteConfirmPage(electionId: 'e1', candidateId: 'c1'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Submit vote'), findsOneWidget);
    await tester.tap(find.text('Submit vote'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(fakeService.electionId, 'e1');
    expect(fakeService.candidateId, 'c1');
  });
}
