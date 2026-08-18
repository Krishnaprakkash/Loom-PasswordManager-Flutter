import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../../../core/crypto/crypto_service.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../models/vault_item.dart';
import '../services/vault_sync_service.dart';
import '../services/unlock_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class BackupService {
  final CryptoService crypto;
  BackupService(this.crypto);

  Future<String> exportBackup({
    required String password,
    required UnlockResult unlock,
  }) async {
    final localRepo = LocalVaultItemsRepository();
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final encryptedItems = await localRepo.fetchVisibleItems(unlock.vaultId);
    final decrypted = remoteRepo.decryptAll(encryptedItems, unlock.vaultKey);

    final itemsJson = jsonEncode(decrypted
        .map((i) => {
              't': i.title,
              'u': i.username,
              'p': i.password,
              'n': i.notes,
              'g': i.tags,
            })
        .toList());

    final salt = crypto.generateSalt();
    final backupKey = crypto.deriveMasterKey(password, salt);
    final encrypted = crypto.encryptItem(itemsJson, backupKey);

    final backup = jsonEncode({
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'salt': base64Encode(salt),
      'nonce': base64Encode(encrypted.nonce),
      'ciphertext': base64Encode(encrypted.ciphertext),
    });

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Encrypted Backup',
      fileName:
          'vault-backup-${DateTime.now().millisecondsSinceEpoch}.json',
    );

    if (path == null) throw Exception('Export cancelled');

    final file = File(path);
    await file.writeAsString(backup);
    return path;
  }
  

  Future<int> importBackup({
    required String password,
    required UnlockResult unlock,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Select Encrypted Backup',
      type: FileType.any,
    );
    if (result == null || result.files.single.path == null) {
      throw Exception('Import cancelled');
    }

    final file = File(result.files.single.path!);
    final raw = jsonDecode(await file.readAsString()) as Map<String, dynamic>;

    final salt = base64Decode(raw['salt'] as String);
    final nonce = base64Decode(raw['nonce'] as String);
    final ciphertext = base64Decode(raw['ciphertext'] as String);

    final backupKey = crypto.deriveMasterKey(password, salt);
    final String itemsJson;
    try {
      itemsJson = crypto.decryptItem(ciphertext, nonce, backupKey);
    } catch (_) {
      throw Exception('Wrong password or corrupted backup file');
    }

    final items = jsonDecode(itemsJson) as List;
    final localRepo = LocalVaultItemsRepository();
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final sync = VaultSyncService(localRepo, remoteRepo);

    for (final raw in items) {
      final map = raw as Map<String, dynamic>;
      final plaintext = jsonEncode({
        't': map['t'],
        'u': map['u'],
        'p': map['p'],
        'n': map['n'],
        'g': map['g'] ?? [],
      });
      final encrypted = crypto.encryptItem(plaintext, unlock.vaultKey);
      final item = VaultItem(
        id: const Uuid().v4(),
        vaultId: unlock.vaultId,
        ciphertext: base64Encode(encrypted.ciphertext),
        nonce: base64Encode(encrypted.nonce),
        updatedAt: DateTime.now(),
      );
      await localRepo.upsertLocal(item, 'pending_upsert');
    }
    await sync.pushPending(unlock.vaultId);
    return items.length;
  }
}