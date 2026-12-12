import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  final SupabaseClient _client = Supabase.instance.client;

  /// Keeps the existing session, or starts a new anonymous one.
  Future<void> ensureSignedIn() async {
    if (_client.auth.currentSession != null) return;
    await _client.auth.signInAnonymously();
  }

  String get userId => _client.auth.currentUser!.id;

  Future<Map<String, dynamic>?> fetchUserKeys() async {
    return await _client
        .from('user_keys')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
  }
}
