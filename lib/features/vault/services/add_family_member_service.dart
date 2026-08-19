import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/crypto/crypto_service.dart';
import 'package:sodium/sodium_sumo.dart';

class AddFamilyMemberService {
  final CryptoService crypto;
  final SupabaseClient client = Supabase.instance.client;

  AddFamilyMemberService(this.crypto);

  Future<void> addMemberByEmail({
    required String email,
    required String vaultId,
    required SecureKey vaultKey,
  }) async {
    final rows = await client.rpc('get_user_key_by_email', params: {
      'p_email': email,
    });
    final list = rows as List;
    if (list.isEmpty) {
      throw Exception(
          'No account found for that email, or they haven\'t set up their master password yet.');
    }
    final row = list.first as Map<String, dynamic>;
    final userId = row['user_id'] as String;
    final publicKey = base64Decode(row['public_key'] as String);

    final sealed = crypto.sealVaultKey(vaultKey, publicKey);

    await client.from('vault_members').insert({
      'vault_id': vaultId,
      'user_id': userId,
      'wrapped_vault_key': base64Encode(sealed),
    });
  }

  Future<List<String>> fetchMemberEmails(String vaultId) async {
    final rows = await client.rpc('get_vault_member_emails', params: {
      'p_vault_id': vaultId,
    });
    final list = rows as List;
    return list
        .map((r) => (r as Map<String, dynamic>)['email'] as String)
        .toList();
  }
}