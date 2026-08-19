import 'package:password_vault/core/crypto/crypto_service.dart';
import 'package:password_vault/features/vault/models/vault_item.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../models/decrypted_vault_item.dart';
import 'dart:convert';

class VaultSyncService {
  final LocalVaultItemsRepository local;
  final VaultItemsRepository remote;

  VaultSyncService(this.local, this.remote);

  Future<void> pushPending(String vaultId) async {
    final client = Supabase.instance.client;

    final upserts = await local.getPendingUpserts(vaultId);
    for (final item in upserts) {
      try {
        await client.from('vault_items').upsert({
          'id': item.id,
          'vault_id': item.vaultId,
          'ciphertext': item.ciphertext,
          'nonce': item.nonce,
        });
        await local.markSynced(item.id);
      } catch (_) {
        // offline or error — stays pending, retried next sync
      }
    }

    final deleteIds = await local.getPendingDeleteIds(vaultId);
    for (final id in deleteIds) {
      try {
        await client.from('vault_items').delete().eq('id', id);
        await local.hardDelete(id);
      } catch (_) {
        // stays pending
      }
    }
  }

  Future<void> bulkAssignTag({
    required String vaultId,
    required String tag,
    required List<String> itemIds,
    required SecureKey vaultKey,
    required CryptoService crypto,
  }) async {
    final localItems = await local.fetchVisibleItems(vaultId);
    for (final encItem in localItems) {
      if (!itemIds.contains(encItem.id)) continue;
      final ciphertext = base64Decode(encItem.ciphertext);
      final nonce = base64Decode(encItem.nonce);
      final plaintext = crypto.decryptItem(ciphertext, nonce, vaultKey);
      final map = jsonDecode(plaintext) as Map<String, dynamic>;
      final tags =
          (map['g'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (tags.contains(tag)) continue;
      tags.add(tag);
      map['g'] = tags;
      final encrypted = crypto.encryptItem(jsonEncode(map), vaultKey);
      final updated = VaultItem(
        id: encItem.id,
        vaultId: encItem.vaultId,
        ciphertext: base64Encode(encrypted.ciphertext),
        nonce: base64Encode(encrypted.nonce),
        updatedAt: DateTime.now(),
      );
      await local.upsertLocal(updated, 'pending_upsert');
    }
    await pushPending(vaultId);
  }

  Future<void> pullRemote(String vaultId) async {
    final remoteItems = await remote.fetchEncryptedItems(vaultId);
    await local.mergeRemote(vaultId, remoteItems);
  }

  Future<List<DecryptedVaultItem>> loadDecrypted(
    String vaultId,
    SecureKey vaultKey,
  ) async {
    final items = await local.fetchVisibleItems(vaultId);
    final decrypted = remote.decryptAll(items, vaultKey);
    decrypted.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return decrypted;
  }
}