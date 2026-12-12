import 'dart:convert';
import 'dart:typed_data';
import 'package:sodium/sodium_sumo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/crypto/crypto_service.dart';
import 'unlock_service.dart';

class InvalidInviteException implements Exception {
  @override
  String toString() => 'Invalid or expired code.';
}

class VaultMember {
  final String userId;
  final String name;
  final bool isAdmin;
  VaultMember(this.userId, this.name, this.isAdmin);
}

/// One-time codes for joining the family vault. The code itself never leaves
/// the two devices: the server only sees a hash of the key derived from it.
class FamilyInviteService {
  final CryptoService crypto;
  final SupabaseClient client = Supabase.instance.client;

  FamilyInviteService(this.crypto);

  // Crockford base32: no I, L, O or U, so codes are easy to read aloud.
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const _codeLength = 12;

  // Fixed salt, because the lookup hash must be computable from the code alone.
  // The code is random (60 bits), and each guess still costs one Argon2id run.
  static final _salt = Uint8List.fromList(utf8.encode('loom-invite-salt'));

  /// Returns the code to hand to the new member.
  Future<String> createInvite({
    required String vaultId,
    required SecureKey vaultKey,
    bool grantAdmin = false,
  }) async {
    final random = crypto.sodium.randombytes;
    final code = List.generate(
      _codeLength,
      (_) => _alphabet[random.uniform(_alphabet.length)],
    ).join();

    final key = crypto.deriveMasterKey(code, _salt);
    try {
      final wrapped = crypto.wrapPrivateKey(vaultKey, key);
      await client.from('vault_invites').insert({
        'vault_id': vaultId,
        'code_hash': _lookupHash(key),
        'nonce': base64Encode(wrapped.nonce),
        'wrapped_vault_key': base64Encode(wrapped.ciphertext),
        'created_by': client.auth.currentUser!.id,
        'grant_admin': grantAdmin,
      });
    } finally {
      key.dispose();
    }

    return '${code.substring(0, 4)}-${code.substring(4, 8)}-${code.substring(8)}';
  }

  /// Joins the vault the code belongs to, and uses the code up.
  Future<UnlockResult> redeemInvite({
    required String code,
    required KeyPair identityKeyPair,
  }) async {
    final normalized = _normalize(code);
    if (normalized.length != _codeLength) throw InvalidInviteException();

    final key = crypto.deriveMasterKey(normalized, _salt);
    try {
      final hash = _lookupHash(key);
      final rows = await client.rpc('get_invite', params: {
        'p_code_hash': hash,
      }) as List;
      if (rows.isEmpty) throw InvalidInviteException();
      final row = rows.first as Map<String, dynamic>;

      final vaultKey = crypto.unwrapPrivateKey(
        base64Decode(row['wrapped_vault_key'] as String),
        base64Decode(row['nonce'] as String),
        key,
      );
      final sealed =
          crypto.sealVaultKey(vaultKey, identityKeyPair.publicKey);

      await client.rpc('redeem_invite', params: {
        'p_code_hash': hash,
        'p_wrapped_vault_key': base64Encode(sealed),
      });

      return UnlockResult(
        identityKeyPair,
        vaultKey,
        row['vault_id'] as String,
      );
    } finally {
      key.dispose();
    }
  }

  Future<List<VaultMember>> fetchMembers(String vaultId) async {
    final rows = await client.rpc('get_vault_member_names', params: {
      'p_vault_id': vaultId,
    });
    return (rows as List).map((r) {
      final row = r as Map<String, dynamic>;
      return VaultMember(
        row['user_id'] as String,
        row['name'] as String? ?? 'Member',
        row['role'] == 'admin',
      );
    }).toList();
  }

  /// Admins only. Throws if this would leave the vault without an admin.
  Future<void> setMemberRole({
    required String vaultId,
    required String userId,
    required bool admin,
  }) async {
    await client.rpc('set_member_role', params: {
      'p_vault_id': vaultId,
      'p_user_id': userId,
      'p_role': admin ? 'admin' : 'member',
    });
  }

  String _lookupHash(SecureKey key) => base64Encode(
      crypto.sodium.crypto.genericHash.call(message: key.extractBytes()));

  String _normalize(String code) => code
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp(r'[IL]'), '1');
}
