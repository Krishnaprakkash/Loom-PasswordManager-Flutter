import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../models/vault_item.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../../../core/crypto/sodium_provider.dart';
import '../utils/tag_utils.dart';

class EditItemArgs {
  final DecryptedVaultItem item;
  final UnlockResult unlock;
  EditItemArgs({required this.item, required this.unlock});
}

class EditItemScreen extends ConsumerStatefulWidget {
  const EditItemScreen({super.key});

  @override
  ConsumerState<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends ConsumerState<EditItemScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _usernameCtrl;
  late TextEditingController _passwordCtrl;
  late TextEditingController _notesCtrl;
  late TextEditingController _tagsCtrl;
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  void _init(DecryptedVaultItem item) {
    if (_initialized) return;
    _titleCtrl = TextEditingController(text: item.title);
    _usernameCtrl = TextEditingController(text: item.username);
    _passwordCtrl = TextEditingController(text: item.password);
    _notesCtrl = TextEditingController(text: item.notes);
    _tagsCtrl = TextEditingController(text: item.tags.join(', '));
    _initialized = true;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _notesCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(EditItemArgs args) async {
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
      final tags = parseTags(_tagsCtrl.text);
      final plaintext = jsonEncode({
        't': _titleCtrl.text.trim(),
        'u': _usernameCtrl.text.trim(),
        'p': _passwordCtrl.text,
        'n': _notesCtrl.text.trim(),
        'g': tags,
      });
      final encrypted = crypto.encryptItem(plaintext, args.unlock.vaultKey);
      final item = VaultItem(
        id: args.item.id,
        vaultId: args.unlock.vaultId,
        ciphertext: base64Encode(encrypted.ciphertext),
        nonce: base64Encode(encrypted.nonce),
        updatedAt: DateTime.now(),
      );
      final localRepo = LocalVaultItemsRepository();
      await localRepo.upsertLocal(item, 'pending_upsert');
      final remoteRepo =
          VaultItemsRepository(Supabase.instance.client, crypto);
      await VaultSyncService(localRepo, remoteRepo)
          .pushPending(args.unlock.vaultId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = 'Failed to save changes');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as EditItemArgs;
    _init(args.item);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Item')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            TextField(
              controller: _passwordCtrl,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes'),
              maxLines: 3,
            ),
            TextField(
              controller: _tagsCtrl,
              decoration: const InputDecoration(
                labelText: 'Tags',
                hintText: '@VM, @KP'
              ),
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