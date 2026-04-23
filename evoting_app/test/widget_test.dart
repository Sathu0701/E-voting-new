// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import 'package:evoting_app/src/app/evoting_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:evoting_app/src/core/firebase/firebase_providers.dart';

void main() {
  testWidgets('App shell smoke test', (WidgetTester tester) async {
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
