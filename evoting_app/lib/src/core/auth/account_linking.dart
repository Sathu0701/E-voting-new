import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Account linking helpers.
///
/// IMPORTANT LIMITATION:
/// - Firebase client SDKs cannot automatically merge two *existing* user accounts
///   when both already own credentials (e.g., phone is already linked to another UID).
/// - The fix is to link providers BEFORE a second account is created.
class AccountLinking {
  static Future<void> linkWithCredentialSafe({
    required User user,
    required AuthCredential credential,
    required String context,
  }) async {
    try {
      await user.linkWithCredential(credential);
      await user.reload();
      debugPrint(
        '[$context] Linked provider=${credential.providerId} to uid=${user.uid}',
      );
    } on FirebaseAuthException catch (e) {
      // Already linked -> treat as success.
      if (e.code == 'provider-already-linked') {
        debugPrint(
          '[$context] Provider already linked: ${credential.providerId} uid=${user.uid}',
        );
        return;
      }

      // The credential belongs to another UID. Client-side merge is not safe/possible.
      // Surface a clear message so operators can resolve duplicates.
      if (e.code == 'credential-already-in-use') {
        debugPrint(
          '[WARN][$context] credential-already-in-use for provider=${credential.providerId}. '
          'This credential is already linked to a different UID. '
          'Client-side auto-merge is not supported; resolve duplicates (and merge Firestore docs) with an operator script.',
        );
        rethrow;
      }

      // Common: requires-recent-login when linking sensitive providers.
      debugPrint(
        '[WARN][$context] linkWithCredential failed: code=${e.code} message=${e.message}',
      );
      rethrow;
    }
  }

  static bool userHasProvider(User user, String providerId) {
    return user.providerData.any((p) => p.providerId == providerId);
  }
}
