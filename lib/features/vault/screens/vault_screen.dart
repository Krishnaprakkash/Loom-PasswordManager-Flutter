import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../repositories/vault_items_repository.dart';
import '../repositories/local_vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../../../core/crypto/sodium_provider.dart';
import 'view_item_screen.dart';

class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  List<DecryptedVaultItem> _items = [];
  List<DecryptedVaultItem> _filtered = [];
  bool _loading = true;
  bool _syncing = false;
  String? _error;
  UnlockResult? _unlock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unlock == null) {
      _unlock = ModalRoute.of(context)!.settings.arguments as UnlockResult?;
      if (_unlock == null) {
        setState(() {
          _error = 'No unlock result received';
          _loading = false;
        });
      } else {
        _load(_unlock!);
      }
    }
  }

  Future<void> _load(UnlockResult unlock) async {
    final localRepo = LocalVaultItemsRepository();
    final crypto = await ref.read(cryptoServiceProvider.future);
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final sync = VaultSyncService(localRepo, remoteRepo);

    try {
      final cached = await sync.loadDecrypted(unlock.vaultId, unlock.vaultKey);
      setState(() {
        _items = cached;
        _filtered = cached;
        _loading = false;
      });
    } catch (_) {}

    try {
      await sync.pushPending(unlock.vaultId);
      await sync.pullRemote(unlock.vaultId);
      final fresh = await sync.loadDecrypted(unlock.vaultId, unlock.vaultKey);
      if (mounted) {
        setState(() {
          _items = fresh;
          _filtered = fresh;
          _loading = false;
        });
      }
    } catch (e, st) {
      debugPrint('Sync error: $e\n$st');
      if (_items.isEmpty && mounted) {
        setState(() {
          _error = 'Failed to load vault items';
          _loading = false;
        });
      }
    }
  }

  Future<void> _sync() async {
    if (_unlock == null) return;
    setState(() => _syncing = true);
    final localRepo = LocalVaultItemsRepository();
    final crypto = await ref.read(cryptoServiceProvider.future);
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final sync = VaultSyncService(localRepo, remoteRepo);
    try {
      await sync.pushPending(_unlock!.vaultId);
      await sync.pullRemote(_unlock!.vaultId);
      final fresh =
          await sync.loadDecrypted(_unlock!.vaultId, _unlock!.vaultKey);
      if (mounted) {
        setState(() {
          _items = fresh;
          _filtered = fresh;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sync failed — check connection')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _onSearch(String query) {
    setState(() {
      _filtered = query.isEmpty
          ? _items
          : _items.where((i) => i.matches(query)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: [
          IconButton(
            icon: _syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onPressed: _syncing ? null : _sync,
          ),
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () {
              if (_unlock != null) {
                Navigator.of(context)
                    .pushNamed('/add-family-member', arguments: _unlock);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              if (_unlock != null) {
                Navigator.of(context).pushNamed('/settings', arguments: _unlock);
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Search title, username, notes',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: _onSearch,
                      ),
                    ),
                    Expanded(
                      child: _filtered.isEmpty
                          ? const Center(child: Text('No items'))
                          : ListView.builder(
                              itemCount: _filtered.length,
                              itemBuilder: (context, i) {
                                final item = _filtered[i];
                                return ListTile(
                                  title: Text(item.title),
                                  subtitle: Text(item.username),
                                  onTap: () async {
                                    final changed =
                                        await Navigator.of(context).pushNamed(
                                      '/view-item',
                                      arguments: ViewItemArgs(
                                        item: item,
                                        unlock: _unlock!,
                                      ),
                                    );
                                    if (changed == true && _unlock != null) {
                                      _load(_unlock!);
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final saved = await Navigator.of(context).pushNamed(
            '/add-item',
            arguments: _unlock,
          );
          if (saved == true && _unlock != null) _load(_unlock!);
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}