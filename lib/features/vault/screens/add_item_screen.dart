import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_vault/features/vault/models/vault_item.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/decrypted_vault_item.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../widgets/tag_picker_field.dart';
import '../../../core/crypto/sodium_provider.dart';

class AddItemArgs {
  final UnlockResult unlock;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  AddItemArgs({
    required this.unlock,
    required this.availableTags,
    required this.allItems,
  });
}

class AddItemScreen extends ConsumerStatefulWidget {
  const AddItemScreen({super.key});

  @override
  ConsumerState<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends ConsumerState<AddItemScreen> {
  final _titleCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  List<String> _tags = [];
  bool _saving = false;
  bool _revealPassword = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCreateTag(
      AddItemArgs args, String tag, List<String> itemIds) async {
    final crypto = await ref.read(cryptoServiceProvider.future);
    final localRepo = LocalVaultItemsRepository();
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    await VaultSyncService(localRepo, remoteRepo).bulkAssignTag(
      vaultId: args.unlock.vaultId,
      tag: tag,
      itemIds: itemIds,
      vaultKey: args.unlock.vaultKey,
      crypto: crypto,
    );
  }

  Future<void> _save(AddItemArgs args) async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Title is required');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final plaintext = jsonEncode({
        't': _titleCtrl.text.trim(),
        'u': _usernameCtrl.text.trim(),
        'p': _passwordCtrl.text,
        'n': _notesCtrl.text.trim(),
        'g': _tags,
      });
      final encrypted = crypto.encryptItem(plaintext, args.unlock.vaultKey);
      final item = VaultItem(
        id: const Uuid().v4(),
        vaultId: args.unlock.vaultId,
        ciphertext: base64Encode(encrypted.ciphertext),
        nonce: base64Encode(encrypted.nonce),
        updatedAt: DateTime.now(),
      );
      final localRepo = LocalVaultItemsRepository();
      await localRepo.upsertLocal(item, 'pending_upsert');
      final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
      await VaultSyncService(localRepo, remoteRepo)
          .pushPending(args.unlock.vaultId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = 'Failed to save item');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)!.settings.arguments as AddItemArgs;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Item')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.only(left:20, bottom: 5),
              child: Text('Title', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(hintText: 'Title', ),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.only(left:20, bottom: 5),
              child: Text('Username', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            TextField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(hintText: 'Username'),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.only(left:20, bottom: 5),
              child: Text('Password', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            TextField(
              controller: _passwordCtrl,
              decoration: InputDecoration(
                hintText: 'Password',
                suffixIcon: IconButton(
                  icon: Icon(
                    _revealPassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _revealPassword = !_revealPassword),
                ),
              ),
              obscureText: !_revealPassword,
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.only(left:20, bottom: 5),
              child: Text('Notes', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(hintText: 'Notes'),
              maxLines: 3,
            ),
            const SizedBox(height: 20),
            TagPickerField(
              selectedTags: _tags,
              availableTags: args.availableTags,
              allItems: args.allItems,
              onSelectionChanged: (tags) => _tags = tags,
              onCreateTag: (tag, ids) => _onCreateTag(args, tag, ids),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _saving ? null : () => _save(args),
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}