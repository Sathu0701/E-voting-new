import 'package:firebase_core/firebase_core.dart';

String formatError(Object e) {
  if (e is FirebaseException) {
    final msg = e.message;
    if (msg == null || msg.trim().isEmpty) {
      return 'Firebase error (${e.code}).';
    }
    return '${e.code}: $msg';
  }

  return e.toString();
}
