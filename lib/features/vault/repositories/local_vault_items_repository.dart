import 'package:sqlite3/sqlite3.dart';
import '../models/vault_item.dart';
import '../../../core/database/app_database.dart';

class LocalVaultItemsRepository {
  Future<List<VaultItem>> fetchVisibleItems(String vaultId) async {
    final db = await AppDatabase.instance();
    final rows = db.select(
      "SELECT * FROM vault_items WHERE vault_id = ? AND sync_state != 'pending_delete'",
      [vaultId],
    );
    return rows.map(_toItem).toList();
  }

  Future<void> upsertLocal(VaultItem item, String syncState) async {
    final db = await AppDatabase.instance();
    db.execute(
      '''INSERT INTO vault_items (id, vault_id, ciphertext, nonce, updated_at, sync_state)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET
           ciphertext=excluded.ciphertext,
           nonce=excluded.nonce,
           updated_at=excluded.updated_at,
           sync_state=excluded.sync_state''',
      [
        item.id,
        item.vaultId,
        item.ciphertext,
        item.nonce,
        item.updatedAt.toIso8601String(),
        syncState,
      ],
    );
  }

  Future<void> markPendingDelete(String id) async {
    final db = await AppDatabase.instance();
    db.execute(
        "UPDATE vault_items SET sync_state='pending_delete' WHERE id=?", [id]);
  }

  Future<void> markSynced(String id) async {
    final db = await AppDatabase.instance();
    db.execute("UPDATE vault_items SET sync_state='synced' WHERE id=?", [id]);
  }

  Future<void> hardDelete(String id) async {
    final db = await AppDatabase.instance();
    db.execute('DELETE FROM vault_items WHERE id=?', [id]);
  }

  Future<List<VaultItem>> getPendingUpserts(String vaultId) async {
    final db = await AppDatabase.instance();
    final rows = db.select(
      "SELECT * FROM vault_items WHERE vault_id = ? AND sync_state = 'pending_upsert'",
      [vaultId],
    );
    return rows.map(_toItem).toList();
  }

  Future<List<String>> getPendingDeleteIds(String vaultId) async {
    final db = await AppDatabase.instance();
    final rows = db.select(
      "SELECT id FROM vault_items WHERE vault_id = ? AND sync_state = 'pending_delete'",
      [vaultId],
    );
    return rows.map((r) => r['id'] as String).toList();
  }

  Future<Set<String>> getPendingIds(String vaultId) async {
    final db = await AppDatabase.instance();
    final rows = db.select(
      "SELECT id FROM vault_items WHERE vault_id = ? AND sync_state != 'synced'",
      [vaultId],
    );
    return rows.map((r) => r['id'] as String).toSet();
  }

  Future<void> mergeRemote(String vaultId, List<VaultItem> remoteItems) async {
    final db = await AppDatabase.instance();
    final pending = await getPendingIds(vaultId);
    final remoteIds = remoteItems.map((e) => e.id).toSet();

    final localSynced = db.select(
      "SELECT id FROM vault_items WHERE vault_id = ? AND sync_state = 'synced'",
      [vaultId],
    );
    for (final row in localSynced) {
      final id = row['id'] as String;
      if (!remoteIds.contains(id)) {
        db.execute('DELETE FROM vault_items WHERE id=?', [id]);
      }
    }

    for (final item in remoteItems) {
      if (pending.contains(item.id)) continue;
      await upsertLocal(item, 'synced');
    }
  }

  VaultItem _toItem(Row r) => VaultItem.fromRow({
        'id': r['id'],
        'vault_id': r['vault_id'],
        'ciphertext': r['ciphertext'],
        'nonce': r['nonce'],
        'updated_at': r['updated_at'],
      });
}