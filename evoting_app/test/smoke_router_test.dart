import 'package:evoting_app/src/app/evoting_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import 'package:evoting_app/src/core/firebase/firebase_providers.dart';

void main() {
  testWidgets('app boots (firebase init stubbed by integration runtime)', (
    tester,
  ) async {
    // This is a minimal smoke test to ensure widget tree builds.
    // In CI you would use FlutterFire emulator + integration_test.
    final fakeAuth = MockFirebaseAuth(signedIn: false);
    final fakeDb = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(fakeAuth),
          firestoreProvider.overrideWithValue(fakeDb),
        ],
        child: const EVotingApp(),
      ),
    );
    await tester.pump();
    expect(find.byType(EVotingApp), findsOneWidget);
  });
}
