import 'package:supabase_flutter/supabase_flutter.dart';

String formatError(Object e) {
  if (e is AuthException) {
    return e.message;
  }
  if (e is PostgrestException) {
    return e.message;
  }
  if (e is StorageException) {
    return e.message;
  }

  return e.toString();
}
