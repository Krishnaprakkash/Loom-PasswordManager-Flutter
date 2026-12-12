import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../models/vault_item.dart';
import '../repositories/local_vault_items_repository.dart';
import '../repositories/vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../widgets/item_form.dart';
import '../../../core/crypto/sodium_provider.dart';

class EditItemArgs {
  final DecryptedVaultItem item;
  final UnlockResult unlock;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  EditItemArgs({
    required this.item,
    required this.unlock,
    required this.availableTags,
    required this.allItems,
  });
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
  List<String> _tags = [];
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  void _init(DecryptedVaultItem item) {
    if (_initialized) return;
    _titleCtrl = TextEditingController(text: item.title);
    _usernameCtrl = TextEditingController(text: item.username);
    _passwordCtrl = TextEditingController(text: item.password);
    _notesCtrl = TextEditingController(text: item.notes);
    _tags = List.of(item.tags);
    _initialized = true;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCreateTag(
      EditItemArgs args, String tag, List<String> itemIds) async {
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

  Future<void> _save(EditItemArgs args) async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter a title.');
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
      debugPrint('Save failed: $e');
      if (mounted) setState(() => _error = 'Couldn’t save your changes. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)!.settings.arguments as EditItemArgs;
    _init(args.item);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit item')),
      body: ItemForm(
        titleController: _titleCtrl,
        usernameController: _usernameCtrl,
        passwordController: _passwordCtrl,
        notesController: _notesCtrl,
        selectedTags: _tags,
        availableTags: args.availableTags,
        allItems: args.allItems,
        onTagsChanged: (tags) => _tags = tags,
        onCreateTag: (tag, ids) => _onCreateTag(args, tag, ids),
        error: _error,
        saving: _saving,
        onSave: () => _save(args),
      ),
    );
  }
}
