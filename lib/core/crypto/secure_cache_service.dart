import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sodium/sodium_sumo.dart';

class SecureCacheService {
  final _storage = const FlutterSecureStorage();
  static const _kPrivateKey = 'cached_private_key';
  static const _kPublicKey = 'cached_public_key';
  static const _kVaultKey = 'cached_vault_key';
  static const _kVaultId = 'cached_vault_id';

  Future<void> cacheSession({
    required KeyPair identityKeyPair,
    required SecureKey vaultKey,
    required String vaultId,
  }) async {
    await _storage.write(
        key: _kPrivateKey,
        value: base64Encode(identityKeyPair.secretKey.extractBytes()));
    await _storage.write(
        key: _kPublicKey, value: base64Encode(identityKeyPair.publicKey));
    await _storage.write(
        key: _kVaultKey, value: base64Encode(vaultKey.extractBytes()));
    await _storage.write(key: _kVaultId, value: vaultId);
  }

  Future<bool> hasCachedSession() async =>
      (await _storage.read(key: _kPrivateKey)) != null;

  Future<({KeyPair identityKeyPair, SecureKey vaultKey, String vaultId})?>
      readCachedSession(SodiumSumo sodium) async {
    final priv = await _storage.read(key: _kPrivateKey);
    final pub = await _storage.read(key: _kPublicKey);
    final vk = await _storage.read(key: _kVaultKey);
    final vaultId = await _storage.read(key: _kVaultId);
    if (priv == null || pub == null || vk == null || vaultId == null) {
      return null;
    }
    return (
      identityKeyPair: KeyPair(
        publicKey: base64Decode(pub),
        secretKey: SecureKey.fromList(sodium, base64Decode(priv)),
      ),
      vaultKey: SecureKey.fromList(sodium, base64Decode(vk)),
      vaultId: vaultId,
    );
  }

  Future<void> clearSession() async => _storage.deleteAll();
}