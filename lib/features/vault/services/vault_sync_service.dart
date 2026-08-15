import 'package:sodium/sodium_sumo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../models/decrypted_vault_item.dart';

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