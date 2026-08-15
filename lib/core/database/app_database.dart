import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

class AppDatabase {
  static Database? _db;

  static Future<Database> instance() async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final db = sqlite3.open('${dir.path}/vault.db');
    db.execute('''
      CREATE TABLE IF NOT EXISTS vault_items (
        id TEXT PRIMARY KEY,
        vault_id TEXT NOT NULL,
        ciphertext TEXT NOT NULL,
        nonce TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_state TEXT NOT NULL DEFAULT 'synced'
      )
    ''');
    final cols = db.select("PRAGMA table_info(vault_items)");
    final hasSyncState = cols.any((r) => r['name'] == 'sync_state');
    if (!hasSyncState) {
      db.execute(
          "ALTER TABLE vault_items ADD COLUMN sync_state TEXT NOT NULL DEFAULT 'synced'");
    }
    _db = db;
    return db;
  }
}